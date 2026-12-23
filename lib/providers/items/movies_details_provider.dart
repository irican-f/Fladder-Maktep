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

      // Fetch item metadata, special features, and related titles concurrently (3 RTTs -> 1 RTT).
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

      final response = await itemFuture;
      if (!ref.mounted || response.body == null) return null;
      final newState = (response.bodyOrThrow as MovieModel).copyWith(
        related: state?.related ?? const [],
        seerrRelated: state?.seerrRelated ?? const [],
        seerrRecommended: state?.seerrRecommended ?? const [],
      );

      state = newState;

      // Launch all 3 Seerr calls in parallel while awaiting already-in-flight specialFeatures & related.
      final seerrCreds = ref.read(userProvider)?.seerrCredentials;
      final tmdbId = seerrCreds?.isConfigured == true ? newState.tmdbId : null;
      final seerr = tmdbId != null ? ref.read(seerrApiProvider) : null;

      final (specialFeatures, related, seerrRelated, seerrRecommended, seerrPoster) = await (
        specialFeaturesFuture,
        relatedFuture,
        seerr != null
            ? seerr.discoverRelatedMovies(tmdbId: tmdbId!)
            : Future<List<SeerrDashboardPosterModel>>.value(const []),
        seerr != null
            ? seerr.discoverRecommendedMovies(tmdbId: tmdbId!)
            : Future<List<SeerrDashboardPosterModel>>.value(const []),
        seerr != null
            ? seerr.fetchDashboardPosterFromIds(tmdbId: tmdbId!, mediaType: SeerrMediaType.movie)
            : Future<SeerrDashboardPosterModel?>.value(null),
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
