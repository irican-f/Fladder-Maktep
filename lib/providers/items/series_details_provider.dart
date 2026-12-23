import 'dart:async';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:logging/logging.dart' as logging;

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/season_model.dart';
import 'package:fladder/models/items/series_model.dart';
import 'package:fladder/models/items/special_feature_model.dart';
import 'package:fladder/models/seerr/seerr_dashboard_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/related_provider.dart';
import 'package:fladder/providers/seerr_api_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';

final seriesDetailsProvider =
    StateNotifierProvider.autoDispose.family<SeriesDetailViewNotifier, SeriesModel?, String>((ref, id) {
  return SeriesDetailViewNotifier(ref);
});

class SeriesDetailViewNotifier extends StateNotifier<SeriesModel?> {
  SeriesDetailViewNotifier(this.ref) : super(null);

  final Ref ref;

  late final JellyService api = ref.read(jellyApiProvider);

  Future<Response?> fetchDetails(ItemBaseModel seriesModel) async {
    try {
      if (seriesModel is SeriesModel) {
        state = state ?? seriesModel;
      }

      // Launch all 5 independent Jellyfin series calls — plus Seerr when tmdbId is already known —
      // concurrently at T=0 (1 RTT total instead of 2).
      final itemFuture = api.usersUserIdItemsItemIdGet(itemId: seriesModel.id);
      final seasonsFuture = api.showsSeriesIdSeasonsGet(
        seriesId: seriesModel.id,
        enableUserData: false,
      );
      final episodesFuture = api.showsSeriesIdEpisodesGet(
        seriesId: seriesModel.id,
        enableUserData: true,
        fields: [
          ItemFields.mediastreams,
          ItemFields.mediasources,
          ItemFields.overview,
          ItemFields.candownload,
        ],
      );
      final specialFeaturesFuture = api.itemsItemIdSpecialFeaturesGet(itemId: seriesModel.id).then(
        (res) => res.body ?? <BaseItemDto>[],
        onError: (Object e, StackTrace s) {
          log(
            "Failed to get special features for series id ${seriesModel.id} due to $e",
            level: logging.Level.WARNING.value,
            error: e,
            stackTrace: s,
          );
          return <BaseItemDto>[];
        },
      );
      final relatedFuture = ref.read(relatedUtilityProvider).relatedContent(seriesModel.id);

      final seerrCreds = ref.read(userProvider)?.seerrCredentials;
      final seerrConfigured = seerrCreds?.isConfigured == true;
      final earlyTmdbId = seerrConfigured ? seriesModel.tmdbId : null;
      final seerrApi = seerrConfigured ? ref.read(seerrApiProvider) : null;

      Future<List<SeerrDashboardPosterModel>>? earlySeerrRelated;
      Future<List<SeerrDashboardPosterModel>>? earlySeerrRecommended;
      Future<SeerrDashboardPosterModel?>? earlySeerrPoster;
      if (seerrApi != null && earlyTmdbId != null) {
        earlySeerrRelated = seerrApi.discoverRelatedSeries(tmdbId: earlyTmdbId);
        earlySeerrRecommended = seerrApi.discoverRecommendedSeries(tmdbId: earlyTmdbId);
        earlySeerrPoster = seerrApi.fetchDashboardPosterFromIds(
          tmdbId: earlyTmdbId,
          mediaType: SeerrMediaType.tvshow,
        );
      }

      // One failing before it is awaited must not surface as an uncaught error; awaiting it below still throws.
      seasonsFuture.ignore();
      episodesFuture.ignore();
      specialFeaturesFuture.ignore();
      relatedFuture.ignore();
      earlySeerrRelated?.ignore();
      earlySeerrRecommended?.ignore();
      earlySeerrPoster?.ignore();
      final response = await itemFuture;
      if (!mounted || response.body == null) return null;
      var newState = (response.bodyOrThrow as SeriesModel).copyWith(
        related: state?.related ?? const [],
        seerrRelated: state?.seerrRelated ?? const [],
        seerrRecommended: state?.seerrRecommended ?? const [],
        availableEpisodes: state?.availableEpisodes ?? const [],
        seasons: state?.seasons ?? const [],
        canDownload: state?.canDownload ?? false,
      );

      state = newState;

      final tmdbId = seerrConfigured ? newState.tmdbId : null;
      final reuseEarlySeerr = tmdbId != null && tmdbId == earlyTmdbId && earlySeerrRelated != null;

      final (seasons, episodes, specialFeatures, related, seerrRelated, seerrRecommended, seerrPoster) = await (
        seasonsFuture,
        episodesFuture,
        specialFeaturesFuture,
        relatedFuture,
        reuseEarlySeerr
            ? earlySeerrRelated
            : (seerrApi != null && tmdbId != null
                  ? seerrApi.discoverRelatedSeries(tmdbId: tmdbId)
                  : Future<List<SeerrDashboardPosterModel>>.value(const [])),
        reuseEarlySeerr
            ? earlySeerrRecommended!
            : (seerrApi != null && tmdbId != null
                  ? seerrApi.discoverRecommendedSeries(tmdbId: tmdbId)
                  : Future<List<SeerrDashboardPosterModel>>.value(const [])),
        reuseEarlySeerr
            ? earlySeerrPoster!
            : (seerrApi != null && tmdbId != null
                  ? seerrApi.fetchDashboardPosterFromIds(tmdbId: tmdbId, mediaType: SeerrMediaType.tvshow)
                  : Future<SeerrDashboardPosterModel?>.value(null)),
      ).wait;

      if (!mounted) return response;

      final newEpisodes = EpisodeModel.episodesFromDto(episodes.body?.items, ref);

      // Single O(E) pass grouping episodes by season + counting unplayed & downloadable flags.
      final episodesBySeason = <int, List<EpisodeModel>>{};
      final unplayedBySeason = <int, int>{};
      var episodesCanDownload = false;
      for (var i = 0; i < newEpisodes.length; i++) {
        final ep = newEpisodes[i];
        if (!episodesCanDownload && ep.canDownload == true) {
          episodesCanDownload = true;
        }
        (episodesBySeason[ep.season] ??= <EpisodeModel>[]).add(ep);
        if (ep.status == EpisodeStatus.available && ep.userData.played == false) {
          unplayedBySeason[ep.season] = (unplayedBySeason[ep.season] ?? 0) + 1;
        }
      }

      String? seerrUrl;
      if (tmdbId != null && seerrPoster?.mediaInfo?.mediaStatus != SeerrMediaStatus.unknown) {
        final seerrServerUrl = ref.read(userProvider.select((value) => value?.seerrCredentials?.serverUrl));
        seerrUrl = '${seerrServerUrl}tv/$tmdbId';
      }

      newState = newState.copyWith(
        seasons: SeasonModel.seasonsFromDto(seasons.body?.items, ref).map((element) {
          final unPlayedCount = unplayedBySeason[element.season] ?? 0;
          return element.copyWith(
            canDownload: true,
            episodes: episodesBySeason[element.season] ?? const [],
            userData: UserData(
              unPlayedItemCount: unPlayedCount,
              played: unPlayedCount == 0,
            ),
          );
        }).toList(),
        specialFeatures: SpecialFeatureModel.specialFeaturesFromDto(specialFeatures, ref),
        canDownload: episodesCanDownload,
        availableEpisodes: newEpisodes,
        related: related.body,
        seerrRelated: seerrRelated,
        seerrRecommended: seerrRecommended,
        overview: newState.overview.copyWith(seerrUrl: seerrUrl),
      );

      state = newState;
      return response;
    } catch (e) {
      log("Error fetching series details: $e");
      return null;
    }
  }

  void updateEpisodeInfo(EpisodeModel episode) {
    final index = state?.availableEpisodes?.indexWhere((e) => e.id == episode.id);

    final newList = state?.availableEpisodes?.toList() ?? [];
    newList[index ?? 0] = episode;

    if (index != null) {
      state = state?.copyWith(
        availableEpisodes: newList,
      );
    }
  }

  void setCurrentEpisode(EpisodeModel? episodeModel) {
    state = state?.copyWith(selectedEpisode: episodeModel);
  }
}
