import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/library_filter_model.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/library_search/library_search_status.dart';
import 'package:fladder/util/map_bool_helper.dart';

LibrarySearchStatus status({
  bool loading = false,
  bool hasLoaded = true,
  Object? error,
  String query = '',
  bool hasActiveFilters = false,
  int resultCount = 0,
  bool isGlobal = false,
}) => libraryStatus(
  loading: loading,
  hasLoaded: hasLoaded,
  error: error,
  query: query,
  hasActiveFilters: hasActiveFilters,
  resultCount: resultCount,
  isGlobal: isGlobal,
);

void main() {
  group('libraryStatus', () {
    test('error wins over results', () {
      expect(status(error: StateError('x'), resultCount: 3), LibrarySearchStatus.error);
    });

    test('loading with no results', () {
      expect(status(loading: true), LibrarySearchStatus.loading);
    });

    test('loading with results keeps showing results', () {
      expect(status(loading: true, resultCount: 2), LibrarySearchStatus.results);
    });

    test('filters on + query -> noMatchFilters', () {
      expect(status(hasActiveFilters: true, query: 'dune', isGlobal: true), LibrarySearchStatus.noMatchFilters);
    });

    test('global + query + no filters -> notOnServer', () {
      expect(status(query: 'dune', isGlobal: true), LibrarySearchStatus.notOnServer);
    });

    test('global + nothing typed -> idle', () {
      expect(status(isGlobal: true), LibrarySearchStatus.idle);
    });

    test('global + nothing typed + catalogue loaded -> results', () {
      expect(status(isGlobal: true, resultCount: 40), LibrarySearchStatus.results);
    });

    test('global + nothing typed + catalogue still loading -> loading skeleton', () {
      expect(status(isGlobal: true, hasLoaded: false), LibrarySearchStatus.loading);
      expect(status(isGlobal: true, loading: true), LibrarySearchStatus.loading);
    });

    test('global + nothing typed + no movie or series library -> idle', () {
      expect(status(isGlobal: true, resultCount: 0), LibrarySearchStatus.idle);
    });

    test('library with nothing -> emptyLibrary', () {
      expect(status(), LibrarySearchStatus.emptyLibrary);
    });

    test('library + query + no filters + no hits -> noMatchInLibrary', () {
      expect(status(query: 'dune'), LibrarySearchStatus.noMatchInLibrary);
    });

    test('library + query + filters on -> noMatchFilters', () {
      expect(status(query: 'dune', hasActiveFilters: true), LibrarySearchStatus.noMatchFilters);
    });

    test('not loaded yet -> loading, never an empty state', () {
      expect(status(hasLoaded: false), LibrarySearchStatus.loading);
      expect(status(hasLoaded: false, query: 'dune', isGlobal: true), LibrarySearchStatus.loading);
    });

    test('not loaded yet but results already shown -> results', () {
      expect(status(hasLoaded: false, resultCount: 4), LibrarySearchStatus.results);
    });

    test('an error before the first load still shows the error', () {
      expect(status(hasLoaded: false, error: StateError('x')), LibrarySearchStatus.error);
    });
  });

  group('SearchTypeTab', () {
    test('only episodes and people restrict the types', () {
      expect(SearchTypeTab.all.itemTypes, isEmpty);
      expect(const SearchTypeTab.library('films').itemTypes, isEmpty);
      expect(SearchTypeTab.episodes.itemTypes, {FladderItemType.episode});
      expect(SearchTypeTab.people.itemTypes, {FladderItemType.person});
    });

    test('library tabs compare by library id', () {
      expect(const SearchTypeTab.library('a'), const SearchTypeTab.library('a'));
      expect(const SearchTypeTab.library('a'), isNot(const SearchTypeTab.library('b')));
      expect(const SearchTypeTab.library('a'), isNot(SearchTypeTab.all));
    });
  });

  group('groupSearchResults', () {
    const types = {
      'anime-film': FladderItemType.movie,
      'p1': FladderItemType.person,
      'film': FladderItemType.movie,
      'e1': FladderItemType.episode,
      'serie': FladderItemType.series,
      'anime-serie': FladderItemType.series,
    };
    const libraries = {'anime-film': 'animes', 'film': 'films', 'serie': 'series', 'anime-serie': 'animes'};

    Map<SearchTypeTab?, List<String>> group(List<String> ids, List<String> libraryIds) =>
        groupSearchResults(ids, libraryIds: libraryIds, typeOf: (id) => types[id]!, libraryOf: (id) => libraries[id]);

    test('one row per library in library order, then episodes, people last; item order kept', () {
      final groups = group(types.keys.toList(), ['films', 'series', 'animes']);

      expect(groups, {
        const SearchTypeTab.library('films'): ['film'],
        const SearchTypeTab.library('series'): ['serie'],
        const SearchTypeTab.library('animes'): ['anime-film', 'anime-serie'],
        SearchTypeTab.episodes: ['e1'],
        SearchTypeTab.people: ['p1'],
      });
      expect(groups.keys.toList(), [
        const SearchTypeTab.library('films'),
        const SearchTypeTab.library('series'),
        const SearchTypeTab.library('animes'),
        SearchTypeTab.episodes,
        SearchTypeTab.people,
      ]);
    });

    test('items from two libraries land in two rows; empty libraries are omitted', () {
      expect(group(['film', 'anime-film'], ['films', 'series', 'animes']).keys.toList(), [
        const SearchTypeTab.library('films'),
        const SearchTypeTab.library('animes'),
      ]);
    });

    test('an item in no known library goes to the null (other) group, before episodes', () {
      final groups = group(['e1', 'film'], ['series']);
      expect(groups.keys.toList(), [null, SearchTypeTab.episodes]);
      expect(groups[null], ['film']);
    });

    test('a person from the server lands in people', () {
      final person = ItemBaseModel.fromBaseDto(
        const BaseItemDto(id: 'p1', name: 'Ben Whishaw', type: BaseItemKind.person),
        null,
      );

      expect(groupSearchResults([person], libraryIds: const [], typeOf: (item) => item.type, libraryOf: (_) => null), {
        SearchTypeTab.people: [person],
      });
    });
  });

  group('type tab is not a filter', () {
    const base = LibrarySearchModel(
      filters: LibraryFilterModel(
        types: {FladderItemType.movie: false, FladderItemType.series: false},
        genres: {'Drama': false},
      ),
    );

    test('library tab + query + no other filters -> notOnServer', () {
      final tabbed = base.withTypeTab(const SearchTypeTab.library('films'));
      final model = tabbed.copyWith(filters: tabbed.filters.copyWith(searchQuery: 'dune'));

      expect(model.filters.types.included, isEmpty);
      expect(model.hasActiveFilters, isFalse);
      expect(
        status(query: 'dune', isGlobal: true, hasActiveFilters: model.hasActiveFilters),
        LibrarySearchStatus.notOnServer,
      );
    });

    test('a real filter on top of the tab is still active', () {
      final model = base.withTypeTab(SearchTypeTab.episodes);
      final filtered = model.copyWith(filters: model.filters.copyWith(genres: {'Drama': true}));

      expect(filtered.hasActiveFilters, isTrue);
    });

    test('clearing filters keeps the current tab and the query', () {
      final model = base.withTypeTab(SearchTypeTab.episodes);
      final filtered = model.copyWith(
        filters: model.filters.copyWith(genres: {'Drama': true}, searchQuery: 'dune'),
      );

      final cleared = filtered.clearFiltersKeepTab();

      expect(cleared.typeTab, SearchTypeTab.episodes);
      expect(cleared.filters.searchQuery, 'dune');
      expect(cleared.filters.types.included, [FladderItemType.episode]);
      expect(cleared.filters.genres.included, isEmpty);
      expect(cleared.hasActiveFilters, isFalse);
    });
  });

  group('library mode compares against the library\'s own default filters', () {
    const libraryDefaults = LibraryFilterModel(
      types: {FladderItemType.movie: true, FladderItemType.series: false},
      genres: {'Drama': false},
      recursive: true,
      isDefault: true,
    );
    const opened = LibrarySearchModel(filters: libraryDefaults, baseFilters: libraryDefaults);

    test('a freshly opened, unfiltered library has no active filters -> emptyLibrary', () {
      expect(opened.hasActiveFilters, isFalse);
      expect(status(hasActiveFilters: opened.hasActiveFilters), LibrarySearchStatus.emptyLibrary);
    });

    test('a filter on top of the library defaults is active', () {
      final filtered = opened.copyWith(filters: opened.filters.copyWith(genres: {'Drama': true}));

      expect(filtered.hasActiveFilters, isTrue);
      expect(status(hasActiveFilters: filtered.hasActiveFilters), LibrarySearchStatus.noMatchFilters);
    });

    test('clearing filters goes back to the library defaults, not the global default', () {
      final filtered = opened.copyWith(
        filters: opened.filters.copyWith(genres: {'Drama': true}, recursive: false, searchQuery: 'x'),
      );

      final cleared = filtered.clearFiltersKeepTab();

      expect(cleared.filters.types.included, [FladderItemType.movie]);
      expect(cleared.filters.recursive, isTrue);
      expect(cleared.filters.genres.included, isEmpty);
      expect(cleared.filters.searchQuery, 'x');
      expect(cleared.hasActiveFilters, isFalse);
    });
  });

  group('sort is not a filter; the count is one per filter kind', () {
    const defaults = LibraryFilterModel(
      genres: {'Drama': false, 'Comedy': false},
      studios: {},
      years: {1999: false, 2000: false},
      officialRatings: {'PG': false},
    );
    const opened = LibrarySearchModel(filters: defaults, baseFilters: defaults);

    test('a sort change alone is no active filter and keeps notOnServer', () {
      final sorted = opened.copyWith(
        filters: defaults.copyWith(
          sortingOption: SortingOptions.dateAdded,
          sortOrder: SortingOrder.descending,
          searchQuery: 'dune',
        ),
      );

      expect(sorted.hasActiveFilters, isFalse);
      expect(sorted.activeFilterCount, 0);
      expect(
        status(query: 'dune', isGlobal: true, hasActiveFilters: sorted.hasActiveFilters),
        LibrarySearchStatus.notOnServer,
      );
    });

    test('each filter kind counts once, however many values are set', () {
      final filtered = opened.copyWith(
        filters: defaults.copyWith(
          genres: {'Drama': true, 'Comedy': true},
          years: {1999: true, 2000: true},
          officialRatings: {'PG': true},
          favourites: true,
          groupBy: GroupBy.genres,
          sortingOption: SortingOptions.dateAdded,
        ),
      );

      // genres, years, classification, état (favourites), advanced (groupBy); sort ignored.
      expect(filtered.activeFilterCount, 5);
      expect(filtered.hasActiveFilters, isTrue);
    });
  });

  group('needsReload', () {
    const model = LibrarySearchModel(filters: LibraryFilterModel(searchQuery: 'dune'));

    test('no reload when nothing ran or the load used the current filters', () {
      expect(model.needsReload(null), isFalse);
      expect(model.needsReload(const LibraryFilterModel(searchQuery: 'dune')), isFalse);
    });

    test('reload when the query changed during the load', () {
      expect(model.needsReload(const LibraryFilterModel(searchQuery: 'dun')), isTrue);
    });
  });

  test('switching between two library tabs refreshes the results', () {
    const films = LibrarySearchModel();
    final onFilms = films.withTypeTab(const SearchTypeTab.library('films'));
    final onAnimes = onFilms.withTypeTab(const SearchTypeTab.library('animes'));
    expect(onFilms.filters, onAnimes.filters);
    expect(onFilms.shouldRefresh(onAnimes), isTrue);
    expect(onAnimes.shouldRefresh(onAnimes.copyWith()), isFalse);
  });
}
