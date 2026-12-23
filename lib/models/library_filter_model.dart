import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:freezed_annotation/freezed_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/util/map_bool_helper.dart';

part 'library_filter_model.freezed.dart';
part 'library_filter_model.g.dart';

@Freezed(copyWith: true)
abstract class LibraryFilterModel with _$LibraryFilterModel {
  const LibraryFilterModel._();

  const factory LibraryFilterModel({
    @Default("") String searchQuery,
    @Default({}) Map<String, bool> genres,
    @Default({ItemFilter.isplayed: false, ItemFilter.isunplayed: false, ItemFilter.isresumable: false})
    @Default({})
    Map<ItemFilter, bool> itemFilters,
    @StudioEncoder() @Default({}) Map<Studio, bool> studios,
    @Default({}) Map<String, bool> tags,
    @Default({}) Map<int, bool> years,
    @Default({}) Map<String, bool> officialRatings,
    @Default({
      FladderItemType.audio: false,
      FladderItemType.boxset: false,
      FladderItemType.book: false,
      FladderItemType.collectionFolder: false,
      FladderItemType.episode: false,
      FladderItemType.folder: false,
      FladderItemType.movie: false,
      FladderItemType.musicAlbum: false,
      FladderItemType.musicVideo: false,
      FladderItemType.photo: false,
      FladderItemType.person: false,
      FladderItemType.photoAlbum: false,
      FladderItemType.series: false,
      FladderItemType.video: false,
    })
    Map<FladderItemType, bool> types,
    @Default(SortingOptions.sortName) SortingOptions sortingOption,
    @Default(SortingOrder.ascending) SortingOrder sortOrder,
    bool? favourites,

    /// Rated by me (JellyMaktep reviews): only rated, only not rated, or both (null).
    bool? rated,
    @Default(true) bool hideEmptyShows,
    @Default(false) bool? recursive,
    @Default(GroupBy.none) GroupBy groupBy,
    @Default(false) bool isDefault,
  }) = _LibraryFilterModel;

  bool get hasActiveFilters => this != defaultFilter;

  /// [books]: in a books library, where the types and languages among the tags are filters of their own.
  LibraryFilterModel loadModel(LibraryFilterModel model, {bool books = false}) {
    final loadedTags = tags.replaceMap(model.tags);
    return copyWith(
      searchQuery: model.searchQuery,
      genres: genres.replaceMap(model.genres),
      itemFilters: itemFilters.replaceMap(model.itemFilters),
      studios: studios.replaceMap(model.studios),
      tags: books ? loadedTags.selectBookTagsOf(model.tags) : loadedTags,
      years: years.setAll(false).replaceMap(model.years),
      officialRatings: officialRatings.replaceMap(model.officialRatings),
      types: types.replaceMap(model.types),
      sortingOption: model.sortingOption,
      sortOrder: model.sortOrder,
      favourites: model.favourites,
      rated: model.rated,
      hideEmptyShows: model.hideEmptyShows,
      recursive: model.recursive,
      groupBy: model.groupBy,
    );
  }

  factory LibraryFilterModel.fromJson(Map<String, dynamic> json) => _$LibraryFilterModelFromJson(json);

  static bool _sameIncluded<T>(Map<T, bool> a, Map<T, bool> b) {
    if (identical(a, b)) return true;
    if (a.isEmpty && b.isEmpty) return true;
    int countA = 0;
    for (final entry in a.entries) {
      if (entry.value) {
        if (b[entry.key] != true) return false;
        countA++;
      }
    }
    int countB = 0;
    for (final value in b.values) {
      if (value) countB++;
    }
    return countA == countB;
  }

  @override
  bool operator ==(covariant LibraryFilterModel other) {
    if (identical(this, other)) return true;
    if (other.searchQuery != searchQuery ||
        other.sortingOption != sortingOption ||
        other.sortOrder != sortOrder ||
        other.favourites != favourites ||
        other.rated != rated ||
        other.recursive != recursive ||
        other.groupBy != groupBy ||
        other.hideEmptyShows != hideEmptyShows) {
      return false;
    }
    return _sameIncluded(other.genres, genres) &&
        _sameIncluded(other.studios, studios) &&
        _sameIncluded(other.tags, tags) &&
        _sameIncluded(other.years, years) &&
        _sameIncluded(other.officialRatings, officialRatings) &&
        _sameIncluded(other.types, types) &&
        _sameIncluded(other.itemFilters, itemFilters);
  }

  @override
  int get hashCode {
    return itemFilters.hashCode ^
        genres.hashCode ^
        studios.hashCode ^
        tags.hashCode ^
        years.hashCode ^
        officialRatings.hashCode ^
        types.hashCode ^
        sortingOption.hashCode ^
        sortOrder.hashCode ^
        favourites.hashCode ^
        rated.hashCode ^
        recursive.hashCode ^
        groupBy.hashCode ^
        hideEmptyShows.hashCode;
  }

  LibraryFilterModel get defaultFilter => LibraryFilterModel(
    genres: genres.setAll(false),
    tags: tags.setAll(false),
    officialRatings: officialRatings.setAll(false),
    years: years.setAll(false),
    studios: studios.setAll(false),
    itemFilters: itemFilters.setAll(false),
    types: types.setAll(false),
  );

  LibraryFilterModel get removeIfFalse {
    return copyWith(
      genres: genres.removeIfFalse,
      tags: tags.removeIfFalse,
      officialRatings: officialRatings.removeIfFalse,
      years: years.removeIfFalse,
      studios: studios.removeIfFalse,
      itemFilters: itemFilters.removeIfFalse,
      types: types.removeIfFalse,
    );
  }

  LibraryFilterModel clear() {
    return defaultFilter;
  }
}

extension LibraryMapFilter<T> on Map<T, bool> {
  Map<T, bool> get removeIfFalse {
    final newMap = Map<T, bool>.from(this);
    newMap.removeWhere((key, value) => !value);
    return newMap;
  }
}

class StudioEncoder implements JsonConverter<Map<Studio, bool>, String> {
  const StudioEncoder();

  @override
  Map<Studio, bool> fromJson(String json) {
    final decodedMap = jsonDecode(json) as Map<dynamic, dynamic>;
    final studios = decodedMap.map((key, value) => MapEntry(Studio.fromJson(key), value as bool));
    return studios;
  }

  @override
  String toJson(Map<Studio, bool> studios) => jsonEncode(studios.map((key, value) => MapEntry(key.toJson(), value)));
}

extension LibrarySearchRouteExtension on LibrarySearchRoute {
  /// Opens search with [model]'s filters; its sort only with [keepSort] (a saved filter), else the user's default.
  LibrarySearchRoute withFilter(LibraryFilterModel model, {bool keepSort = false}) {
    return LibrarySearchRoute(
      parentId: args?.parentId,
      favourites: model.favourites,
      sortOrder: keepSort ? model.sortOrder : null,
      sortingOptions: keepSort ? model.sortingOption : null,
      types: model.types,
      genres: model.genres,
      studios: model.studios,
      itemFilters: model.itemFilters,
      tags: model.tags,
      years: model.years,
      recursive: model.recursive,
      isDefault: model.isDefault,
      query: model.searchQuery,
    );
  }
}
