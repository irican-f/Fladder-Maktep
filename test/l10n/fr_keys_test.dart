import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keys that must exist in app_fr.arb. Later UX-round tasks append to this list.
const requiredFrenchKeys = [
  'liveTv',
  'stopSelection',
  'watchTogether',
  'searchFavourites',
  'pressBackAgainToExit',
  'sortByValue',
  'filtersCount',
  'clearFilters',
  'selectedCount',
  'filterGroupState',
  'filterGroupAdvanced',
  'includeSubfolders',
  'groupByLabel',
  'showEmptyItems',
  'searchTabAll',
  'searchTabMovies',
  'searchTabSeries',
  'searchTabEpisodes',
  'searchTabPeople',
  'searchEverythingHint',
  'searchInLibraryHint',
  'sortAtoZ',
  'sortZtoA',
  'sortNewest',
  'sortOldest',
  'sortBestRated',
  'sortWorstRated',
  'sortMostWatched',
  'sortLeastWatched',
  'sortShortest',
  'sortLongest',
  'sortFavouritesFirst',
  'sortFavouritesLast',
  'sortAllAgesFirst',
  'sortAdultsFirst',
  'sortFoldersFirst',
  'sortFoldersLast',
  'sortShuffle',
  'sortGroupUseful',
  'sortGroupForMe',
  'sortGroupOther',
  'flipSortDirection',
  'filterWatched',
  'filterUnwatched',
  'filterInProgress',
  'savedFilters',
  'displayType',
  'titlesCount',
  'showResultsCount',
  'noTitlesForFilters',
  'notOnServer',
  'requestTitle',
  'libraryLoadError',
  'emptyLibrary',
  'recentSearches',
  'noTitleInLibrary',
  'searchEverywhere',
  'allProviders',
  'providersFailed',
  'dashboardRecommendations',
  'dashboardPopular',
  'dashboardGenres',
  'dashboardTopRated',
  'upNext',
  'resumeSection',
  'becauseYouWatched',
  'viewersCount',
  'recentlyAddedIn',
  'serverUnreachable',
  'nothingInProgress',
  'itemLoadError',
  'notFoundPrompt',
];

Map<String, dynamic> _loadArb(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final en = _loadArb('lib/l10n/app_en.arb');
  final fr = _loadArb('lib/l10n/app_fr.arb');

  for (final key in requiredFrenchKeys) {
    test('$key exists in app_en.arb and app_fr.arb', () {
      expect(en.containsKey(key), isTrue, reason: '$key missing from app_en.arb');
      expect(fr.containsKey(key), isTrue, reason: '$key missing from app_fr.arb');
    });
  }
}
