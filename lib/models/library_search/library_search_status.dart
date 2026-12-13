import 'package:fladder/models/item_base_model.dart';

enum LibrarySearchStatus { idle, loading, results, noMatchFilters, notOnServer, noMatchInLibrary, emptyLibrary, error }

/// What the library/search screen should show (spec §6, States).
LibrarySearchStatus libraryStatus({
  required bool loading,

  /// The current query, tab and filters have finished loading once; until then zero results means "not loaded yet".
  required bool hasLoaded,
  required Object? error,
  required String query,
  required bool hasActiveFilters,
  required int resultCount,
  required bool isGlobal,
}) {
  if (error != null) {
    return LibrarySearchStatus.error;
  }
  if ((loading || !hasLoaded) && resultCount == 0) {
    return LibrarySearchStatus.loading;
  }
  if (resultCount > 0) {
    return LibrarySearchStatus.results;
  }
  if (hasActiveFilters) {
    return LibrarySearchStatus.noMatchFilters;
  }
  if (isGlobal) {
    return query.isEmpty ? LibrarySearchStatus.idle : LibrarySearchStatus.notOnServer;
  }
  return query.isEmpty ? LibrarySearchStatus.emptyLibrary : LibrarySearchStatus.noMatchInLibrary;
}

/// A global search tab: Tout, one per video library, Épisodes, Personnes (spec §6).
class SearchTypeTab {
  final SearchTabKind kind;

  /// The library (view) id of a [SearchTabKind.library] tab.
  final String? libraryId;

  const SearchTypeTab._(this.kind, [this.libraryId]);
  const SearchTypeTab.library(String id) : this._(SearchTabKind.library, id);

  static const all = SearchTypeTab._(SearchTabKind.all);
  static const episodes = SearchTypeTab._(SearchTabKind.episodes);
  static const people = SearchTypeTab._(SearchTabKind.people);

  /// The item types this tab restricts `filters.types` to; empty keeps the base types.
  Set<FladderItemType> get itemTypes => switch (kind) {
    SearchTabKind.episodes => const {FladderItemType.episode},
    SearchTabKind.people => const {FladderItemType.person},
    _ => const {},
  };

  @override
  bool operator ==(Object other) => other is SearchTypeTab && other.kind == kind && other.libraryId == libraryId;

  @override
  int get hashCode => Object.hash(kind, libraryId);

  @override
  String toString() => 'SearchTypeTab(${kind.name}${libraryId == null ? '' : ', $libraryId'})';
}

enum SearchTabKind { all, library, episodes, people }

/// Groups [items] into the "Tout" rows: one per library of [libraryIds] (in that order), then a null key for items
/// in no known library, then episodes, then people. Empty groups are omitted and item order is kept.
Map<SearchTypeTab?, List<T>> groupSearchResults<T>(
  List<T> items, {
  required List<String> libraryIds,
  required FladderItemType Function(T) typeOf,
  required String? Function(T) libraryOf,
}) {
  final byGroup = <SearchTypeTab?, List<T>>{};
  for (final item in items) {
    final library = libraryOf(item);
    final SearchTypeTab? group = switch (typeOf(item)) {
      FladderItemType.episode => SearchTypeTab.episodes,
      FladderItemType.person => SearchTypeTab.people,
      _ => libraryIds.contains(library) ? SearchTypeTab.library(library!) : null,
    };
    byGroup.putIfAbsent(group, () => []).add(item);
  }
  final order = [...libraryIds.map(SearchTypeTab.library), null, SearchTypeTab.episodes, SearchTypeTab.people];
  return {for (final group in order) group: ?byGroup[group]};
}
