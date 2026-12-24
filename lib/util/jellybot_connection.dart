import 'dart:convert';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/util/fladder_config.dart';

enum JellybotSource { typed, server, bundled }

/// Where JellyBot is, and what its gate (Pangolin) wants to see. Never printed with its tokens.
class JellybotConnection {
  final String url;
  final JellybotSource source;
  final String? tokenId;
  final String? token;
  const JellybotConnection({required this.url, required this.source, this.tokenId, this.token});

  bool get hasTokens => tokenId != null && token != null;

  /// The gate sees no difference: same place, same tokens.
  bool shows(JellybotConnection other) =>
      tokenId == other.tokenId && token == other.token && sameOrigin(url, other.url);

  @override
  bool operator ==(Object other) =>
      other is JellybotConnection &&
      other.url == url &&
      other.source == source &&
      other.tokenId == tokenId &&
      other.token == token;

  @override
  int get hashCode => Object.hash(url, source, tokenId, token);

  @override
  String toString() => 'JellybotConnection($url, ${source.name}${hasTokens ? ', with tokens' : ''})';
}

/// Tokens and the address they came with.
typedef JellybotTokens = ({String? url, String? id, String? token});

/// A clear answer of a server: what its JellyMaktep plugin gives (without a `url`: "not set"), or null for no plugin.
typedef JellybotAnswer = ({JellybotTokens? given});

/// Asks the server of [client], signed in, where its JellyBot is. Null when nothing clear came back.
Future<JellybotAnswer?> askForJellybot(ChopperClient client) async {
  try {
    final response = await client.get<String, String>(Uri.parse('/JellyMaktep/JellyBot'));
    if (response.isSuccessful) return (given: _readAnswer(response.bodyString));
    // A proxy in front of a Jellyfin that is down says 404 too.
    if (response.statusCode == 404) {
      final info = await client.get<String, String>(Uri.parse('/System/Info/Public'));
      if (info.isSuccessful && (jsonDecode(info.bodyString) as Map)['Id'] is String) return (given: null);
    }
    log('JellyMaktep did not say where JellyBot is: ${response.statusCode}');
  } catch (e) {
    log('JellyMaktep did not say where JellyBot is: ${e.runtimeType}');
  }
  return null;
}

JellybotTokens _readAnswer(String body) {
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

/// What the JellyMaktep plugin of each server said, kept beside the accounts: for the start without a network and the
/// background check. Known by server, so an account of another one never gets them.
class JellybotOfServers {
  final SharedPreferences prefs;
  const JellybotOfServers(this.prefs);

  static const _key = 'jellybotOfServers';

  /// An account from before the server ids were kept goes by its address.
  static String keyOf(CredentialsModel credentials) =>
      credentials.serverId.isEmpty ? credentials.url : credentials.serverId.replaceAll('-', '').toLowerCase();

  Map<String, dynamic> get _all {
    try {
      return jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  Future<void> _save(Map<String, dynamic> all) =>
      all.isEmpty ? prefs.remove(_key) : prefs.setString(_key, jsonEncode(all));

  /// Null: the server never said. Without a `url`: it said that there is none.
  JellybotTokens? of(CredentialsModel credentials) => switch (_all[keyOf(credentials)]) {
    final Map<String, dynamic> saved => (
      url: saved['url'] as String?,
      id: saved['id'] as String?,
      token: saved['token'] as String?,
    ),
    _ => null,
  };

  Future<void> set(CredentialsModel credentials, JellybotTokens? answer) => _save({
    ..._all..remove(keyOf(credentials)),
    if (answer != null) keyOf(credentials): {'url': ?answer.url, 'id': ?answer.id, 'token': ?answer.token},
  });

  /// Forgets the servers none of [accounts] is on.
  Future<void> keepOnly(Iterable<AccountModel> accounts) async {
    final all = _all;
    final keys = {for (final account in accounts) keyOf(account.credentials)};
    if (all.keys.any((key) => !keys.contains(key))) {
      await _save({
        for (final entry in all.entries)
          if (keys.contains(entry.key)) entry.key: entry.value,
      });
    }
  }
}

/// The address and tokens typed in the settings, one for the whole device.
class TypedJellybot {
  final SharedPreferences prefs;
  const TypedJellybot(this.prefs);

  static const _url = 'jellybotBaseUrl';
  static const _id = 'jellybotAccessTokenId';
  static const _token = 'jellybotAccessToken';
  static const _tokensFor = 'jellybotAccessTokenFor';

  String? get url => _text(_url);
  Future<void> setUrl(String? url) async {
    if (_text(_tokensFor) == null && (_text(_id) ?? _text(_token)) != null) {
      final before = tokens.url;
      before == null ? await clearTokens() : await _set(_tokensFor, before);
    }
    await _set(_url, url);
  }

  /// The server gives [given] itself: typed too, it is no choice, and would outlive it once JellyBot moves.
  Future<void> dropSameUrl(String? given) async {
    if (url case final typed? when given != null && _bare(typed) == _bare(given)) {
      await setUrl(null);
    }
  }

  /// Typed before the address was kept with them, they were for the address of then: [setUrl] writes it down.
  JellybotTokens get tokens =>
      (url: _text(_tokensFor) ?? url ?? FladderConfig.jellybotBaseUrl, id: _text(_id), token: _text(_token));

  /// Null leaves a value as it is, an empty one clears it. Tokens typed for another address are dropped.
  Future<void> setTokens({required String url, String? id, String? token}) async {
    if (!sameOrigin(tokens.url, url)) {
      await clearTokens();
    }
    await _set(_tokensFor, url);
    if (id != null) await _set(_id, id);
    if (token != null) await _set(_token, token);
  }

  Future<void> clearTokens() async {
    for (final key in [_id, _token, _tokensFor]) {
      await prefs.remove(key);
    }
  }

  String? _text(String key) => switch (prefs.getString(key)?.trim()) {
    null || '' => null,
    final text => text,
  };

  Future<void> _set(String key, String? value) =>
      value == null || value.trim().isEmpty ? prefs.remove(key) : prefs.setString(key, value.trim());
}

/// Same scheme, host and port: where a token may go.
bool sameOrigin(String? a, String? b) {
  final (from, to) = (Uri.tryParse(a ?? ''), Uri.tryParse(b ?? ''));
  return from != null &&
      to != null &&
      from.host.isNotEmpty &&
      (from.isScheme('http') || from.isScheme('https')) &&
      from.scheme == to.scheme &&
      from.host == to.host &&
      from.port == to.port;
}

String _bare(String url) => url.trim().replaceFirst(RegExp(r'/+$'), '');

/// The JellyBot of an account, or null when there is none. Typed by hand, then what its server said, then config.json
/// (for a server without the plugin, and development). Works in the background too: only [prefs] and a loaded
/// [FladderConfig].
JellybotConnection? jellybotConnectionFor(SharedPreferences prefs, CredentialsModel? account) {
  final typed = TypedJellybot(prefs);
  final given = account == null ? null : JellybotOfServers(prefs).of(account);
  final bundledUrl = FladderConfig.jellybotBaseUrl;
  // Confirmed as it was shown, or the same as the server's: no choice of its own, it would hide the next one.
  final isOwnChoice = switch (typed.url) {
    null => false,
    final url => ![given?.url, bundledUrl].nonNulls.map(_bare).contains(_bare(url)),
  };
  final (url, source) = isOwnChoice
      ? (typed.url, JellybotSource.typed)
      : given != null
      ? (given.url, JellybotSource.server)
      : (bundledUrl, JellybotSource.bundled);
  if (url == null) return null;

  final bundled = (url: bundledUrl, id: FladderConfig.jellybotAccessTokenId, token: FladderConfig.jellybotAccessToken);
  final tokens = [
    typed.tokens,
    ?given,
    bundled,
  ].where((tokens) => tokens.id != null && tokens.token != null && sameOrigin(tokens.url, url)).firstOrNull;
  return JellybotConnection(url: url, source: source, tokenId: tokens?.id, token: tokens?.token);
}
