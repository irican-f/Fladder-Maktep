import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:background_downloader/background_downloader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' show PublicSystemInfo;
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/auth_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/background_download_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'server_address_provider.g.dart';

enum ServerAddressResult {
  saved,

  /// Saved, but another account of that server is behind a code and keeps the old address until it is unlocked.
  savedExceptLocked,

  /// No Jellyfin server there: nothing changed.
  noAnswer,

  /// A Jellyfin server, but not the one of the account: nothing changed.
  otherServer,

  /// An account from before the server ids were kept, whose old address is silent: only the user can tell. Nothing
  /// was sent there.
  needsConfirmation,

  /// Confirmed by the user, but the server there does not know this session: nothing changed.
  unknownSession,
}

/// What a user types or pastes, down to the address of the server: no page of the web client, no trailing slash.
/// Null when it can't be an address.
String? cleanServerAddress(String typed) {
  var address = typed.trim();
  final webClient = RegExp(r'/web(/|#|\?|$)').firstMatch(address);
  if (webClient != null) {
    address = address.substring(0, webClient.start);
  }
  address = address.replaceFirst(RegExp(r'/+$'), '');
  final uri = Uri.tryParse(hasHttpScheme(address) ? address : 'http://$address');
  return uri == null || uri.host.isEmpty || address.contains(' ') ? null : address;
}

bool sameServerId(String? a, String? b) {
  String plain(String? id) => (id ?? '').replaceAll('-', '').toLowerCase();
  return plain(a).isNotEmpty && plain(a) == plain(b);
}

/// [url] at its new address, or as it is when it does not point to [from].
String moveUrl(String url, {required String from, required String to}) {
  final old = from.replaceFirst(RegExp(r'/+$'), '');
  if (old.isEmpty || !url.startsWith(old)) return url;
  final rest = url.substring(old.length);
  return rest.isEmpty || rest.startsWith('/') || rest.startsWith('?') ? '$to$rest' : url;
}

const _infoPath = '/System/Info/Public';
const _maxRedirects = 5;

/// The address [target] of a redirect stands for: [target] without the page that was asked for, or its origin.
/// Null when it leaves https for http: a token would go in clear.
String? redirectedServer(Uri from, Uri target) {
  if (!target.isScheme('http') && !target.isScheme('https') || from.isScheme('https') && target.isScheme('http')) {
    return null;
  }
  final path = target.path.replaceFirst(RegExp(r'/+$'), '');
  final base = path.toLowerCase().endsWith(_infoPath.toLowerCase())
      ? path.substring(0, path.length - _infoPath.length)
      : '';
  return '${target.origin}$base';
}

/// The Jellyfin server at [url] and the address it really answers at, or null. A redirect is not followed blindly: a
/// token sent to an address that redirects would travel in clear, then be dropped on the way.
Future<({String url, String id})?> findServer(String url, {required Duration timeout}) async {
  final client = http.Client();
  Future<({String url, String id})?> ask() async {
    var base = url.replaceFirst(RegExp(r'/+$'), '');
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      final asked = Uri.parse('$base$_infoPath');
      // A browser never shows a redirect, only where it ended.
      final response = await client.send(http.Request('GET', asked)..followRedirects = kIsWeb);
      final target = switch (response) {
        http.BaseResponseWithUrl(url: final ended) when kIsWeb => ended,
        _ when response.isRedirect => asked.resolve(response.headers['location'] ?? ''),
        _ => asked,
      };
      if (target != asked) {
        final next = redirectedServer(asked, target);
        if (next == null) return null;
        base = next;
        if (!kIsWeb) {
          await response.stream.drain<void>();
          continue;
        }
      }
      if (response.statusCode != 200) return null;
      final info = PublicSystemInfo.fromJson(jsonDecode(await response.stream.bytesToString()) as Map<String, dynamic>);
      final id = info.id ?? '';
      return id.isEmpty ? null : (url: base, id: id);
    }
    return null;
  }

  try {
    return await ask().timeout(timeout);
  } catch (e) {
    log('No Jellyfin server at $url: $e');
    return null;
  } finally {
    client.close();
  }
}

/// Where the downloader keeps the paused downloads, for the next start.
@Riverpod(keepAlive: true)
PersistentStorage pausedDownloads(Ref ref) => LocalStorePersistentStorage();

@Riverpod(keepAlive: true)
ServerAddress serverAddress(Ref ref) => ServerAddress(ref);

/// The server of a signed-in account moved: gives the account its new address, and nothing else changes.
class ServerAddress {
  ServerAddress(this.ref);

  final Ref ref;

  Duration get _answerTimeout => ref.read(clientSettingsProvider).serverAnswerTimeout;

  /// Every account of this device on that server follows, except those behind a code: a server id is public, so whoever
  /// holds the device could name a server of their own and be sent their tokens. Each asks for its own code first.
  /// The token goes to the new address only once it is known to be the same server, or, when that can't be known,
  /// after the user [confirmed] it.
  Future<ServerAddressResult> change(AccountModel account, String typed, {bool confirmed = false}) async {
    final address = cleanServerAddress(typed);
    if (address == null) return ServerAddressResult.noAnswer;
    final found = await findServer(
      (await probeAndNormalizeUrl(address, probeJellyfinUrl)).url,
      timeout: _answerTimeout,
    );
    if (found == null) return ServerAddressResult.noAnswer;
    final (:url, id: newId) = found;

    final oldUrl = account.credentials.url;
    var serverId = account.credentials.serverId;
    final isUnnamed = serverId.isEmpty;
    if (isUnnamed) {
      serverId = (await findServer(normalizeUrl(oldUrl), timeout: _answerTimeout))?.id ?? '';
    }
    final oldAnswered = isUnnamed && serverId.isNotEmpty;
    if (serverId.isEmpty) {
      if (!confirmed) return ServerAddressResult.needsConfirmation;
      if (!await _knowsSession(url, account)) return ServerAddressResult.unknownSession;
      serverId = newId;
    }
    if (!sameServerId(serverId, newId)) return ServerAddressResult.otherServer;

    bool isThere(AccountModel other) =>
        sameServerId(other.credentials.serverId, serverId) ||
        oldAnswered && other.credentials.serverId.isEmpty && other.credentials.url == oldUrl;
    bool follows(AccountModel other) => other.sameIdentity(account) || isThere(other) && !other.authMethod.shouldLock;
    AccountModel move(AccountModel other) => !follows(other)
        ? other
        : other.copyWith(
            avatar: moveUrl(other.avatar, from: other.credentials.url, to: url),
            credentials: other.credentials.copyWith(
              url: url,
              serverId: other.credentials.serverId.isEmpty ? serverId : other.credentials.serverId,
            ),
          );

    final shared = ref.read(sharedUtilityProvider);
    final accounts = shared.getAccounts();
    final oldUrls = {oldUrl, for (final other in accounts.where(follows)) other.credentials.url}..remove(url);
    await shared.saveAccounts(accounts.map(move).toList());
    final user = ref.read(userProvider);
    if (user != null && follows(user)) {
      ref.read(userProvider.notifier).userState = move(user);
    }
    ref.read(authProvider.notifier).getSavedAccounts();
    await _moveDownloads(oldUrls, url);
    return accounts.any((other) => isThere(other) && !follows(other) && other.credentials.url != url)
        ? ServerAddressResult.savedExceptLocked
        : ServerAddressResult.saved;
  }

  /// Whether the server at [url] knows the token of [account], as this very user.
  Future<bool> _knowsSession(String url, AccountModel account) async {
    final client = http.Client();
    try {
      // No redirect: the token goes to the address the user confirmed, nowhere else.
      final request = http.Request('GET', Uri.parse('$url/Users/Me'))
        ..followRedirects = false
        ..headers.addAll(account.credentials.header(ref));
      final response = await http.Response.fromStream(await client.send(request)).timeout(_answerTimeout);
      if (response.statusCode != 200) return false;
      return sameServerId((jsonDecode(response.body) as Map<String, dynamic>)['Id'] as String?, account.id);
    } catch (e) {
      log('Unable to check the session at the new address: $e');
      return false;
    } finally {
      client.close();
    }
  }

  /// A download under way keeps the address it started with: it goes on at the new one, from where it was. A paused
  /// one stays paused, and will.
  Future<void> _moveDownloads(Set<String> oldUrls, String newUrl) async {
    try {
      final downloader = ref.read(backgroundDownloaderProvider);
      if (downloader == null) return;
      for (final task in (await downloader.allTasks()).whereType<DownloadTask>()) {
        final url = oldUrls.fold(task.url, (url, old) => moveUrl(url, from: old, to: newUrl));
        if (url == task.url) continue;
        final moved = task.copyWith(url: url);
        if ((await downloader.database.recordForId(task.taskId))?.status == TaskStatus.paused) {
          await ref.read(pausedDownloadsProvider).storePausedTask(moved);
          _showMoved(moved);
          continue;
        }
        if (!(await _isPaused(downloader, task) && await downloader.resume(moved))) {
          await downloader.cancelTaskWithId(task.taskId);
          await downloader.enqueue(moved);
        }
        ref
            .read(activeDownloadTasksProvider.notifier)
            .update((state) => [...state.where((other) => other.taskId != moved.taskId), moved]);
        ref.read(downloadTasksProvider(moved.taskId).notifier).state = DownloadStream(
          id: moved.taskId,
          task: moved,
          status: TaskStatus.enqueued,
        );
      }
    } catch (e) {
      log('Unable to move the downloads to the new address: $e');
    }
  }

  /// The buttons of the page act on the task they are given.
  void _showMoved(DownloadTask moved) {
    ref
        .read(activeDownloadTasksProvider.notifier)
        .update((state) => [for (final other in state) other.taskId == moved.taskId ? moved : other]);
    ref
        .read(downloadTasksProvider(moved.taskId).notifier)
        .update((state) => state.task == null ? state : state.copyWith(task: moved));
  }

  Future<bool> _isPaused(FileDownloader downloader, DownloadTask task) async {
    Future<TaskStatus?> status() async => (await downloader.database.recordForId(task.taskId))?.status;
    if (await status() == TaskStatus.paused) return true;
    if (!await downloader.pause(task)) return false;
    for (var attempt = 0; attempt < 20; attempt++) {
      if (await status() == TaskStatus.paused) return true;
      await Future.delayed(const Duration(milliseconds: 100));
    }
    return false;
  }
}

/// One account for each server of this device that does not answer, while the device does have a network. Asked again
/// until they all do.
@riverpod
Future<List<AccountModel>> unreachableAccounts(Ref ref) async {
  final accounts = ref.watch(authProvider.select((value) => value.accounts));
  // One that needs no code stands for the others, if there is one.
  final byServer = <String, AccountModel>{
    for (final locked in [true, false])
      for (final account in accounts.where((account) => account.authMethod.shouldLock == locked))
        '${account.credentials.serverId}|${account.credentials.url}': account,
  };
  if (byServer.isEmpty) return const [];
  final timeout = ref.watch(clientSettingsProvider.select((value) => value.serverAnswerTimeout));
  Timer? again;
  ref.onDispose(() => again?.cancel());
  void askAgain() {
    if (ref.mounted) {
      again = Timer(timeout, ref.invalidateSelf);
    }
  }

  final network = await Connectivity().checkConnectivity().catchError((_) => [ConnectivityResult.ethernet]);
  if (!network.any((result) => result != ConnectivityResult.none)) {
    askAgain();
    return const [];
  }
  final answers = await Future.wait(
    byServer.values.map((account) async {
      final CredentialsModel(:url, :localUrl) = account.credentials;
      final found = await Future.wait([
        findServer(normalizeUrl(url), timeout: timeout),
        if (localUrl?.isNotEmpty == true) findServer(normalizeUrl(localUrl!), timeout: timeout),
      ]);
      return found.any((server) => server != null);
    }),
  );
  if (answers.contains(false)) {
    askAgain();
  }
  return [
    for (final (index, account) in byServer.values.indexed)
      if (!answers[index]) account,
  ];
}
