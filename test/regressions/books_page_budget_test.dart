import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/books_home_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';

import 'support/fake_jellyfin_server.dart';
import 'support/harness.dart';

/// The page Livres, and what the Accueil saves when the books have left it.
void main() {
  setUpBench();

  const latency = Duration(milliseconds: 250);
  late FakeJellyfinServer server;
  late ProviderContainer container;

  Map<String, Object?> file(String series, int tome, {bool read = false}) => {
    'Id': '$series-$tome',
    'Name': '$series T$tome',
    'Type': 'Book',
    'ParentId': series,
    'DateCreated': '2026-12-20T10:00:00.000Z',
    'Path': '/books/$series/$series T$tome.cbz',
    'Tags': ['Manga'],
    'UserData': {
      'Played': read,
      'PlaybackPositionTicks': 0,
      if (read) 'LastPlayedDate': '2026-12-20T10:00:00.000Z',
      'Key': '$series-$tome',
      'ItemId': '$series-$tome',
    },
  };

  /// [series] series of 10 tomes, the first two read.
  Future<void> start({required bool booksPage, int series = 3}) async {
    server = await FakeJellyfinServer.start();
    addTearDown(server.stop);
    server
      ..setAnswer('/UserViews', {
        'Items': [
          for (final (id, type) in const [
            ('films', 'movies'),
            ('series', 'tvshows'),
            ('animes', 'tvshows'),
            ('musique', 'music'),
            ('livres', 'books'),
          ])
            {'Id': id, 'Name': id, 'Type': 'CollectionFolder', 'CollectionType': type, 'PlayAccess': 'Full'},
        ],
        'TotalRecordCount': 5,
      })
      ..setAnswer('/Items', {
        'Items': [
          for (var i = 0; i < series; i++) {'Id': 'Serie$i', 'Name': 'Serie$i', 'Type': 'Folder', 'ParentId': 'root'},
          for (var i = 0; i < series; i++)
            for (var tome = 1; tome <= 10; tome++) file('Serie$i', tome, read: tome <= 2),
        ],
        'TotalRecordCount': series * 11,
      })
      ..setAnswer('/Users/user/Items/Latest', fakeItems(16, prefix: 'latest'))
      ..setAnswer('/UserItems/Resume', {'Items': <Object>[], 'TotalRecordCount': 0});
    container = await benchContainer();
    addTearDown(container.dispose);
    container.read(homeSettingsProvider.notifier).update((value) => value.copyWith(booksPage: booksPage));
    container.read(userProvider.notifier).loginUser(benchAccount(server.url));
    await container.read(jellyApiProvider).systemInfoPublicGet();
    await server.takeRequests();
  }

  bool isAboutBooks(String request) =>
      request.contains('livres') || RegExp('=Book|%2CBook|,Book', caseSensitive: false).hasMatch(request);

  Future<List<String>> openHome() async {
    await container.read(userProvider.notifier).updateInformation();
    await container.read(dashboardProvider.notifier).refreshDashboard();
    await container.read(dashboardProvider.notifier).refreshLoadedSections();
    return server.takeRequests();
  }

  test('the Accueil asks nothing about books when they have their page, and as before when they do not', () async {
    await start(booksPage: false);
    final before = await openHome();
    await start(booksPage: true);
    final after = await openHome();
    debugPrint('BUDGET Accueil, opened then refreshed: ${before.length} requests, ${after.length} with Livres apart');
    expect(before.where(isAboutBooks), hasLength(greaterThanOrEqualTo(6)));
    expect(after.where(isAboutBooks), isEmpty);
    expect(before.length - after.length, before.where(isAboutBooks).length);
    expect(container.read(viewsProvider).views.any((view) => view.recentlyAdded.isNotEmpty), isTrue);
  });

  test('the option turned off while the Accueil loads: its books are there at the end', () async {
    await start(booksPage: true);
    server.setLatency(const Duration(milliseconds: 60));
    final loading = container.read(dashboardProvider.notifier).refreshDashboard();
    await Future<void>.delayed(const Duration(milliseconds: 90));
    expect(container.read(dashboardProvider).loading, isTrue);
    container.read(homeSettingsProvider.notifier).update((value) => value.copyWith(booksPage: false));
    await loading;
    final books = container.read(viewsProvider).dashboardViews.firstWhere((view) => view.id == 'livres');
    expect(books.recentlyAdded, isNotEmpty);
    expect((await server.takeRequests()).where((e) => e.contains('/Resume') && isAboutBooks(e)), isNotEmpty);
  });

  test('the page Livres', () async {
    for (final (series, isWarm) in const [(3, false), (3, true), (60, true)]) {
      await start(booksPage: true, series: series);
      final watch = Stopwatch();
      double elapsed() => watch.elapsedMicroseconds / latency.inMicroseconds;
      double? first;
      container.listen(booksHomeProvider, (_, next) {
        if (next.resume != null) first ??= elapsed();
      });
      server.setLatency(latency);
      watch.start();
      await container.read(booksHomeProvider.notifier).refresh();
      final all = elapsed();
      final requests = (await server.takeRequests()).where((e) => !e.startsWith('/socket')).toList();
      final page = container.read(booksHomeProvider);
      expect(page.next, hasLength(series.clamp(0, 16)));
      expect(page.next!.first.id, endsWith('-3'));
      expect(page.recent, isNotEmpty);
      expect(page.tags, {'Manga': false});
      if (isWarm) {
        debugPrint(
          'BUDGET Livres, $series series: first ${first?.toStringAsFixed(2)}, all ${all.toStringAsFixed(2)} round '
          'trips, ${requests.length} requests',
        );
        printOnFailure(requests.join('\n'));
        expect(first, lessThan(1.6));
        // The libraries, the files, the covers of what comes next.
        expect(all, lessThan(3.6));
        // Those three, what is in progress, and two for what was added lately: the same for 3 series and for 60.
        expect(requests.length, lessThanOrEqualTo(6));
      }
    }
  });

  test('a row that does not come leaves the others; nothing at all is an error, and what was shown stays', () async {
    await start(booksPage: true);
    server.setFailing(['/UserItems/Resume']);
    await container.read(booksHomeProvider.notifier).refresh();
    var page = container.read(booksHomeProvider);
    expect((page.resume, page.next?.length, page.error), (null, 3, null));

    server.setFailing(['/']);
    await container.read(booksHomeProvider.notifier).refresh();
    page = container.read(booksHomeProvider);
    expect(page.error, isNotNull);
    expect((page.next?.length, page.loading), (3, false));
  });

  test('another account starts from nothing', () async {
    await start(booksPage: true);
    container.listen(booksHomeProvider, (_, _) {});
    await container.read(booksHomeProvider.notifier).refresh();
    expect(container.read(booksHomeProvider).next, isNotEmpty);
    server.setLatency(latency);
    final late = container.read(booksHomeProvider.notifier).refresh();
    container.read(userProvider.notifier).loginUser(benchAccount(server.url).copyWith(id: 'nina'));
    expect(container.read(booksHomeProvider).next, isNull);
    await late;
    expect(container.read(booksHomeProvider).next, isNull);
  });
}
