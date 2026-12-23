import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/update_notifications_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';

class _SignedInUser extends User {
  @override
  AccountModel? build() => AccountModel(
    name: 'bob',
    id: 'bob',
    avatar: '',
    lastUsed: DateTime(2026),
    credentials: CredentialsModel.createNewCredentials().copyWith(token: 'bob-token'),
  );
}

void main() {
  late HttpServer server;
  late ProviderContainer container;
  var canAdd = true;
  var status = HttpStatus.ok;
  Object? answer;
  final requests = <({String method, Uri uri, Object? body})>[];

  setUp(() async {
    FladderConfig.fromJson(const {});
    canAdd = true;
    status = HttpStatus.ok;
    answer = null;
    requests.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final access = request.uri.path == '/api/me/access';
      final body = await utf8.decodeStream(request);
      if (!access) {
        requests.add((method: request.method, uri: request.uri, body: body.isEmpty ? null : jsonDecode(body)));
      }
      request.response
        ..statusCode = access ? HttpStatus.ok : status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(access ? {'canAdd': canAdd} : answer));
      await request.response.close();
    });
    SharedPreferences.setMockInitialValues({'jellybotBaseUrl': 'http://127.0.0.1:${server.port}'});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        userProvider.overrideWith(_SignedInUser.new),
        supportsNotificationsProvider.overrideWithValue(false),
      ],
    );
    addTearDown(container.dispose);
  });

  tearDown(() => server.close(force: true));

  group('does JellyBot know books', () {
    Future<bool> ask(int code) {
      status = code;
      container.invalidate(jellybotKnowsBooksProvider);
      return container.read(jellybotKnowsBooksProvider.future);
    }

    test('yes when it refuses an add without a release, no when it has no such route', () async {
      expect(await ask(400), isTrue);
      expect(requests.single.uri.path, '/api/add/book');
      expect(requests.single.body, {'releaseRefs': <String>[], 'title': ''});
      for (final code in [404, 405, 401, 403, 503]) {
        expect(await ask(code), isFalse, reason: '$code');
      }
    });

    test('no when unreachable', () async {
      await container.read(jellybotKnowsBooksProvider.future);
      await server.close(force: true);
      expect(await ask(400), isFalse);
    });

    test('not asked for a user who cannot add', () async {
      canAdd = false;
      expect(await ask(400), isFalse);
      expect(requests, isEmpty);
    });
  });

  group('add flow of a book', () {
    final group = AddTitleDto.fromJson({
      'type': 'book',
      'title': 'Overlord',
      'posterUrl': 'https://img/p.jpg',
      'book': {
        'novel': true,
        'tomes': 12,
        'releaseRefs': ['r1.a', 'r1.b'],
      },
    });

    Future<JellybotAddFlowState> add(int code, Object? body) async {
      status = code;
      answer = body;
      final flow = container.read(jellybotAddFlowProvider.notifier)..startGroup(group);
      expect(container.read(jellybotAddFlowProvider)?.step, AddFlowStep.confirming);
      await flow.confirmGroup();
      final state = container.read(jellybotAddFlowProvider);
      return state!;
    }

    test('sends every release at once and keeps the partial result', () async {
      final state = await add(200, {
        'title': 'Overlord (Roman)',
        'added': 1,
        'alreadyFollowed': 0,
        'failed': 1,
        'sites': null,
      });
      expect(requests.single.uri.path, '/api/add/book');
      expect(requests.single.body, {
        'releaseRefs': ['r1.a', 'r1.b'],
        'title': 'Overlord',
        'posterUrl': 'https://img/p.jpg',
      });
      expect(state.step, AddFlowStep.success);
      expect(state.mediaTitle, 'Overlord (Roman)');
      expect((state.bookResult?.added, state.bookResult?.failed), (1, 1));
    });

    test('409, 400 and a gateway time-out, then a retry goes back through the book route', () async {
      expect((await add(409, 'This series is already followed.')).failure, AddFlowFailure.alreadyAdded);
      expect((await add(400, 'Extraction failed')).failure, AddFlowFailure.extractionFailed);
      expect((await add(504, null)).failure, AddFlowFailure.timedOut);
      requests.clear();
      status = 200;
      answer = {'title': 'Overlord', 'added': 2, 'alreadyFollowed': 0, 'failed': 0};
      await container.read(jellybotAddFlowProvider.notifier).retry();
      expect(container.read(jellybotAddFlowProvider)?.step, AddFlowStep.success);
      expect(requests.single.uri.path, '/api/add/book');
    });
  });

  test('"Tout" asks for books too, Livres only for them, Films as before', () async {
    answer = {'groups': <Object>[], 'failedProviders': 0};
    for (final tab in [AddSearchTab.all, AddSearchTab.books, AddSearchTab.movies]) {
      await container.read(jellybotAddSearchProvider('one piece', tab).future);
    }
    expect(requests.map((r) => r.body), [
      {'query': 'one piece', 'includeBooks': true},
      {'query': 'one piece', 'category': 'book'},
      {'query': 'one piece', 'category': 'movie'},
    ]);
  });

  test('Mes ajouts asks for books and survives a type it does not know', () async {
    answer = [
      {'id': 'a', 'type': 'book', 'title': 'One Piece', 'state': 'ready', 'tomesReady': 3, 'chaptersReady': null},
      {'id': 'b', 'type': 'podcast', 'title': '?', 'state': 'sleeping'},
    ];
    final additions = await container.read(jellybotAdditionsProvider().future);
    expect(requests.single.uri.queryParameters['includeBooks'], 'true');
    expect(additions.first.type, AddTitleType.book);
    expect(additions, hasLength(2));
  });
}
