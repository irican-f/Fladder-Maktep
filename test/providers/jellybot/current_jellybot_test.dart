import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';

import '../../regressions/support/harness.dart';

/// A Jellyfin with the plugin, and what it answers about JellyBot. [answer] null: no plugin (404).
class _Jellyfin {
  _Jellyfin._(this._server);

  static Future<_Jellyfin> start(Object? answer) async {
    final jellyfin = _Jellyfin._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0))..answer = answer;
    jellyfin._server.listen(jellyfin._serve);
    addTearDown(() => jellyfin._server.close(force: true));
    return jellyfin;
  }

  final HttpServer _server;
  Object? answer;
  int status = HttpStatus.ok;
  int asked = 0;

  String get url => 'http://127.0.0.1:${_server.port}';

  void _serve(HttpRequest request) {
    final response = request.response..headers.contentType = ContentType.json;
    if (request.uri.path == '/JellyMaktep/JellyBot') {
      asked++;
      expect(request.headers.value('authorization'), contains('secret-'));
      response.statusCode = answer == null ? HttpStatus.notFound : status;
      response.write(jsonEncode(answer ?? {}));
    } else {
      response.write(jsonEncode({'Id': 'home', 'ServerName': 'home'}));
    }
    response.close().ignore();
  }
}

/// JellyBot behind its gate: lets [id] and [token] in, and remembers what it was shown.
class _Gate {
  _Gate._(this._server);

  static Future<_Gate> start({String id = 'id-1', String token = 'token-1', InternetAddress? address}) async {
    final gate = _Gate._(await HttpServer.bind(address ?? InternetAddress.loopbackIPv4, 0))
      ..id = id
      ..token = token;
    gate._server.listen(gate._serve);
    addTearDown(() => gate._server.close(force: true));
    return gate;
  }

  final HttpServer _server;
  late String id;
  late String token;
  String? redirectTo;
  int status = HttpStatus.forbidden;
  final seen = <(String?, String?)>[];

  String get url => 'http://${_server.address.address}:${_server.port}';

  void _serve(HttpRequest request) {
    final shown = (request.headers.value('P-Access-Token-Id'), request.headers.value('P-Access-Token'));
    seen.add(shown);
    final response = request.response..headers.contentType = ContentType.json;
    if (redirectTo case final target?) {
      response
        ..statusCode = HttpStatus.movedTemporarily
        ..headers.set('location', target);
    } else if (shown != (id, token)) {
      response.statusCode = status;
    }
    response
      ..write('"ok"')
      ..close().ignore();
  }
}

AccountModel _account(String id, _Jellyfin server, {String serverId = 'home'}) => AccountModel(
  name: id,
  id: id,
  avatar: '',
  lastUsed: DateTime(2026),
  credentials: CredentialsModel(token: 'secret-$id', url: server.url, serverId: serverId, deviceId: 'device'),
);

Map<String, Object?> _set(String url, {String id = 'id-1', String token = 'token-1'}) => {
  'Configured': true,
  'Url': url,
  'AccessTokenId': id,
  'AccessToken': token,
};

void main() {
  setUpBench();

  late SharedPreferences preferences;
  late ProviderContainer container;

  ProviderContainer open() {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        jellyfinWebSocketProvider.overrideWith((ref) => const Stream.empty()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(currentJellybotProvider, (_, _) {});
    return container;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FladderConfig.fromJson({});
    preferences = await SharedPreferences.getInstance();
    container = open();
  });

  JellybotConnection? current() => container.read(currentJellybotProvider);
  CurrentJellybot jellybot() => container.read(currentJellybotProvider.notifier);
  Future<void> signIn(AccountModel account) async {
    await container.read(sharedUtilityProvider).addAccount(account);
    container.read(userProvider.notifier).loginUser(account);
    container.read(currentJellybotProvider);
    await jellybot().settled;
  }

  Future<int> callJellybot() async => (await container.read(jellybotApiProvider).apiLogsGet()).statusCode;

  test('nothing anywhere: no JellyBot, and no request leaves', () async {
    await signIn(_account('nina', await _Jellyfin.start(null)));
    expect(container.read(hasJellybotProvider), isFalse);
    await expectLater(callJellybot(), throwsA(isA<JellybotNotSetUp>()));
  });

  test('the server gives the address and the tokens, kept for the next start and the background', () async {
    final gate = await _Gate.start();
    final server = await _Jellyfin.start(_set(gate.url));
    await signIn(_account('nina', server));
    expect(current()?.source, JellybotSource.server);
    expect(await callJellybot(), 200);
    expect(gate.seen, [('id-1', 'token-1')]);
    expect(server.asked, 1);

    // The next start, with the server silent for a moment: the last answer holds.
    server.status = HttpStatus.serviceUnavailable;
    container = open();
    await signIn(_account('nina', server));
    expect(current()?.url, gate.url);
    expect(jellybotConnectionFor(preferences, _account('nina', server).credentials)?.token, 'token-1');
  });

  test('"not set" hides it, config.json or not, and it is back when the server says so', () async {
    FladderConfig.fromJson({'jellybotBaseUrl': 'http://bundled'});
    final gate = await _Gate.start();
    final server = await _Jellyfin.start(_set(gate.url));
    await signIn(_account('nina', server));
    server.answer = {'Configured': false};
    await jellybot().ask();
    expect(container.read(hasJellybotProvider), isFalse);

    server.answer = _set(gate.url);
    container.read(jellyMaktepJellybotSignalProvider).add(null);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(container.read(hasJellybotProvider), isTrue);
  });

  test('a server without the plugin: config.json, as before', () async {
    FladderConfig.fromJson({
      'jellybotBaseUrl': 'http://bundled',
      'jellybotAccessTokenId': 'id-0',
      'jellybotAccessToken': 'token-0',
    });
    await signIn(_account('nina', await _Jellyfin.start(null)));
    expect(
      (current()?.source, current()?.url, current()?.token),
      (JellybotSource.bundled, 'http://bundled', 'token-0'),
    );
  });

  test('typed by hand wins, and gets the tokens of the server only for the same host and scheme', () async {
    final gate = await _Gate.start();
    await signIn(_account('nina', await _Jellyfin.start(_set('https://bot.example'))));
    await jellybot().setUrl('https://bot.example/other');
    expect((current()?.source, current()?.token), (JellybotSource.typed, 'token-1'));
    for (final elsewhere in ['http://bot.example', 'https://bot.example:444', 'https://bot.example.evil', gate.url]) {
      await jellybot().setUrl(elsewhere);
      expect((current()?.url, current()?.tokenId, current()?.token), (elsewhere, null, null));
    }
    await callJellybot();
    expect(gate.seen, [(null, null)]);

    // The same address as the server's is no choice of its own.
    await jellybot().setUrl('https://bot.example/');
    expect(current()?.source, JellybotSource.server);
    await jellybot().setUrl(gate.url);
    await jellybot().setUrl(' ');
    expect(current()?.source, JellybotSource.server);
  });

  test('tokens typed by hand stay with the address they were typed for', () async {
    await jellybot().setUrl('https://mine.example');
    await jellybot().setToken(id: 'my-id');
    await jellybot().setToken(token: 'my-token');
    expect((current()?.tokenId, current()?.token), ('my-id', 'my-token'));
    await jellybot().setUrl('https://other.example');
    expect(current()?.token, isNull);
    await jellybot().setUrl('https://mine.example');
    expect(current()?.token, 'my-token');
    await jellybot().setToken(token: '');
    expect(current()?.token, isNull);
  });

  test('no redirect is followed: neither token goes on', () async {
    final elsewhere = await _Gate.start();
    final gate = await _Gate.start()
      ..redirectTo = elsewhere.url;
    await signIn(_account('nina', await _Jellyfin.start(_set(gate.url))));
    expect(await callJellybot(), 302);
    expect(elsewhere.seen, isEmpty);
  });

  test('refused by the gate: the server is asked once more, and the new tokens pass', () async {
    final gate = await _Gate.start();
    final server = await _Jellyfin.start(_set(gate.url));
    await signIn(_account('nina', server));
    gate
      ..id = 'id-2'
      ..token = 'token-2';
    server.answer = _set(gate.url, id: 'id-2', token: 'token-2');
    expect(await Future.wait([callJellybot(), callJellybot(), callJellybot()]), [200, 200, 200]);
    expect(server.asked, 2);
    expect(current()?.token, 'token-2');
  });

  for (final status in [401, 403]) {
    test('still refused with $status: asked once, then no loop', () async {
      final gate = await _Gate.start(id: 'nobody', token: 'nobody')
        ..status = status;
      final server = await _Jellyfin.start(_set(gate.url));
      await signIn(_account('nina', server));
      for (var i = 0; i < 4; i++) {
        expect(await callJellybot(), status);
      }
      expect(server.asked, 2);
      expect(gate.seen, hasLength(4));
    });
  }

  test('old tokens typed on a TV give way once the gate refuses them', () async {
    final gate = await _Gate.start();
    await jellybot().setUrl(gate.url);
    await jellybot().setToken(id: 'id-old');
    await jellybot().setToken(token: 'token-old');
    final server = await _Jellyfin.start(_set('${gate.url}/'));
    await signIn(_account('nina', server));
    expect(await callJellybot(), 200);
    expect(await callJellybot(), 200);
    expect(gate.seen, [('id-old', 'token-old'), ('id-1', 'token-1'), ('id-1', 'token-1')]);
  });

  test('another server gets nothing of it, and coming back finds it again', () async {
    final server = await _Jellyfin.start(_set('https://bot.example'));
    final other = await _Jellyfin.start(null);
    await signIn(_account('nina', server));
    await signIn(_account('zoe', other, serverId: 'other'));
    expect(current(), isNull);
    server.status = HttpStatus.serviceUnavailable;
    await signIn(_account('nina', server));
    expect(current()?.url, 'https://bot.example');
  });

  test('signing out the last account of a server forgets it', () async {
    final server = await _Jellyfin.start(_set('https://bot.example'));
    final (nina, paul) = (_account('nina', server), _account('paul', server));
    await signIn(nina);
    await signIn(paul);
    bool kept() => preferences.getKeys().any((key) => '${preferences.get(key)}'.contains('token-1'));
    await container.read(sharedUtilityProvider).removeAccount(nina);
    expect(kept(), isTrue);
    await container.read(sharedUtilityProvider).removeAccount(paul);
    expect(kept(), isFalse);
  });

  test('a connection never prints its tokens', () {
    const connection = JellybotConnection(
      url: 'https://bot.example',
      source: JellybotSource.server,
      tokenId: 'id-1',
      token: 'token-1',
    );
    expect('$connection', isNot(contains('-1')));
  });
}
