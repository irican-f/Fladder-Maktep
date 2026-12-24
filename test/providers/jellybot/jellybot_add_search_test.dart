import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_add_results.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/fladder_config.dart';

class _SignedIn extends User {
  @override
  AccountModel? build() => account('bob');

  static AccountModel account(String name) => AccountModel(
    name: name,
    id: name,
    avatar: '',
    lastUsed: DateTime(2026),
    credentials: CredentialsModel.createNewCredentials().copyWith(token: '$name-token'),
  );

  void become(String name) => state = account(name);
}

Map<String, Object?> _answer(List<String> titles, {bool? complete, String? id, int? revision, int? awaited}) => {
  'groups': [
    for (final title in titles) {'key': title, 'title': title, 'type': 'movie'},
  ],
  'failedProviders': 0,
  'complete': ?complete,
  'searchId': id,
  'revision': ?revision,
  'sitesAwaited': ?awaited,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late HttpServer server;
  late ProviderContainer container;
  final asked = <String>[];

  /// What the server answers, by request; a future holds the request back, as JellyBot does.
  late FutureOr<(int, Object?)> Function(String request, String? token) reply;

  setUp(() async {
    FladderConfig.fromJson(const {});
    asked.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      final name = request.method == 'POST'
          ? 'search ${(jsonDecode(body) as Map)['query']}'
          : '${request.uri.pathSegments.last} ${request.uri.queryParameters['revision']}';
      asked.add(name);
      final (status, answer) = await reply(name, RegExp('[a-z]+-token').stringMatch('${request.headers}'));
      request.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(answer));
      await request.response.close();
    });
    SharedPreferences.setMockInitialValues({'jellybotBaseUrl': 'http://127.0.0.1:${server.port}'});
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        userProvider.overrideWith(_SignedIn.new),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await server.close(force: true);
  });

  /// Every state shown for a search.
  List<AddSearchResponseDto> watch(String query) {
    final shown = <AddSearchResponseDto>[];
    container.listen(
      jellybotAddSearchProvider(query, AddSearchTab.movies),
      (_, next) => next.isLoading || next.value == null ? null : shown.add(next.value!),
      fireImmediately: true,
    );
    return shown;
  }

  Future<void> until(bool Function() condition) async {
    final limit = DateTime.now().add(const Duration(seconds: 10));
    while (!condition() && DateTime.now().isBefore(limit)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(condition(), isTrue);
  }

  String titles(AddSearchResponseDto answer) => answer.groups!.map((g) => g.title).join(' ');

  test('an older JellyBot answers once, and is asked once', () async {
    reply = (_, _) => (200, _answer(['Dune']));
    final shown = watch('dune');
    await until(() => shown.isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(addSearchProgressOf(shown.single), AddSearchProgress.complete);
    expect(asked, ['search dune']);
  });

  test('the first titles show at once, then each site completes them, each answer asked for after the last', () async {
    final slow = Completer<void>();
    reply = (request, _) async => switch (request) {
      'search dune' => (200, _answer(['Dune'], complete: false, id: 'abc', revision: 1, awaited: 2)),
      // Nothing new within the time a request is held: the same answer, which changes nothing on screen.
      'abc 1' when asked.where((a) => a == 'abc 1').length == 1 => (
        200,
        _answer(['Dune'], complete: false, id: 'abc', revision: 1, awaited: 2),
      ),
      'abc 1' => (200, _answer(['Dune', 'Dune 2'], complete: false, id: 'abc', revision: 2, awaited: 1)),
      _ => await slow.future.then((_) => (200, _answer(['Dune', 'Dune 2', 'Dune 3'], complete: true, revision: 3))),
    };
    final shown = watch('dune');
    await until(() => shown.length == 2);
    expect(shown.map((s) => '${titles(s)} ${s.sitesAwaited}'), ['Dune 2', 'Dune Dune 2 1']);
    slow.complete();
    await until(() => shown.length == 3);
    expect(addSearchProgressOf(shown.last), AddSearchProgress.complete);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(asked, ['search dune', 'abc 1', 'abc 1', 'abc 2']);
  });

  test('a new search, or leaving, drops the old one: no late answer, no more requests', () async {
    final late = Completer<void>();
    reply = (request, _) async {
      if (request.startsWith('search')) {
        return (200, _answer([request], complete: false, id: request.split(' ').last, revision: 1));
      }
      await late.future;
      return (200, _answer(['late $request'], complete: false, id: request.split(' ').first, revision: 2));
    };
    final shown = <String>[];
    final old = container.listen(
      jellybotAddSearchProvider('old', AddSearchTab.movies),
      (_, next) => next.value == null ? null : shown.add(titles(next.value!)),
    );
    await until(() => asked.contains('old 1'));
    old.close();
    await container.pump();
    late.complete();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(shown, ['search old']);
    expect(asked, ['search old', 'old 1']);
  });

  test('another user: their own search, and nothing of the one before', () async {
    final late = Completer<void>();
    reply = (request, token) async {
      if (request.startsWith('search')) {
        return (
          200,
          _answer(
            ['of $token'],
            complete: token == 'nina-token',
            id: token == 'nina-token' ? null : 'bobs',
            revision: 1,
          ),
        );
      }
      await late.future;
      return (200, _answer(['late, of $token'], complete: true, revision: 2));
    };
    final shown = watch('dune');
    await until(() => asked.contains('bobs 1'));
    (container.read(userProvider.notifier) as _SignedIn).become('nina');
    await until(() => shown.length == 2);
    late.complete();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(shown.map(titles), ['of bob-token', 'of nina-token']);
  });

  test('a search JellyBot forgot, and one it no longer answers: what was found stays, and it says so', () async {
    reply = (request, _) => request.startsWith('search')
        ? (200, _answer(['Dune'], complete: false, id: 'abc', revision: 1))
        : (404, {'status': 404});
    final shown = watch('dune');
    await until(() => shown.length == 2);
    expect((titles(shown.last), addSearchProgressOf(shown.last)), ('Dune', AddSearchProgress.interrupted));
    expect(asked, ['search dune', 'abc 1']);
  });

  test('a JellyBot that is gone, or says nothing any more: a few tries, then what was found stays', () async {
    final never = Completer<(int, Object?)>();
    for (final Future<(int, Object?)> Function() gone in [() async => (502, null), () => never.future]) {
      FladderConfig.fromJson(const {
        'addSearchPatienceSeconds': 1,
        'addSearchFailuresAllowed': 2,
        'addSearchPauseMilliseconds': 1,
      });
      asked.clear();
      reply = (request, _) =>
          request.startsWith('search') ? (200, _answer(['Dune'], complete: false, id: 'abc', revision: 1)) : gone();
      container.invalidate(jellybotAddSearchProvider);
      final shown = watch('dune');
      await until(() => shown.isNotEmpty && addSearchProgressOf(shown.last) == AddSearchProgress.interrupted);
      expect(titles(shown.last), 'Dune');
      expect(asked, ['search dune', 'abc 1', 'abc 1']);
    }
    never.complete((502, null));
  });

  /// What the system tells an app that leaves the screen, and comes back.
  void sleep(bool asleep) {
    final states = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
    for (final state in asleep ? states : [...states.reversed.skip(1), AppLifecycleState.resumed]) {
      TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(state);
    }
  }

  test('a phone that slept asks at once on its return, and no site is asked again', () async {
    FladderConfig.fromJson(const {'addSearchPauseMilliseconds': 60000});
    final never = Completer<(int, Object?)>();
    var there = false;
    reply = (request, _) => request.startsWith('search')
        ? (200, _answer(['Dune'], complete: false, id: 'abc', revision: 1))
        : there
        ? (200, _answer(['Dune', 'Dune 2'], complete: true, revision: 2))
        : asked.length == 2
        ? never.future
        : (502, null);
    final shown = watch('dune');
    // Held when it falls asleep, then in the pause after a failure.
    await until(() => asked.length == 2);
    sleep(true);
    sleep(false);
    await until(() => asked.length == 3);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    there = true;
    sleep(true);
    sleep(false);
    await until(() => shown.length == 2);
    expect(titles(shown.last), 'Dune Dune 2');
    expect(asked, ['search dune', 'abc 1', 'abc 1', 'abc 1']);
    never.complete((502, null));
  });

  test('a search given up while the network was gone goes on when the app comes back', () async {
    FladderConfig.fromJson(const {'addSearchFailuresAllowed': 2, 'addSearchPauseMilliseconds': 1});
    var there = false;
    reply = (request, _) => request.startsWith('search')
        ? (200, _answer(['Dune'], complete: false, id: 'abc', revision: 1))
        : there
        ? (200, _answer(['Dune', 'Dune 2'], complete: true, revision: 2))
        : (502, null);
    final shown = watch('dune');
    await until(() => shown.isNotEmpty && addSearchProgressOf(shown.last) == AddSearchProgress.interrupted);
    there = true;
    sleep(true);
    sleep(false);
    await until(() => addSearchProgressOf(shown.last) == AddSearchProgress.complete);
    expect(titles(shown.last), 'Dune Dune 2');
    expect(asked.where((a) => a.startsWith('search')), hasLength(1));
  });

  test('the pauses between failures grow, for about a minute by default', () async {
    FladderConfig.fromJson(const {'addSearchFailuresAllowed': 4, 'addSearchPauseMilliseconds': 40});
    final at = <Duration>[];
    final watch_ = Stopwatch()..start();
    reply = (request, _) {
      at.add(watch_.elapsed);
      return request.startsWith('search')
          ? (200, _answer(['Dune'], complete: false, id: 'abc', revision: 1))
          : (502, null);
    };
    final shown = watch('dune');
    await until(() => shown.isNotEmpty && addSearchProgressOf(shown.last) == AddSearchProgress.interrupted);
    expect(at, hasLength(5));
    expect(at[3] - at[2], greaterThanOrEqualTo(const Duration(milliseconds: 78)));
    expect(at[4] - at[3], greaterThanOrEqualTo(const Duration(milliseconds: 158)));
    FladderConfig.fromJson(const {});
    final total = FladderConfig.addSearchPause * ((1 << (FladderConfig.addSearchFailuresAllowed - 1)) - 1);
    expect(total.inSeconds, inInclusiveRange(60, 110));
  });

  test('one failure on the way does not end it', () async {
    reply = (request, _) => request.startsWith('search')
        ? (200, _answer(['Dune'], complete: false, id: 'abc', revision: 1))
        : asked.length == 2
        ? (502, null)
        : (200, _answer(['Dune', 'Dune 2'], complete: true, revision: 2));
    final shown = watch('dune');
    await until(() => shown.length == 2);
    expect(titles(shown.last), 'Dune Dune 2');
  });

  group('the summary open while sites answer', () {
    AddTitleDto serie(List<int> seasons, {String title = 'Dune', String ref = 'a'}) => AddTitleDto(
      key: 'series:dune',
      title: title,
      type: AddTitleType.series,
      posterUrl: '$ref.jpg',
      best: AddReleaseDto(releaseRef: ref),
      seasons: [
        for (final s in seasons)
          AddSeasonDto(
            season: s,
            best: AddReleaseDto(releaseRef: '$ref$s'),
          ),
      ],
    );

    test('gets the new seasons and the best release; its title, poster and pick stay', () {
      final flow = container.read(jellybotAddFlowProvider.notifier)
        ..startGroup(serie([1, 2]))
        ..pickSeason(2);
      flow.completeGroup(serie([1, 2, 3], title: 'DUNE', ref: 'b'));
      final state = container.read(jellybotAddFlowProvider)!;
      expect((state.step, state.selectedSeason), (AddFlowStep.confirming, 2));
      expect((state.mediaTitle, state.posterUrl), ('DUNE', 'a.jpg'));
      expect(addSeasonsOf(state.group!), [1, 2, 3]);
      expect(releaseRefFor(state.group!, season: 2), 'b2');
    });

    test('never becomes another title: another year, another name, another identity', () {
      AddTitleDto film(String key, String name, int? year, String ref) => AddTitleDto(
        key: key,
        title: name,
        year: year,
        type: AddTitleType.movie,
        best: AddReleaseDto(releaseRef: ref),
      );
      final flow = container.read(jellybotAddFlowProvider.notifier);
      void check(AddTitleDto shown, AddTitleDto fresh, String ref) {
        flow
          ..startGroup(shown)
          ..completeGroup(fresh);
        final state = container.read(jellybotAddFlowProvider)!;
        expect(releaseRefFor(state.group!), ref);
        // What is written is what is added.
        expect(state.mediaTitle, state.group!.title);
      }

      final lion = film('movie:roi lion:2019', 'Le Roi Lion', 2019, 'old');
      check(lion, film('movie:tmdb-movie:1', 'Le Roi Lion', 1994, 'new'), 'old');
      check(lion, film('movie:tmdb-movie:2', 'Le Roi Lion', 2019, 'new'), 'new');
      check(
        film('movie:dune:-', 'Dune', null, 'old'),
        film('movie:tmdb-movie:3', 'Dune : Deuxième partie', 2024, 'new'),
        'old',
      );
      check(film('movie:tmdb-movie:1', 'Dune', null, 'old'), film('movie:tmdb-movie:2', 'Dune', null, 'new'), 'old');
      // The same book under its better name, which is then the one written.
      const book = AddTitleDto(key: 'book:kyojin:-', title: 'Shingeki no Kyojin', type: AddTitleType.book);
      flow
        ..startGroup(book)
        ..completeGroup(book.copyWith(key: 'book:anilist:1', title: "L'Attaque des Titans"));
      expect(container.read(jellybotAddFlowProvider)!.mediaTitle, "L'Attaque des Titans");
    });

    test('adds what was on screen when the user pressed Ajouter', () async {
      final bodies = <String>[];
      reply = (request, _) => (400, null);
      final flow = container.read(jellybotAddFlowProvider.notifier)..startGroup(serie([1], ref: 'seen'));
      final seen = container.read(jellybotAddFlowProvider)!;
      flow.completeGroup(serie([1], ref: 'late'));
      container.listen(jellybotAddFlowProvider, (_, next) => bodies.add(releaseRefFor(next!.group!, season: 1)!));
      await flow.confirmGroup(seen);
      expect(bodies.toSet(), {'seen1'});
    });

    test('is left alone once the user has said Ajouter, and when it is closed', () {
      final flow = container.read(jellybotAddFlowProvider.notifier)..startGroup(serie([1]));
      final adding = container.read(jellybotAddFlowProvider)!.copyWith(step: AddFlowStep.committing);
      flow
        ..debugSetState(adding)
        ..completeGroup(serie([1, 2]));
      expect(container.read(jellybotAddFlowProvider), same(adding));
      flow
        ..cancel()
        ..completeGroup(serie([1, 2]));
      expect(container.read(jellybotAddFlowProvider), isNull);
    });
  });
}
