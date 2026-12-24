import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:fladder/models/items/special_feature_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/items/season_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:logging/logging.dart' as logging;

final seasonDetailsProvider =
    StateNotifierProvider.autoDispose.family<SeasonDetailsNotifier, SeasonModel?, String>((ref, id) {
  return SeasonDetailsNotifier(ref);
});

class SeasonDetailsNotifier extends StateNotifier<SeasonModel?> {
  SeasonDetailsNotifier(this.ref) : super(null);

  final Ref ref;

  late final JellyService api = ref.read(jellyApiProvider);

  Future<Response?> fetchDetails(String seasonId) async {
    SeasonModel? newState;

    // Fetch season metadata and special features concurrently.
    final specialFeaturesFuture = api
        .itemsItemIdSpecialFeaturesGet(itemId: seasonId)
        .then(
          (res) => res.body ?? <BaseItemDto>[],
          onError: (Object e, StackTrace s) {
            log(
              "Failed to get special features for season id $seasonId due to $e",
              level: logging.Level.WARNING.value,
              error: e,
              stackTrace: s,
            );
            return <BaseItemDto>[];
          },
        );

    final season = await api.usersUserIdItemsItemIdGet(itemId: seasonId);
    if (!mounted) return season;
    if (season.body != null) newState = season.bodyOrThrow as SeasonModel;

    final (episodes, specialFeatures) = await (
      api.showsSeriesIdEpisodesGet(
        seriesId: newState?.seriesId ?? "",
        seasonId: newState?.id,
        season: newState?.season,
        fields: [ItemFields.overview, ItemFields.candelete, ItemFields.candownload, ItemFields.parentid],
      ),
      specialFeaturesFuture,
    ).wait;

    if (!mounted) return season;
    newState = newState?.copyWith(
        episodes: EpisodeModel.episodesFromDto(episodes.body?.items, ref).toList(),
        specialFeatures: SpecialFeatureModel.specialFeaturesFromDto(specialFeatures, ref).toList());
    state = newState;
    return season;
  }
}
