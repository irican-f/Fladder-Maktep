import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/library_filter_model.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';

import 'support/fake_jellyfin_server.dart';
import 'support/harness.dart';

/// The limits of performance_budget_test.dart, with a books library on the server.
void main() {
  setUpBench();

  const latency = Duration(milliseconds: 250);
  late FakeJellyfinServer server;
  late ProviderContainer container;
  late Stopwatch watch;
  double elapsed() => watch.elapsedMicroseconds / latency.inMicroseconds;

  Future<void> start() async {
    server = await FakeJellyfinServer.start();
    addTearDown(server.stop);
    server.setAnswer('/UserViews', {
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
    });
    container = await benchContainer();
    addTearDown(container.dispose);
    container.read(userProvider.notifier).loginUser(benchAccount(server.url));
    await container.read(jellyApiProvider).systemInfoPublicGet();
  }

  Future<void> measure() async {
    await server.takeRequestCount();
    server.setLatency(latency);
    watch = Stopwatch()..start();
  }

  test('dashboard with books: the films do not pay for them', () async {
    // The first run warms up.
    for (final isWarm in [false, true]) {
      await start();
      server
        ..setAnswer('/Users/user/Items/Latest', fakeItems(16, prefix: 'latest'))
        ..setAnswer('/Items', {
          'Items': [
            {'Id': 'serie', 'Name': 'One Piece', 'Type': 'Folder', 'ParentId': 'root'},
            for (var i = 1; i <= 15; i++)
              {
                'Id': 'Book$i',
                'Name': 'One Piece T$i',
                'Type': 'Book',
                'ParentId': 'serie',
                'DateCreated': '2026-12-20T10:00:00.000Z',
                'Path': '/books/One Piece/One Piece T$i.cbz',
              },
          ],
          'TotalRecordCount': 16,
        });
      double? first, films, sections, books;
      container.listen(dashboardProvider, (_, next) {
        if (next.loadedSections.contains(DashboardSorting.nextUp)) {
          first ??= elapsed();
        }
        if (next.loadedSections.contains(DashboardSorting.recentlyAdded)) {
          sections ??= elapsed();
        }
      });
      container.listen(viewsProvider, (_, next) {
        for (final view in next.views.where((view) => view.recentlyAdded.isNotEmpty)) {
          if (view.id == 'films') {
            films ??= elapsed();
          } else if (view.id == 'livres') {
            books ??= elapsed();
          }
        }
      });
      await measure();
      await container.read(userProvider.notifier).updateInformation();
      await container.read(dashboardProvider.notifier).refreshDashboard();
      final all = elapsed();
      final requests = await server.takeRequestCount();
      if (!isWarm) {
        continue;
      }
      print(
        'BUDGET books dashboard: first ${first?.toStringAsFixed(2)}, films ${films?.toStringAsFixed(2)}, '
        'section ${sections?.toStringAsFixed(2)}, books ${books?.toStringAsFixed(2)}, all ${all.toStringAsFixed(2)}, '
        '$requests requests',
      );
      expect(first, lessThan(5.6));
      expect(all, lessThan(6.6));
      expect(films, isNotNull);
      expect(books, isNotNull);
      // 26 without books. Theirs: what is in progress, the files, the series; the films' row is asked for anyway.
      expect(requests, lessThanOrEqualTo(29));
    }
  });

  test('a books row that never comes holds nothing', () async {
    await start();
    server.setFailing(['/Items']);
    await container.read(viewsProvider.notifier).fetchViews();
    await container.read(viewsProvider.notifier).fetchRecentlyAdded();
    await container.read(connectivityStatusProvider.notifier).waitForProbe();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final views = container.read(viewsProvider).views;
    expect(views.firstWhere((view) => view.id == 'livres').recentlyAdded, isEmpty);
  });

  test('a type link asks the library once, already filtered', () async {
    for (final isWarm in [false, true]) {
      await start();
      server.setAnswer('/Items/Filters2', {
        'Genres': [],
        'Tags': ['Manga', 'BD'],
      });
      final provider = librarySearchProvider(const Key('books'));
      container.listen(provider, (_, _) {});
      await measure();
      await container
          .read(provider.notifier)
          .initRefresh(
            parentIds: ['livres'],
            filters: const LibraryFilterModel(tags: {'Manga': true}),
          );
      final shown = elapsed();
      await Future<void>.delayed(latency * 2);
      final state = container.read(provider);
      final requests = await server.takeRequestCount();
      expect(state.filters.tags, {'Manga': true, 'BD': false});
      expect(state.needsReload(state.loadedFilters), isFalse);
      expect(state.hasActiveFilters, isTrue);
      expect(state.clearFiltersKeepTab().hasActiveFilters, isFalse);
      // The views, the books, and four lists for the panel.
      expect(requests, lessThanOrEqualTo(6));
      if (isWarm) {
        print('BUDGET books link: ${shown.toStringAsFixed(2)} round trips, $requests requests');
        expect(shown, lessThan(2.6));
      }
    }
  });

  test('a genre link asks a film library once, already filtered', () async {
    await start();
    server.setAnswer('/Genres', {
      'Items': [
        {'Id': 'g', 'Name': 'Action', 'Type': 'Genre'},
      ],
    });
    final provider = librarySearchProvider(const Key('films'));
    await measure();
    await container
        .read(provider.notifier)
        .initRefresh(
          parentIds: ['films'],
          filters: const LibraryFilterModel(genres: {'Action': true}),
        );
    await Future<void>.delayed(latency * 2);
    expect(container.read(provider).needsReload(container.read(provider).loadedFilters), isFalse);
    expect(await server.takeRequestCount(), lessThanOrEqualTo(6));
  });

  test('the page of a book series', () async {
    for (final isWarm in [false, true]) {
      await start();
      server
        ..setAnswer('/Items/Book1/Ancestors', [
          {'Id': 'serie', 'Name': 'One Piece', 'Type': 'Folder'},
          {'Id': 'livres', 'Name': 'Livres', 'Type': 'CollectionFolder'},
        ])
        ..setAnswer('/Items', {
          'Items': [
            for (var i = 1; i <= 100; i++)
              {
                'Id': 'Book$i',
                'Name': 'One Piece T$i',
                'Type': 'Book',
                'ParentId': 'serie',
                'Path': '/books/One Piece/One Piece T$i.cbz',
              },
          ],
          'TotalRecordCount': 100,
        });
      final book = (await container.read(jellyApiProvider).itemsGet(parentId: 'serie')).body!.items.first as BookModel;
      final provider = bookDetailsProvider(book.id);
      container.listen(provider, (_, _) {});
      await measure();
      await container.read(provider.notifier).fetchDetails(book);
      final all = elapsed();
      expect(container.read(provider).chapters, hasLength(100));
      if (isWarm) {
        print('BUDGET book series: ${all.toStringAsFixed(2)} round trips');
        expect(all, lessThan(2.6));
      }
    }
  });
}
