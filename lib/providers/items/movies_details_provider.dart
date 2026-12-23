import 'dart:async';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:logging/logging.dart' as logging;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/special_feature_model.dart';
import 'package:fladder/models/seerr/seerr_dashboard_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/related_provider.dart';
import 'package:fladder/providers/seerr_api_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';

part 'movies_details_provider.g.dart';

@riverpod
class MovieDetails extends _$MovieDetails {
  late final JellyService api = ref.read(jellyApiProvider);

  @override
  MovieModel? build(String arg) => null;

  @override
  bool updateShouldNotify(MovieModel? previous, MovieModel? next) => !identical(previous, next);

  Future<Response?> fetchDetails(ItemBaseModel item) async {
    try {
      if (item is MovieModel) {
        state = state ?? item;
      }

      // Fetch item metadata, special features, related titles — and Seerr calls when tmdbId is already known —
      // all concurrently at T=0 (1 RTT total instead of 2).
      final specialFeaturesFuture = api.itemsItemIdSpecialFeaturesGet(itemId: item.id).then(
        (res) => res.body ?? <BaseItemDto>[],
        onError: (Object e, StackTrace s) {
          log(
            "Failed to get special features for movie id ${item.id} due to $e",
            level: logging.Level.WARNING.value,
            error: e,
            stackTrace: s,
          );
          return <BaseItemDto>[];
        },
      );
      final relatedFuture = ref.read(relatedUtilityProvider).relatedContent(item.id);
      final itemFuture = api.usersUserIdItemsItemIdGet(itemId: item.id);

      final seerrCreds = ref.read(userProvider)?.seerrCredentials;
      final seerrConfigured = seerrCreds?.isConfigured == true;
      final earlyTmdbId = seerrConfigured ? item.tmdbId : null;
      final seerrApi = seerrConfigured ? ref.read(seerrApiProvider) : null;

      Future<List<SeerrDashboardPosterModel>>? earlySeerrRelated;
      Future<List<SeerrDashboardPosterModel>>? earlySeerrRecommended;
      Future<SeerrDashboardPosterModel?>? earlySeerrPoster;
      if (seerrApi != null && earlyTmdbId != null) {
        earlySeerrRelated = seerrApi.discoverRelatedMovies(tmdbId: earlyTmdbId);
        earlySeerrRecommended = seerrApi.discoverRecommendedMovies(tmdbId: earlyTmdbId);
        earlySeerrPoster = seerrApi.fetchDashboardPosterFromIds(tmdbId: earlyTmdbId, mediaType: SeerrMediaType.movie);
      }

      // One failing before it is awaited must not surface as an uncaught error; awaiting it below still throws.
      specialFeaturesFuture.ignore();
      relatedFuture.ignore();
      earlySeerrRelated?.ignore();
      earlySeerrRecommended?.ignore();
      earlySeerrPoster?.ignore();
      final response = await itemFuture;
      if (!ref.mounted || response.body == null) return null;
      final newState = (response.bodyOrThrow as MovieModel).copyWith(
        related: state?.related ?? const [],
        seerrRelated: state?.seerrRelated ?? const [],
        seerrRecommended: state?.seerrRecommended ?? const [],
      );

      state = newState;

      final tmdbId = seerrConfigured ? newState.tmdbId : null;
      final reuseEarlySeerr = tmdbId != null && tmdbId == earlyTmdbId && earlySeerrRelated != null;

      final (specialFeatures, related, seerrRelated, seerrRecommended, seerrPoster) = await (
        specialFeaturesFuture,
        relatedFuture,
        reuseEarlySeerr
            ? earlySeerrRelated
            : (seerrApi != null && tmdbId != null
                  ? seerrApi.discoverRelatedMovies(tmdbId: tmdbId)
                  : Future<List<SeerrDashboardPosterModel>>.value(const [])),
        reuseEarlySeerr
            ? earlySeerrRecommended!
            : (seerrApi != null && tmdbId != null
                  ? seerrApi.discoverRecommendedMovies(tmdbId: tmdbId)
                  : Future<List<SeerrDashboardPosterModel>>.value(const [])),
        reuseEarlySeerr
            ? earlySeerrPoster!
            : (seerrApi != null && tmdbId != null
                  ? seerrApi.fetchDashboardPosterFromIds(tmdbId: tmdbId, mediaType: SeerrMediaType.movie)
                  : Future<SeerrDashboardPosterModel?>.value(null)),
      ).wait;

      if (!ref.mounted) return null;

      final List<SpecialFeatureModel> specialFeatureModel = SpecialFeatureModel.specialFeaturesFromDto(
        specialFeatures,
        ref,
      ).toList();

      String? seerrUrl;
      if (tmdbId != null && seerrPoster?.mediaInfo?.mediaStatus != SeerrMediaStatus.unknown) {
        final seerrServerUrl = ref.read(userProvider.select((value) => value?.seerrCredentials?.serverUrl));
        seerrUrl = '${seerrServerUrl}movie/$tmdbId';
      }

      state = newState.copyWith(
        related: related.body,
        seerrRelated: seerrRelated,
        seerrRecommended: seerrRecommended,
        overview: state?.overview.copyWith(seerrUrl: seerrUrl),
        specialFeatures: specialFeatureModel,
      );
      return null;
    } catch (e) {
      log("Error fetching movie details: $e");
      return null;
    }
  }

  void setMediaStreamHelper(MediaStreamsModel changed) {
    state = state?.copyWith(mediaStreams: changed);
  }
}
