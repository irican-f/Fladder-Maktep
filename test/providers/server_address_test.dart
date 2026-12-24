import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/login_screen_model.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/auth_provider.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/server_address_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/background_download_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';

import '../regressions/support/harness.dart';

/// A Jellyfin that says who it is, and remembers who showed a token.
class _Server {
  _Server._(this._server, this.id, this.userId);

  static Future<_Server> start({String id = 'home', String userId = 'nina', int port = 0}) async {
    final server = _Server._(await HttpServer.bind(InternetAddress.loopbackIPv4, port), id, userId);
    server._server.listen(server._answer);
    addTearDown(() => server._server.close(force: true));
    return server;
  }

  final HttpServer _server;
  final String id;
  final String userId;
  final withToken = <String>[];

  /// The user names that came with a password.
  final signIns = <String>[];

  /// Sends everyone there, as port 80 does to https, or an old domain to the new one.
  String? movedTo;
  Duration delay = Duration.zero;

  String get url => 'http://127.0.0.1:${_server.port}';

  Future<void> stop() => _server.close(force: true);

  Future<Map<String, Object>> _signIn(HttpRequest request) async {
    final name = (jsonDecode(await utf8.decodeStream(request)) as Map)['Username'] as String;
    signIns.add(name);
    return {
      'AccessToken': 'secret-of-$id',
      'ServerId': id,
      'User': {'Id': name, 'Name': name},
    };
  }

  Future<void> _answer(HttpRequest request) async {
    if (request.headers.value('authorization')?.contains('secret') == true) withToken.add(request.uri.path);
    await Future<void>.delayed(delay);
    if (movedTo case final target?) {
      request.response
        ..statusCode = HttpStatus.movedPermanently
        ..headers.set('location', '$target${request.uri.path}');
      return request.response.close().ignore();
    }
    final body = switch (request.uri.path) {
      '/System/Info/Public' => {'Id': id, 'ServerName': 'Name of $id', 'Version': '12.1.0'},
      '/Users/Me' => {'Id': userId, 'Name': userId},
      '/Users/Public' => <Object>[],
      '/QuickConnect/Enabled' => false,
      '/Users/AuthenticateByName' => await _signIn(request),
      _ => <String, Object>{},
    };
    request.response.headers.contentType = ContentType.json;
    request.response
      ..write(jsonEncode(body))
      ..close().ignore();
  }
}

AccountModel _account(String id, String url, {String serverId = 'home'}) => AccountModel(
  name: id,
  id: id,
  avatar: '$url/Users/$id/Images/Primary?tag=1',
  lastUsed: DateTime(2026),
  credentials: CredentialsModel(token: 'secret-$id', url: url, serverId: serverId, deviceId: 'device-$id'),
);

class _NoDownloads extends BackgroundDownloader {
  @override
  FileDownloader? build() => null;
}

class _Downloads extends BackgroundDownloader {
  _Downloads(this.downloader);
  final FileDownloader downloader;

  @override
  FileDownloader? build() => downloader;
}

/// The downloader, its records and what it keeps for the next start, with one paused download.
class _PausedDownload implements FileDownloader, PersistentStorage {
  _PausedDownload(this.task);
  DownloadTask task;
  bool resumed = false;

  @override
  late final Database database = _Records(this);
  @override
  Future<List<Task>> allTasks({String? group, bool includeTasksWaitingToRetry = true, bool allGroups = false}) async =>
      [task];
  @override
  Future<bool> resume(DownloadTask task) async => resumed = true;
  @override
  Future<void> storePausedTask(Task moved) async => task = moved as DownloadTask;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Records implements Database {
  _Records(this.download);
  final _PausedDownload download;

  @override
  Future<TaskRecord?> recordForId(String taskId) async => TaskRecord(download.task, TaskStatus.paused, 0.4, 100);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpBench();

  late ProviderContainer container;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FladderConfig.fromJson({});
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        syncProvider.overrideWith((ref) => NoSync()),
        backgroundDownloaderProvider.overrideWith(_NoDownloads.new),
      ],
    );
    addTearDown(container.dispose);
  });

  Future<void> save(List<AccountModel> accounts) => container.read(sharedUtilityProvider).saveAccounts(accounts);
  List<AccountModel> saved() => container.read(sharedUtilityProvider).getAccounts();
  Future<ServerAddressResult> change(AccountModel account, String url, {bool confirmed = false}) =>
      container.read(serverAddressProvider).change(account, url, confirmed: confirmed);

  const gone = 'http://gone.invalid';

  test('same server: every account of it moves, and keeps the rest', () async {
    final server = await _Server.start();
    final accounts = [
      _account('nina', gone),
      _account('paul', gone),
      _account('zoe', 'http://elsewhere', serverId: 'other'),
    ];
    await save(accounts);
    container.read(userProvider.notifier).loginUser(accounts.first);

    expect(await change(accounts.first, '${server.url}/'), ServerAddressResult.saved);

    final [nina, paul, zoe] = saved();
    for (final moved in [nina, paul]) {
      expect(moved.credentials.url, server.url);
      expect(moved.credentials.token, 'secret-${moved.id}');
      expect(moved.credentials.deviceId, 'device-${moved.id}');
      expect(moved.avatar, '${server.url}/Users/${moved.id}/Images/Primary?tag=1');
    }
    expect(paul.lastUsed, DateTime(2026));
    expect(jsonEncode(zoe), jsonEncode(accounts.last));
    expect(container.read(userProvider)!.credentials.url, server.url);
    expect(container.read(serverUrlProvider), server.url);
    expect(server.withToken, isEmpty);
  });

  test('another server is refused and gets no token', () async {
    final other = await _Server.start(id: 'other');
    final account = _account('nina', gone);
    await save([account]);
    expect(await change(account, other.url, confirmed: true), ServerAddressResult.otherServer);
    expect(saved().single.credentials.url, gone);
    expect(other.withToken, isEmpty);
  });

  test('an address that sends elsewhere: the one it leads to is kept', () async {
    final server = await _Server.start();
    final old = await _Server.start()
      ..movedTo = server.url;
    final account = _account('nina', gone);
    await save([account]);
    expect(await change(account, old.url), ServerAddressResult.saved);
    expect(saved().single.credentials.url, server.url);
    expect(old.withToken, isEmpty);
  });

  test('an account behind a code is not moved by another one', () async {
    final server = await _Server.start();
    final locked = _account('nina', gone).copyWith(authMethod: Authentication.passcode, localPin: '1234');
    final open = _account('paul', gone);
    await save([locked, open]);
    await change(open, server.url);
    expect(saved().map((account) => account.credentials.url), [gone, server.url]);
    await change(locked, server.url);
    expect(saved().map((account) => account.credentials.url), [server.url, server.url]);
  });

  test('a server that is back is no longer listed as lost', () async {
    final server = await _Server.start();
    final url = server.url;
    await server.stop();
    await save([_account('nina', url)]);
    container.read(authProvider.notifier).getSavedAccounts();
    container
        .read(clientSettingsProvider.notifier)
        .update((settings) => settings.copyWith(serverAnswerTimeout: const Duration(seconds: 1)));
    container.listen(unreachableAccountsProvider, (_, _) {});
    expect(await container.read(unreachableAccountsProvider.future), hasLength(1));
    await _Server.start(port: Uri.parse(url).port);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(await container.read(unreachableAccountsProvider.future), isEmpty);
  });

  test('a paused download moves too, and stays paused', () async {
    final server = await _Server.start();
    final downloader = _PausedDownload(DownloadTask(taskId: 'film', url: '$gone/film'));
    container = ProviderContainer(
      parent: container,
      overrides: [
        backgroundDownloaderProvider.overrideWith(() => _Downloads(downloader)),
        pausedDownloadsProvider.overrideWithValue(downloader),
        serverAddressProvider,
      ],
    );
    addTearDown(container.dispose);
    container.read(downloadTasksProvider('film').notifier).state = DownloadStream(
      id: 'film',
      task: downloader.task,
      progress: 0.4,
      status: TaskStatus.paused,
    );
    final account = _account('nina', gone);
    await save([account]);
    await change(account, server.url);
    expect(downloader.resumed, isFalse);
    expect(downloader.task.url, '${server.url}/film');
    final shown = container.read(downloadTasksProvider('film'));
    expect((shown.status, shown.progress, shown.task?.url), (TaskStatus.paused, 0.4, '${server.url}/film'));
  });

  test('a redirect to another place, or to a less safe one', () {
    String? leads(String from, String to) => redirectedServer(Uri.parse(from), Uri.parse(to));
    const info = '/System/Info/Public';
    expect(leads('http://a$info', 'https://a$info'), 'https://a');
    expect(leads('http://a$info', 'https://b:8920/jellyfin/system/info/public/'), 'https://b:8920/jellyfin');
    expect(leads('http://a$info', 'https://b/'), 'https://b');
    expect(leads('https://a$info', 'http://a$info'), isNull);
    expect(leads('http://a$info', 'ftp://a$info'), isNull);
  });

  test('no answer, or no address at all: nothing changes', () async {
    final account = _account('nina', 'http://old');
    await save([account]);
    for (final typed in ['http://nobody.invalid', '', 'not an address', 'http://']) {
      expect(await change(account, typed), ServerAddressResult.noAnswer, reason: typed);
    }
    expect(saved().single.credentials.url, 'http://old');
  });

  group('an account without a server id', () {
    test('learns it from its old address when that one still answers', () async {
      final old = await _Server.start();
      final server = await _Server.start();
      final accounts = [_account('nina', old.url, serverId: ''), _account('paul', old.url, serverId: '')];
      await save(accounts);
      expect(await change(accounts.first, server.url), ServerAddressResult.saved);
      expect(saved().map((account) => account.credentials.serverId), ['home', 'home']);
      expect(saved().map((account) => account.credentials.url), [server.url, server.url]);
      expect(server.withToken, isEmpty);
    });

    test('is refused when its old address answers as another server', () async {
      final old = await _Server.start();
      final other = await _Server.start(id: 'other');
      final account = _account('nina', old.url, serverId: '');
      await save([account]);
      expect(await change(account, other.url, confirmed: true), ServerAddressResult.otherServer);
      expect(other.withToken, isEmpty);
    });

    test('asks first when the old address is silent, and only then shows its token', () async {
      final server = await _Server.start();
      final account = _account('nina', gone, serverId: '');
      await save([account]);
      container.read(userProvider.notifier).loginUser(account);
      expect(await change(account, server.url), ServerAddressResult.needsConfirmation);
      expect(server.withToken, isEmpty);
      expect(saved().single.credentials.url, gone);

      expect(await change(account, server.url, confirmed: true), ServerAddressResult.saved);
      expect(server.withToken, ['/Users/Me']);
      expect(saved().single.credentials.url, server.url);
      expect(saved().single.credentials.serverId, 'home');
      expect(container.read(userProvider)!.credentials.serverId, 'home');
    });

    test('is refused where its token belongs to someone else', () async {
      final server = await _Server.start(userId: 'paul');
      final account = _account('nina', gone, serverId: '');
      await save([account]);
      expect(await change(account, server.url, confirmed: true), ServerAddressResult.unknownSession);
      expect(saved().single.credentials.url, gone);
    });
  });

  test('what is typed or pasted becomes an address', () {
    expect(cleanServerAddress(' https://cine.example/ '), 'https://cine.example');
    expect(cleanServerAddress('https://cine.example/web/#/home.html'), 'https://cine.example');
    expect(cleanServerAddress('https://cine.example/jellyfin/web'), 'https://cine.example/jellyfin');
    expect(cleanServerAddress('https://cine.example/webtoons'), 'https://cine.example/webtoons');
    expect(cleanServerAddress('192.168.1.2:8096'), '192.168.1.2:8096');
    expect(moveUrl('http://a:80/x?y=1', from: 'http://a:80/', to: 'https://b'), 'https://b/x?y=1');
    expect(moveUrl('http://a:8096/x', from: 'http://a:80', to: 'https://b'), 'http://a:8096/x');
  });

  group('sign-in with an address in config.json', () {
    late _Server bundled;
    setUp(() async {
      bundled = await _Server.start();
      FladderConfig.fromJson({'baseUrl': bundled.url});
    });

    String? shown() => container.read(authProvider).serverLoginModel?.tempCredentials.url;

    test('the typed one is used next time, until the usual one is asked for', () async {
      final typed = await _Server.start(id: 'other');
      final auth = container.read(authProvider.notifier);
      await auth.initModel();
      expect((shown(), container.read(authProvider).hasBaseUrl), (bundled.url, true));

      auth.chooseServer();
      expect((shown(), container.read(authProvider).hasBaseUrl), (null, false));
      await auth.typeServer(typed.url);
      await auth.initModel();
      expect((shown(), container.read(authProvider).hasBaseUrl), (typed.url, false));

      await auth.useBundledServer();
      expect((shown(), container.read(authProvider).hasBaseUrl), (bundled.url, true));
      await auth.initModel();
      expect(shown(), bundled.url);
    });

    test('the usual one typed by hand still follows config.json', () async {
      final auth = container.read(authProvider.notifier);
      await auth.initModel();
      auth.chooseServer();
      await auth.typeServer(bundled.url);
      expect(container.read(authProvider).hasBaseUrl, isTrue);
      expect(container.read(sharedUtilityProvider).typedServerUrl, isNull);
    });

    test('one that sends elsewhere gives way to where it leads', () async {
      final typed = await _Server.start(id: 'other');
      final old = await _Server.start()
        ..movedTo = typed.url;
      final auth = container.read(authProvider.notifier);
      await auth.initModel();
      auth.chooseServer();
      await auth.typeServer(old.url);
      expect((shown(), container.read(sharedUtilityProvider).typedServerUrl), (typed.url, typed.url));
    });

    test('the usual one, slow to answer, does not take the place of the one just typed', () async {
      final typed = await _Server.start(id: 'other');
      bundled.delay = const Duration(milliseconds: 400);
      final auth = container.read(authProvider.notifier);
      final start = auth.initModel();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      auth.chooseServer();
      await auth.typeServer(typed.url);
      await start;
      await Future<void>.delayed(const Duration(seconds: 1));
      final credentials = container.read(authProvider).serverLoginModel?.tempCredentials;
      expect((credentials?.url, credentials?.serverId), (typed.url, 'other'));
      expect(container.read(authProvider).hasBaseUrl, isFalse);
      expect(container.read(sharedUtilityProvider).typedServerUrl, typed.url);
    });

    test('the usual one, slow to answer, closes neither the form nor the choice of the user', () async {
      await save([_account('nina', bundled.url)]);
      bundled.delay = const Duration(milliseconds: 200);
      final auth = container.read(authProvider.notifier);
      final start = auth.initModel();
      expect(container.read(authProvider).screen, LoginScreenType.users);
      expect(container.read(authProvider).accounts, hasLength(1));
      auth.addNewUser();
      await start;
      expect(container.read(authProvider).screen, LoginScreenType.login);

      auth.chooseServer();
      auth.goUserSelect();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect((shown(), container.read(authProvider).screen), (bundled.url, LoginScreenType.users));
    });

    test('an update with a new address in config.json takes the place of the typed one', () async {
      final typed = await _Server.start(id: 'other');
      final auth = container.read(authProvider.notifier);
      await auth.initModel();
      auth.chooseServer();
      await auth.typeServer(typed.url);
      final moved = await _Server.start();
      FladderConfig.fromJson({'baseUrl': moved.url});
      await auth.initModel();
      expect((shown(), container.read(authProvider).hasBaseUrl), (moved.url, true));
    });

    test('one that does not answer is not kept', () async {
      final auth = container.read(authProvider.notifier);
      await auth.initModel();
      auth.chooseServer();
      await auth.typeServer(gone);
      await auth.initModel();
      expect((shown(), container.read(authProvider).hasBaseUrl), (bundled.url, true));
    });

    group('a link to another server', () {
      late _Server named;
      late AuthNotifier auth;
      setUp(() async {
        named = await _Server.start(id: 'other');
        auth = container.read(authProvider.notifier);
        await auth.initModel();
      });
      List<(String, String)> saved() => [
        for (final account in container.read(sharedUtilityProvider).getAccounts())
          (account.credentials.url, account.credentials.token),
      ];

      test('is only the default once somebody signed in there', () async {
        expect(await auth.useServerOfLink(named.url), isTrue);
        expect(container.read(sharedUtilityProvider).typedServerUrl, isNull);
        await auth.initModel();
        expect(shown(), bundled.url);

        await auth.useServerOfLink(named.url);
        await auth.authenticateByName('nina', 'password');
        expect(saved(), [(named.url, 'secret-of-other')]);
        await auth.initModel();
        expect(shown(), named.url);
      });

      test('opened while a sign-in waits for its answer: that answer is dropped', () async {
        bundled.delay = const Duration(milliseconds: 400);
        final first = auth.authenticateByName('nina', 'password');
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await auth.useServerOfLink(named.url);
        expect((await first)?.body, isNull);
        expect(saved(), isEmpty);
        expect(container.read(userProvider), isNull);

        await auth.authenticateByName('zoe', 'password');
        expect(saved(), [(named.url, 'secret-of-other')]);
      });

      test('opened right after the sign-in was asked for: the password still goes where it was meant to', () async {
        final first = auth.authenticateByName('nina', 'password');
        await auth.useServerOfLink(named.url);
        await first;
        expect(bundled.signIns, ['nina']);
        expect(named.signIns, isEmpty);
        expect(saved(), isEmpty);
      });
    });

    test('going back without choosing finds the usual one again', () async {
      final auth = container.read(authProvider.notifier);
      await auth.initModel();
      auth.chooseServer();
      auth.goUserSelect();
      await Future.delayed(const Duration(milliseconds: 300));
      expect((shown(), container.read(authProvider).hasBaseUrl), (bundled.url, true));
    });
  });

  test('a JellyBot address nobody typed does not hide the next one of config.json', () async {
    final preferences = container.read(sharedPreferencesProvider);
    FladderConfig.fromJson({'jellybotBaseUrl': 'https://bot.old'});
    // Saved by confirming the address shown, before this was told apart.
    await preferences.setString('jellybotBaseUrl', 'https://bot.old');
    String? address() => jellybotConnectionFor(preferences, null)?.url;
    final bot = container.read(currentJellybotProvider.notifier);
    await bot.setUrl('https://bot.old');
    FladderConfig.fromJson({'jellybotBaseUrl': 'https://bot.new'});
    expect(address(), 'https://bot.new');

    await bot.setUrl('https://bot.typed');
    expect(address(), 'https://bot.typed');
    await bot.setUrl(' ');
    expect(address(), 'https://bot.new');
    expect(container.read(currentJellybotProvider)?.url, 'https://bot.new');
  });
}
