import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/recommended_model.dart';
import 'package:fladder/providers/service_provider.dart';

/// `/Movies/Recommendations` as rows; shared by the library overview and the Accueil.
Future<List<RecommendedModel>> fetchMovieRecommendations(
  JellyService api,
  Ref ref, {
  String? parentId,
  required int categoryLimit,
  required int itemLimit,
}) async {
  final response = await api.moviesRecommendationsGet(
    parentId: parentId,
    categoryLimit: categoryLimit,
    fields: [ItemFields.overview, ItemFields.primaryimageaspectratio],
    itemLimit: itemLimit,
  );
  return (response.body?.map((e) => RecommendedModel.fromBaseDto(e, ref)) ?? []).toList();
}

/// One row of a genre, by id when known, otherwise by name; null when the genre has no matching items.
Future<RecommendedModel?> fetchGenreRow(
  JellyService api, {
  required String name,
  String? genreId,
  String? parentId,
  required List<BaseItemKind> includeItemTypes,
  required int limit,
  bool? isPlayed,
}) async {
  final response = await api.itemsGet(
    parentId: parentId,
    genreIds: genreId != null ? [genreId] : null,
    genres: genreId == null ? [name] : null,
    isPlayed: isPlayed,
    limit: limit,
    recursive: true,
    includeItemTypes: includeItemTypes,
    enableImageTypes: [ImageType.primary],
    fields: [ItemFields.mediasourcecount, ItemFields.primaryimageaspectratio, ItemFields.overview],
    sortBy: [ItemSortBy.random],
    enableTotalRecordCount: false,
    imageTypeLimit: 1,
    sortOrder: [SortOrder.ascending],
  );
  final items = response.body?.items;
  if (items == null || items.isEmpty) {
    return null;
  }
  return RecommendedModel(name: Other(name), posters: items);
}
