import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:collection/collection.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/library_filter_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/library_search/library_search_status.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/util/list_extensions.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/map_bool_helper.dart';

part 'library_search_model.freezed.dart';

@Freezed(copyWith: true)
abstract class LibrarySearchModel with _$LibrarySearchModel {
  const factory LibrarySearchModel({
    @Default(false) bool loading,
    @Default(false) bool selecteMode,
    @Default(<ItemBaseModel, bool>{}) Map<ItemBaseModel, bool> folderOverwrite,
    @Default(<ViewModel, bool>{}) Map<ViewModel, bool> views,
    @Default(<ItemBaseModel>[]) List<ItemBaseModel> posters,
    @Default(<ItemBaseModel>[]) List<ItemBaseModel> selectedPosters,
    @Default(LibraryFilterModel()) LibraryFilterModel filters,
    @Default(<String, int>{}) Map<String, int> lastIndices,
    @Default(<String, int>{}) Map<String, int> libraryItemCounts,
    @Default(false) bool fetchingItems,
    @Default(null) Object? error,
    @Default(SearchTypeTab.all) SearchTypeTab typeTab,

    /// Global search: the video library (view id) each loaded poster came from, by item id.
    @Default(<String, String>{}) Map<String, String> libraryOf,

    /// The filters (query and tab included) of the last completed load; null before the first one.
    @Default(null) LibraryFilterModel? loadedFilters,

    /// The filters the screen started from (the library's own defaults); [hasActiveFilters] compares against them.
    @Default(LibraryFilterModel()) LibraryFilterModel baseFilters,
  }) = _LibrarySearchModel;
}

extension LibrarySearchModelX on LibrarySearchModel {
  /// Filters differ from the screen's own defaults ([baseFilters]); the query and the type tab are not filters (spec §6).
  /// The current filters, query and tab have finished loading at least once.
  bool get hasLoadedCurrent => loadedFilters == filters;

  /// The name(s) of the library or folders this screen searches in.
  String get libraryName =>
      (folderOverwrite.isNotEmpty ? folderOverwrite.included.map((e) => e.name) : views.included.map((e) => e.name))
          .join(", ");

  bool get hasActiveFilters => activeFilterCount > 0 || isBooksLibrary && filters.tags.selectedBookTags.isNotEmpty;

  /// Only books libraries, not a folder: their types and languages are filters of their own, above the grid.
  bool get isBooksLibrary {
    final included = views.included;
    return folderOverwrite.isEmpty &&
        included.isNotEmpty &&
        included.every((view) => view.collectionType == CollectionType.books);
  }

  /// The tags of the filter panel.
  Map<String, bool> get panelTags => isBooksLibrary ? filters.tags.withoutBookTags : filters.tags;

  /// The movie and series libraries, in the user's view order: the global search's library tabs.
  List<ViewModel> get videoLibraries => views.keys
      .where((view) => const {CollectionType.movies, CollectionType.tvshows}.contains(view.collectionType))
      .toList();

  /// The "Filtres · n" count: one per panel filter kind that differs from [baseFilters]. The query, the type tab and
  /// the sort (a strip control) are not filters.
  int get activeFilterCount {
    final f = filters;
    final b = baseFilters;
    bool differs<T>(Map<T, bool> a, Map<T, bool> c) =>
        !const SetEquality().equals(a.included.toSet(), c.included.toSet());
    final kinds = [
      f.favourites != b.favourites || f.rated != b.rated || differs(f.itemFilters, b.itemFilters),
      differs(f.genres, b.genres),
      differs(f.years, b.years),
      differs(f.studios, b.studios),
      differs(panelTags, isBooksLibrary ? b.tags.withoutBookTags : b.tags),
      differs(f.officialRatings, b.officialRatings),
      differs(f.types.setKeys(typeTab.itemTypes, false), b.types.setKeys(typeTab.itemTypes, false)),
      f.recursive != b.recursive || f.hideEmptyShows != b.hideEmptyShows || f.groupBy != b.groupBy,
    ];
    return kinds.where((changed) => changed).length;
  }

  /// The one movie or series library this screen pages through, where "Ma note" and the rated filters apply:
  /// a library opened on its own or a global-search library tab. Null in Tout, folder/collection mode and group-by,
  /// which page several sources at once.
  ViewModel? get reviewLibrary {
    if (folderOverwrite.isNotEmpty || filters.groupBy != GroupBy.none) {
      return null;
    }
    final included = views.included.toList();
    final view = views.hasEnabled
        ? (included.length == 1 ? included.first : null)
        : (typeTab.kind == SearchTabKind.library
              ? videoLibraries.firstWhereOrNull((view) => view.id == typeTab.libraryId)
              : null);
    return const {CollectionType.movies, CollectionType.tvshows}.contains(view?.collectionType) ? view : null;
  }

  /// A load that ran with [loadedWith] must run again: the filters, query or tab changed while it was running.
  bool needsReload(LibraryFilterModel? loadedWith) => loadedWith != null && loadedWith != filters;

  /// Selects [tab]: `filters.types` becomes exactly the tab's types, or the base types for Tout and library tabs.
  LibrarySearchModel withTypeTab(SearchTypeTab tab) => copyWith(
    typeTab: tab,
    filters: filters.copyWith(types: _tabTypes(filters.types, tab)),
  );

  /// Resets the filters to [baseFilters], keeping the search query and the current type tab.
  LibrarySearchModel clearFiltersKeepTab() {
    final cleared = filters.clear().loadModel(baseFilters, books: isBooksLibrary);
    return copyWith(
      filters: cleared.copyWith(searchQuery: filters.searchQuery, types: _tabTypes(cleared.types, typeTab)),
    );
  }

  Map<FladderItemType, bool> _tabTypes(Map<FladderItemType, bool> types, SearchTypeTab tab) {
    if (tab.itemTypes.isEmpty) {
      return types.replaceMap(baseFilters.types);
    }
    return {for (final type in types.keys) type: false, for (final type in tab.itemTypes) type: true};
  }

  int get totalItemCount {
    if (libraryItemCounts.isEmpty) return posters.length;
    int totalCount = 0;
    for (var item in libraryItemCounts.values) {
      totalCount += item;
    }
    return totalCount;
  }

  bool get allDoneFetching {
    if (libraryItemCounts.isEmpty) return false;
    if (libraryItemCounts.length != lastIndices.length) {
      return false;
    } else {
      for (var item in libraryItemCounts.entries) {
        if (lastIndices[item.key] != item.value) {
          return false;
        }
      }
    }
    return true;
  }

  String searchBarTitle(BuildContext context) {
    if (folderOverwrite.isNotEmpty) {
      return context.localized.searchInLibraryHint(folderOverwrite.included.map((e) => e.name).join(", "));
    }
    return views.included.length == 1
        ? context.localized.searchInLibraryHint(views.included.first.name)
        : context.localized.searchEverythingHint;
  }

  List<ItemBaseModel> get activePosters => selectedPosters.isNotEmpty ? selectedPosters : posters;

  /// Play all (⋯ menu) is offered only in music and photo / home-video libraries.
  bool get canPlayAll =>
      views.included.isNotEmpty &&
      views.included.every(
        (view) => const {
          CollectionType.music,
          CollectionType.homevideos,
          CollectionType.photos,
        }.contains(view.collectionType),
      );

  static const Set<FladderItemType> _openMultipleTypes = {
    FladderItemType.folder,
    FladderItemType.photoAlbum,
    FladderItemType.musicAlbum,
    FladderItemType.musicArtist,
    FladderItemType.series,
    FladderItemType.season,
  };

  static const Set<FladderItemType> _playButtonTypes = {
    FladderItemType.series,
    FladderItemType.episode,
    FladderItemType.season,
    FladderItemType.movie,
    FladderItemType.musicVideo,
    FladderItemType.tvchannel,
    FladderItemType.folder,
  };

  static const Set<FladderItemType> _galleryButtonTypes = {
    FladderItemType.photo,
    FladderItemType.video,
    FladderItemType.photoAlbum,
    FladderItemType.folder,
  };

  static const Set<FladderItemType> _musicButtonTypes = {
    FladderItemType.audio,
    FladderItemType.musicAlbum,
    FladderItemType.musicArtist,
    FladderItemType.folder,
  };

  bool get showOpenMultiple {
    if (totalItemCount == 0) return false;
    if (selectedPosters.isNotEmpty) {
      for (var i = 0; i < selectedPosters.length; i++) {
        if (!_openMultipleTypes.contains(selectedPosters[i].type)) return false;
      }
      return true;
    }
    return false;
  }

  bool get showPlayButtons {
    if (totalItemCount == 0) return false;
    final list = activePosters;
    if (list.isNotEmpty) {
      for (var i = 0; i < list.length; i++) {
        if (_playButtonTypes.contains(list[i].type)) return true;
      }
      return false;
    }
    final included = filters.types.included;
    return included.isEmpty || included.containsAny(_playButtonTypes);
  }

  bool get showGalleryButtons {
    if (totalItemCount == 0) return false;
    final list = activePosters;
    if (list.isNotEmpty) {
      for (var i = 0; i < list.length; i++) {
        if (_galleryButtonTypes.contains(list[i].type)) return true;
      }
      return false;
    }
    final included = filters.types.included;
    return included.isEmpty || included.containsAny(_galleryButtonTypes);
  }

  bool get showMusicButtons {
    if (totalItemCount == 0) return false;
    final list = activePosters;
    if (list.isNotEmpty) {
      for (var i = 0; i < list.length; i++) {
        if (_musicButtonTypes.contains(list[i].type)) return true;
      }
      return false;
    }
    final included = filters.types.included;
    return included.isEmpty || included.containsAny(_musicButtonTypes);
  }

  LibrarySearchModel resetLazyLoad() {
    return copyWith(selectedPosters: [], lastIndices: const {}, libraryItemCounts: const {});
  }

  LibrarySearchModel fullReset() {
    return copyWith(posters: [], selectedPosters: [], lastIndices: const {}, libraryItemCounts: const {});
  }

  LibrarySearchModel setFiltersToDefault() {
    return copyWith(filters: const LibraryFilterModel());
  }

  (int? min, int? max) get yearRange {
    final years = filters.years.included;
    if (years.isEmpty) return (null, null);
    return (
      years.reduce((value, element) => value < element ? value : element),
      years.reduce((value, element) => value > element ? value : element),
    );
  }

  (int min, int max) get availableYearRange {
    final years = filters.years.keys;
    if (years.isEmpty) return (DateTime.now().year - 100, DateTime.now().year + 10);
    return (
      years.reduce((value, element) => value < element ? value : element),
      years.reduce((value, element) => value > element ? value : element),
    );
  }

  List<String> get currentIds => folderOverwrite.isNotEmpty
      ? folderOverwrite.included.map((e) => e.id).toList()
      : views.included.map((e) => e.id).toList();

  bool shouldRefresh(LibrarySearchModel other) {
    return !const DeepCollectionEquality().equals(folderOverwrite, other.folderOverwrite) ||
        !const DeepCollectionEquality().equals(views, other.views) ||
        // Two library tabs share the same type filter, so the tab itself must trigger a reload.
        typeTab != other.typeTab ||
        filters != other.filters;
  }
}
