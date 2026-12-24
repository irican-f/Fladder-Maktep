import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/jellybot_connection.dart';

export 'package:fladder/util/jellybot_connection.dart' show JellybotConnection, JellybotSource, jellybotConnectionFor;

part 'current_jellybot_provider.g.dart';

/// Whether there is a JellyBot for the signed-in account. Everything about JellyBot asks this first, and shows nothing
/// without one. A JellyBot that is down, or a plugin that does not answer for a moment, is still there.
@Riverpod(keepAlive: true)
bool hasJellybot(Ref ref) => ref.watch(currentJellybotProvider.select((connection) => connection != null));

/// The JellyBot of the signed-in account. Its server is asked at the start, after a sign-in or a new address, when the
/// admin changes it, and once more when the gate refuses; until then what it said last holds.
@Riverpod(keepAlive: true)
class CurrentJellybot extends _$CurrentJellybot {
  Future<void>? _asking;
  Future<void> _first = Future.value();
  DateTime? _refusedAt;

  @override
  JellybotConnection? build() {
    ref.watch(sharedPreferencesProvider);
    final account = ref.watch(
      userProvider.select((user) => user == null ? null : (user.id, user.credentials.serverId, user.credentials.url)),
    );
    if (account != null) {
      _refusedAt = null;
      _asking = null;
      _first = Future.microtask(ask);
      final signals = ref.read(jellyMaktepJellybotSignalProvider).stream.listen((_) => ask());
      ref.onDispose(signals.cancel);
    }
    return _resolve();
  }

  CredentialsModel? get _account => ref.read(userProvider)?.credentials;

  JellybotConnection? _resolve() => jellybotConnectionFor(ref.read(sharedPreferencesProvider), _account);

  /// Done once the server was asked for this account, whatever came of it. At once when it is already known.
  Future<void> get settled => state == null ? _first : Future.value();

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
    final account = _account;
    if (account == null) return;
    try {
      final response = await ref
          .read(jellyApiProvider)
          .api
          .client
          .get<String, String>(Uri.parse('/JellyMaktep/JellyBot'));
      final kept = JellybotOfServers(ref.read(sharedPreferencesProvider));
      // Signed out meanwhile: nothing to keep.
      final key = JellybotOfServers.keyOf(account);
      final accounts = ref.read(sharedUtilityProvider).getAccounts();
      if (!accounts.any((other) => JellybotOfServers.keyOf(other.credentials) == key)) return;
      if (response.statusCode == 404) {
        await kept.set(account, null);
      } else if (response.isSuccessful) {
        await kept.set(account, _read(response.bodyString));
      } else {
        log('JellyMaktep did not say where JellyBot is: ${response.statusCode}');
        return;
      }
    } catch (e) {
      log('JellyMaktep did not say where JellyBot is: ${e.runtimeType}');
      return;
    }
    if (ref.mounted) {
      state = _resolve();
    }
  }

  static JellybotTokens _read(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    String? text(String key) => switch (json[key]) {
      final String value when value.trim().isNotEmpty => value.trim(),
      _ => null,
    };
    final url = text('Url');
    if (json['Configured'] is! bool || url != null && !sameOrigin(url, url)) {
      throw const FormatException('Not the answer of JellyMaktep');
    }
    return json['Configured'] == true
        ? (url: url, id: text('AccessTokenId'), token: text('AccessToken'))
        : (url: null, id: null, token: null);
  }

  /// The gate refused [refused]: what to try instead, once, or null. JellyBot refuses for reasons of its own too, so
  /// the server is not asked each time.
  Future<JellybotConnection?> afterRefusal(JellybotConnection refused) async {
    JellybotConnection? changed() => state?.shows(refused) == false ? state : null;
    if (changed() case final other?) return other;
    final last = _refusedAt;
    if (_asking == null && last != null && DateTime.now().difference(last) < FladderConfig.jellybotRefusalPause) {
      return null;
    }
    _refusedAt = DateTime.now();
    await ask();
    if (!ref.mounted) return null;
    if (changed() case final other?) return other;
    // Typed by hand for the same gate, long ago perhaps: the server's own are tried.
    final account = _account;
    final given = account == null ? null : JellybotOfServers(ref.read(sharedPreferencesProvider)).of(account);
    if (given == null || given.id == null || given.token == null || !sameOrigin(given.url, refused.url)) return null;
    final other = JellybotConnection(url: refused.url, source: refused.source, tokenId: given.id, token: given.token);
    return other.shows(refused) ? null : other;
  }

  /// [passed] went through where the tokens in use did not: the typed ones are of no use any more.
  Future<void> passedInstead(JellybotConnection passed) async {
    if (ref.mounted && state?.shows(passed) == false) {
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
