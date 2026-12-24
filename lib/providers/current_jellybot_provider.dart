import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/jellybot_connection.dart';

export 'package:fladder/util/jellybot_connection.dart' show JellybotConnection, JellybotSource, jellybotConnectionFor;

part 'current_jellybot_provider.g.dart';

/// Whose JellyBot it is: an answer or a refusal waited for is only good for the account it was asked for.
typedef JellybotAccount = ({String id, String server, String url});

JellybotAccount? jellybotAccountOf(AccountModel? user) =>
    user == null ? null : (id: user.id, server: JellybotOfServers.keyOf(user.credentials), url: user.credentials.url);

/// Whether there is a JellyBot for the signed-in account. Everything about JellyBot asks this first, and shows nothing
/// without one. A JellyBot that is down, or a plugin that does not answer for a moment, is still there.
@Riverpod(keepAlive: true)
bool hasJellybot(Ref ref) => ref.watch(currentJellybotProvider.select((connection) => connection != null));

/// The JellyBot of the signed-in account. Its server is asked at the start, after a sign-in or a new address, when the
/// admin changes it, and once more when the gate refuses; until then what it said last holds. As long as it gave no clear
/// answer, it is asked again when the socket connects and when the app is back online.
@Riverpod(keepAlive: true)
class CurrentJellybot extends _$CurrentJellybot {
  Future<void>? _asking;
  Future<void> _first = Future.value();
  Stopwatch? _sinceRefusal;
  bool _answered = false;

  /// Counts the accounts, for one that left and came back.
  int _turn = 0;

  @override
  JellybotConnection? build() {
    ref.watch(sharedPreferencesProvider);
    final account = ref.watch(userProvider.select(jellybotAccountOf));
    _turn++;
    _answered = false;
    if (account != null) {
      _sinceRefusal = null;
      _asking = null;
      _first = Future.microtask(ask);
      final signals = ref.read(jellyMaktepJellybotSignalProvider).stream.listen((_) => ask());
      ref.onDispose(signals.cancel);
      ref.listen(jellyfinWebSocketConnectedProvider, (_, isConnected) {
        if (isConnected) _askUnlessAnswered();
      });
      ref.listen(offlineStateProvider, (wasOffline, isOffline) {
        if (wasOffline == true && !isOffline) _askUnlessAnswered();
      });
    }
    return _resolve();
  }

  JellybotAccount? get _account => jellybotAccountOf(ref.read(userProvider));

  JellybotConnection? _resolve() =>
      jellybotConnectionFor(ref.read(sharedPreferencesProvider), ref.read(userProvider)?.credentials);

  /// Done once the server was asked for this account, whatever came of it. At once when it is already known.
  Future<void> get settled => state == null ? _first : Future.value();

  Future<void> _askUnlessAnswered() async {
    await _asking;
    if (ref.mounted && !_answered) await ask();
  }

  /// Asks the JellyMaktep plugin. Only a clear answer changes something: the address, "not set", or no plugin (404).
  Future<void> ask() {
    if (_asking case final running?) return running;
    late final Future<void> mine;
    mine = _ask().whenComplete(() {
      if (identical(_asking, mine)) _asking = null;
    });
    return _asking = mine;
  }

  Future<void> _ask() async {
    final (user, turn) = (ref.read(userProvider), _turn);
    if (user == null) return;
    final answer = await askForJellybot(ref.read(jellyApiProvider).api.client);
    // Of another account meanwhile, the request may have gone to its server.
    if (answer == null || !ref.mounted || turn != _turn || _account != jellybotAccountOf(user)) return;
    // Signed out meanwhile: nothing to keep.
    final key = JellybotOfServers.keyOf(user.credentials);
    final accounts = ref.read(sharedUtilityProvider).getAccounts();
    if (!accounts.any((other) => JellybotOfServers.keyOf(other.credentials) == key)) return;
    _answered = true;
    final preferences = ref.read(sharedPreferencesProvider);
    await JellybotOfServers(preferences).set(user.credentials, answer.given);
    await TypedJellybot(preferences).dropSameUrl(answer.given?.url);
    if (ref.mounted) {
      state = _resolve();
    }
  }

  /// The gate refused [refused] to [account]: what to try instead, once, or null, also when another account is signed in
  /// by then. JellyBot refuses for reasons of its own too, so the server is not asked each time.
  Future<JellybotConnection?> afterRefusal(JellybotConnection refused, JellybotAccount? account) async {
    if (!ref.mounted || _account != account) return null;
    JellybotConnection? changed() => state?.shows(refused) == false ? state : null;
    if (changed() case final other?) return other;
    final last = _sinceRefusal;
    if (_asking == null && last != null && last.elapsed < FladderConfig.jellybotRefusalPause) {
      return null;
    }
    _sinceRefusal = Stopwatch()..start();
    await ask();
    if (!ref.mounted || _account != account) return null;
    if (changed() case final other?) return other;
    // Typed by hand for the same gate, long ago perhaps: the server's own are tried.
    final user = ref.read(userProvider);
    final given = user == null ? null : JellybotOfServers(ref.read(sharedPreferencesProvider)).of(user.credentials);
    if (given == null || given.id == null || given.token == null || !sameOrigin(given.url, refused.url)) return null;
    final other = JellybotConnection(url: refused.url, source: refused.source, tokenId: given.id, token: given.token);
    return other.shows(refused) ? null : other;
  }

  /// [passed] went through where the tokens in use did not: the typed ones are of no use any more.
  Future<void> passedInstead(JellybotConnection passed, JellybotAccount? account) async {
    if (ref.mounted && _account == account && state?.shows(passed) == false) {
      await TypedJellybot(ref.read(sharedPreferencesProvider)).clearTokens();
      state = _resolve();
    }
  }

  /// The address typed in the settings, or empty for the server's.
  Future<void> setUrl(String url) async {
    await TypedJellybot(ref.read(sharedPreferencesProvider)).setUrl(url);
    state = _resolve();
    // The server's again: nothing of it is a choice to keep.
    if (state?.source != JellybotSource.typed) {
      await TypedJellybot(ref.read(sharedPreferencesProvider)).setUrl(null);
    }
  }

  /// A token typed in the settings, for the address in use; empty clears it.
  Future<void> setToken({String? id, String? token}) async {
    final url = state?.url;
    if (url == null) return;
    await TypedJellybot(ref.read(sharedPreferencesProvider)).setTokens(url: url, id: id, token: token);
    state = _resolve();
  }
}
