import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';

class _SignedInUser extends User {
  @override
  AccountModel? build() => AccountModel(
    name: 'Bob',
    id: 'bob',
    avatar: '',
    lastUsed: DateTime(2026),
    credentials: CredentialsModel.createNewCredentials().copyWith(token: 'bob-token'),
  );
}

void main() {
  late HttpServer server;
  late int port;
  late int status;
  late String body;
  String? path;
  String? authorization;

  setUp(() async {
    FladderConfig.fromJson(const {});
    path = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    port = server.port;
    server.listen((request) {
      path = request.uri.path;
      authorization = request.headers.value('authorization');
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(body);
      request.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  Future<bool> canAdd({bool configured = true}) async {
    SharedPreferences.setMockInitialValues({if (configured) 'jellybotBaseUrl': 'http://127.0.0.1:$port'});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs), userProvider.overrideWith(_SignedInUser.new)],
    );
    addTearDown(container.dispose);
    return container.read(jellybotCanAddProvider.future);
  }

  test("follows JellyBot's answer for the signed-in user", () async {
    status = HttpStatus.ok;
    body = '{"canAdd":true}';
    expect(await canAdd(), isTrue);
    expect(path, '/api/me/access');
    expect(authorization, 'MediaBrowser Token="bob-token"');

    body = '{"canAdd":false}';
    expect(await canAdd(), isFalse);
  });

  test('keeps offering to add when JellyBot is older than the endpoint, failing or unreachable', () async {
    body = '';
    status = HttpStatus.notFound;
    expect(await canAdd(), isTrue);
    status = HttpStatus.serviceUnavailable;
    expect(await canAdd(), isTrue);
    await server.close(force: true);
    expect(await canAdd(), isTrue);
  });

  test('is false without asking when JellyBot is not configured', () async {
    expect(await canAdd(configured: false), isFalse);
    expect(path, isNull);
  });
}
