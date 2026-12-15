import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/library_search/library_search_options.dart';

/// The order a sort starts in when it is picked (spec §6): dates newest first, Nom A → Z, note best first.
SortingOrder naturalOrder(SortingOptions option) => switch (option) {
  SortingOptions.sortName ||
  SortingOptions.runTime ||
  SortingOptions.parentalRating ||
  SortingOptions.random => SortingOrder.ascending,
  SortingOptions.dateAdded ||
  SortingOptions.releaseDate ||
  SortingOptions.datePlayed ||
  SortingOptions.dateLastContentAdded ||
  SortingOptions.communityRating ||
  SortingOptions.criticRating ||
  SortingOptions.myScore ||
  SortingOptions.playCount ||
  SortingOptions.favorite ||
  SortingOptions.folders => SortingOrder.descending,
};

/// The direction button's label: names the current direction in words for [option] (spec §6, Sort control).
String sortDirectionLabel(SortingOptions option, SortingOrder order, AppLocalizations l10n) {
  final ascending = order == SortingOrder.ascending;
  return switch (option) {
    SortingOptions.sortName => ascending ? l10n.sortAtoZ : l10n.sortZtoA,
    SortingOptions.dateAdded ||
    SortingOptions.releaseDate ||
    SortingOptions.datePlayed ||
    SortingOptions.dateLastContentAdded => ascending ? l10n.sortOldest : l10n.sortNewest,
    SortingOptions.communityRating ||
    SortingOptions.criticRating ||
    SortingOptions.myScore => ascending ? l10n.sortWorstRated : l10n.sortBestRated,
    SortingOptions.playCount => ascending ? l10n.sortLeastWatched : l10n.sortMostWatched,
    SortingOptions.runTime => ascending ? l10n.sortShortest : l10n.sortLongest,
    SortingOptions.favorite => ascending ? l10n.sortFavouritesLast : l10n.sortFavouritesFirst,
    SortingOptions.parentalRating => ascending ? l10n.sortAllAgesFirst : l10n.sortAdultsFirst,
    SortingOptions.folders => ascending ? l10n.sortFoldersLast : l10n.sortFoldersFirst,
    SortingOptions.random => l10n.sortShuffle,
  };
}
