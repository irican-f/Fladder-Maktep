import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter/foundation.dart' show ValueKey, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart' as enums;
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/home_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/items/series_model.dart';
import 'package:fladder/models/library_filters_model.dart';
import 'package:fladder/models/recommended_model.dart';
import 'package:fladder/models/seerr/seerr_dashboard_model.dart';
import 'package:fladder/models/seerr_credentials_model.dart';
import 'package:fladder/models/settings/arguments_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/models/views_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart' as app_conn;
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/items/movies_details_provider.dart';
import 'package:fladder/providers/items/series_details_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/live_tv_provider.dart';
import 'package:fladder/providers/seerr_api_provider.dart';
import 'package:fladder/providers/seerr_service_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/dashboard/dashboard_screen.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

import 'benchmark_harness.dart';

/// Simulated remote Jellyfin RTT (50 ms per HTTP round-trip).
const _rtt = Duration(milliseconds: 50);

chopper.Response<T> _ok<T>(T body) => chopper.Response<T>(http.Response('', 200), body);

dto.BaseItemDto _movieDto(String id, String name, {int? tmdbId}) => dto.BaseItemDto(
      id: id,
      name: name,
      sortName: name.toLowerCase(),
      type: enums.BaseItemKind.movie,
      productionYear: 2024,
      communityRating: 8.2,
      criticRating: 88,
      overview: 'Overview for $name',
      genres: const ['Action', 'Sci-Fi', 'Drama'],
      providerIds: tmdbId != null ? {'Tmdb': '$tmdbId'} : null,
      imageTags: {'Primary': 'p_$id'},
      backdropImageTags: ['bd_$id'],
      userData: const dto.UserItemDataDto(played: false, isFavorite: false),
    );

dto.BaseItemDto _seriesDto(String id, String name, {int? tmdbId}) => dto.BaseItemDto(
      id: id,
      name: name,
      sortName: name.toLowerCase(),
      type: enums.BaseItemKind.series,
      productionYear: 2023,
      communityRating: 8.7,
      overview: 'Series overview for $name',
      providerIds: tmdbId != null ? {'Tmdb': '$tmdbId'} : null,
      imageTags: {'Primary': 'p_$id'},
      backdropImageTags: ['bd_$id'],
      userData: const dto.UserItemDataDto(played: false, isFavorite: false),
    );

dto.BaseItemDto _episodeDto(String id, String seriesId, int season, int ep) => dto.BaseItemDto(
      id: id,
      name: 'Episode $season-$ep',
      sortName: 's${season}e$ep',
      type: enums.BaseItemKind.episode,
      seriesId: seriesId,
      seriesName: 'Benchmark Series',
      parentIndexNumber: season,
      indexNumber: ep,
      locationType: enums.LocationType.filesystem,
      imageTags: {'Primary': 'p_$id'},
      userData: dto.UserItemDataDto(played: ep.isEven, isFavorite: false),
    );

MovieModel _uiMovie(String id, String title) => MovieModel(
      id: id,
      name: title,
      originalTitle: title,
      sortName: title.toLowerCase(),
      status: '',
      parentId: 'lib-movies',
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: 0.67,
      parentImages: null,
      overview: const OverviewModel(yearAired: 2024, communityRating: 8.1),
      userData: const UserData(),
      canDelete: false,
      canDownload: false,
      mediaStreams: MediaStreamsModel(versionStreams: const []),
      premiereDate: DateTime(2024),
      chapters: const [],
    );

class _JourneyJellyService implements JellyService {
  _JourneyJellyService(this.ref);

  @override
  final Ref ref;

  int requestCount = 0;

  late final dto.JellyfinOpenApi _rawApi = dto.JellyfinOpenApi.create(
    client: chopper.ChopperClient(
      baseUrl: Uri.parse('https://jellyfin.maktep.example'),
      client: MockClient((request) async {
        requestCount++;
        await Future<void>.delayed(_rtt);
        return http.Response('{"SeriesIds":[]}', 200);
      }),
    ),
  );

  @override
  dto.JellyfinOpenApi get api => _rawApi;

  Future<void> _delay() async {
    requestCount++;
    await Future<void>.delayed(_rtt);
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> liveTvChannelsGet({
    enums.ChannelType? type,
    int? startIndex,
    bool? isMovie,
    bool? isSeries,
    bool? isNews,
    bool? isKids,
    bool? isSports,
    int? limit,
    bool? isFavorite,
    bool? isLiked,
    bool? isDisliked,
    bool? enableImages,
    int? imageTypeLimit,
    List<enums.ImageType>? enableImageTypes,
    List<enums.ItemFields>? fields,
    bool? addCurrentProgram,
    bool? enableUserData,
    List<enums.ItemSortBy>? sortBy,
    enums.SortOrder? sortOrder,
    bool? enableFavoriteSorting,
  }) async {
    await _delay();
    return _ok(const dto.BaseItemDtoQueryResult(items: [], totalRecordCount: 0));
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> usersUserIdViewsGet({
    bool? includeExternalContent,
    List<enums.CollectionType>? presetViews,
    bool? includeHidden,
  }) async {
    await _delay();
    return _ok(
      const dto.BaseItemDtoQueryResult(
        items: [
          dto.BaseItemDto(id: 'lib-movies', name: 'Films', collectionType: enums.CollectionType.movies),
          dto.BaseItemDto(id: 'lib-tv', name: 'Séries', collectionType: enums.CollectionType.tvshows),
          dto.BaseItemDto(id: 'lib-music', name: 'Musique', collectionType: enums.CollectionType.music),
          dto.BaseItemDto(id: 'lib-books', name: 'Livres', collectionType: enums.CollectionType.books),
        ],
        totalRecordCount: 4,
      ),
    );
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> usersUserIdItemsResumeGet({
    int? startIndex,
    int? limit,
    String? searchTerm,
    String? parentId,
    List<enums.ItemFields>? fields,
    List<enums.MediaType>? mediaTypes,
    bool? enableUserData,
    int? imageTypeLimit,
    List<enums.ImageType>? enableImageTypes,
    List<enums.BaseItemKind>? excludeItemTypes,
    List<enums.BaseItemKind>? includeItemTypes,
    bool? enableTotalRecordCount,
    bool? enableImages,
    bool? excludeActiveSessions,
  }) async {
    await _delay();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: List.generate(4, (i) => _movieDto('resume-$i', 'Resume $i')),
        totalRecordCount: 4,
      ),
    );
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> showsNextUpGet({
    int? startIndex,
    int? limit,
    List<enums.ItemFields>? fields,
    String? seriesId,
    String? parentId,
    bool? enableImages,
    int? imageTypeLimit,
    List<enums.ImageType>? enableImageTypes,
    bool? enableUserData,
    DateTime? nextUpDateCutoff,
    bool? enableTotalRecordCount,
    bool? disableFirstEpisode,
    bool? enableResumable,
    bool? enableRewatching,
  }) async {
    await _delay();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: List.generate(6, (i) => _episodeDto('next-$i', 'series-$i', 1, i + 1)),
        totalRecordCount: 6,
      ),
    );
  }

  @override
  Future<chopper.Response<List<dto.BaseItemDto>>> usersUserIdItemsLatestGet({
    String? parentId,
    List<enums.ItemFields>? fields,
    List<enums.BaseItemKind>? includeItemTypes,
    bool? isPlayed,
    bool? enableImages,
    int? imageTypeLimit,
    List<enums.ImageType>? enableImageTypes,
    bool? enableUserData,
    int? limit,
    bool? groupItems,
  }) async {
    await _delay();
    return _ok(List.generate(8, (i) => _movieDto('latest-${parentId}_$i', 'Latest $i')));
  }

  @override
  Future<chopper.Response<ServerQueryResult>> itemsGet({
    String? maxOfficialRating,
    bool? hasThemeSong,
    bool? hasThemeVideo,
    bool? hasSubtitles,
    bool? hasSpecialFeature,
    bool? hasTrailer,
    String? adjacentTo,
    int? parentIndexNumber,
    bool? hasParentalRating,
    bool? isHd,
    bool? is4K,
    List<enums.LocationType>? locationTypes,
    List<enums.LocationType>? excludeLocationTypes,
    bool? isMissing,
    bool? isUnaired,
    num? minCommunityRating,
    num? minCriticRating,
    DateTime? minPremiereDate,
    DateTime? minDateLastSaved,
    DateTime? minDateLastSavedForUser,
    DateTime? maxPremiereDate,
    bool? hasOverview,
    bool? hasImdbId,
    bool? hasTmdbId,
    bool? hasTvdbId,
    bool? isMovie,
    bool? isSeries,
    bool? isNews,
    bool? isKids,
    bool? isSports,
    List<String>? excludeItemIds,
    int? startIndex,
    int? limit,
    bool? recursive,
    String? searchTerm,
    List<enums.SortOrder>? sortOrder,
    String? parentId,
    List<enums.ItemFields>? fields,
    List<enums.BaseItemKind>? excludeItemTypes,
    List<enums.BaseItemKind>? includeItemTypes,
    List<enums.ItemFilter>? filters,
    bool? isFavorite,
    List<enums.MediaType>? mediaTypes,
    List<enums.ImageType>? imageTypes,
    List<enums.ItemSortBy>? sortBy,
    bool? isPlayed,
    List<String>? genres,
    List<String>? officialRatings,
    List<String>? tags,
    List<int>? years,
    bool? enableUserData,
    int? imageTypeLimit,
    List<enums.ImageType>? enableImageTypes,
    String? person,
    List<String>? personIds,
    List<String>? personTypes,
    List<String>? studios,
    List<String>? artists,
    List<String>? excludeArtistIds,
    List<String>? artistIds,
    List<String>? albumArtistIds,
    List<String>? contributingArtistIds,
    List<String>? albums,
    List<String>? albumIds,
    List<String>? ids,
    List<enums.VideoType>? videoTypes,
    String? minOfficialRating,
    bool? isLocked,
    bool? isPlaceHolder,
    bool? hasOfficialRating,
    bool? collapseBoxSetItems,
    int? minWidth,
    int? minHeight,
    int? maxWidth,
    int? maxHeight,
    bool? is3D,
    List<enums.SeriesStatus>? seriesStatus,
    String? nameStartsWithOrGreater,
    String? nameStartsWith,
    String? nameLessThan,
    List<String>? studioIds,
    List<String>? genreIds,
    bool? enableTotalRecordCount,
    bool? enableImages,
  }) async {
    await _delay();
    return _ok(
      ServerQueryResult(
        items: List.generate(
          24,
          (i) => ItemBaseModel.fromBaseDto(_movieDto('item-${parentId ?? "all"}_$i', 'Item $i'), ref),
        ),
        totalRecordCount: 24,
        startIndex: 0,
      ),
    );
  }

  @override
  Future<chopper.Response<List<dto.RecommendationDto>>> moviesRecommendationsGet({
    String? parentId,
    List<enums.ItemFields>? fields,
    int? categoryLimit,
    int? itemLimit,
  }) async {
    await _delay();
    return _ok([
      dto.RecommendationDto(
        baselineItemName: 'Inception',
        recommendationType: enums.RecommendationType.similartorecentlyplayed,
        items: List.generate(6, (i) => _movieDto('rec-$i', 'Rec $i')),
      ),
    ]);
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> itemsItemIdSimilarGet({
    String? itemId,
    int? limit,
  }) async {
    await _delay();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: List.generate(6, (i) => _movieDto('sim-$i', 'Similar $i')),
        totalRecordCount: 6,
      ),
    );
  }

  @override
  Future<chopper.Response<ItemBaseModel>> usersUserIdItemsItemIdGet({String? itemId}) async {
    await _delay();
    final isSeries = itemId?.startsWith('series') == true;
    final raw = isSeries
        ? _seriesDto(itemId!, 'Benchmark Series', tmdbId: 1399)
        : _movieDto(itemId ?? 'movie-1', 'Benchmark Movie', tmdbId: 27205);
    return _ok(ItemBaseModel.fromBaseDto(raw, ref));
  }

  @override
  Future<chopper.Response<List<dto.BaseItemDto>>> itemsItemIdSpecialFeaturesGet({required String itemId}) async {
    await _delay();
    return _ok([_movieDto('sf-1', 'Making Of')]);
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> showsSeriesIdSeasonsGet({
    required String? seriesId,
    bool? enableUserData,
    bool? isMissing,
    List<enums.ItemFields>? fields,
  }) async {
    await _delay();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: List.generate(
          15,
          (s) => dto.BaseItemDto(
            id: 'season-${s + 1}',
            name: 'Season ${s + 1}',
            type: enums.BaseItemKind.season,
            indexNumber: s + 1,
            seriesId: seriesId,
          ),
        ),
        totalRecordCount: 15,
      ),
    );
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> showsSeriesIdEpisodesGet({
    required String? seriesId,
    List<enums.ItemFields>? fields,
    int? season,
    String? seasonId,
    bool? isMissing,
    String? adjacentTo,
    String? startItemId,
    int? startIndex,
    int? limit,
    bool? enableImages,
    int? imageTypeLimit,
    List<enums.ImageType>? enableImageTypes,
    bool? enableUserData,
    enums.ShowsSeriesIdEpisodesGetSortBy? sortBy,
  }) async {
    await _delay();
    final eps = <dto.BaseItemDto>[];
    for (var s = 1; s <= 15; s++) {
      for (var e = 1; e <= 25; e++) {
        eps.add(_episodeDto('ep-${s}_$e', seriesId ?? 'series-1', s, e));
      }
    }
    return _ok(dto.BaseItemDtoQueryResult(items: eps, totalRecordCount: eps.length));
  }

  @override
  Future<chopper.Response<dto.QueryFilters>> itemsFilters2Get({
    String? parentId,
    List<enums.BaseItemKind>? includeItemTypes,
    bool? isAiring,
    bool? isMovie,
    bool? isSports,
    bool? isKids,
    bool? isNews,
    bool? isSeries,
    bool? recursive,
  }) async {
    await _delay();
    return _ok(const dto.QueryFilters(tags: ['4K', 'HDR']));
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> studiosGet({
    int? startIndex,
    int? limit,
    String? searchTerm,
    String? parentId,
    List<enums.ItemFields>? fields,
    List<enums.BaseItemKind>? excludeItemTypes,
    List<enums.BaseItemKind>? includeItemTypes,
    bool? isFavorite,
    bool? enableUserData,
    int? imageTypeLimit,
    List<enums.ImageType>? enableImageTypes,
    String? userId,
    String? nameStartsWithOrGreater,
    String? nameStartsWith,
    String? nameLessThan,
    bool? enableImages,
    bool? enableTotalRecordCount,
  }) async {
    await _delay();
    return _ok(
      const dto.BaseItemDtoQueryResult(
        items: [dto.BaseItemDto(id: 'st-1', name: 'Warner Bros')],
        totalRecordCount: 1,
      ),
    );
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> genresGet({
    String? parentId,
    List<enums.ItemSortBy>? sortBy,
    List<enums.SortOrder>? sortOrder,
    List<enums.BaseItemKind>? includeItemTypes,
  }) async {
    await _delay();
    return _ok(
      const dto.BaseItemDtoQueryResult(
        items: [dto.BaseItemDto(id: 'g-1', name: 'Action')],
        totalRecordCount: 1,
      ),
    );
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> yearsGet({
    String? parentId,
    List<enums.ItemSortBy>? sortBy,
    List<enums.SortOrder>? sortOrder,
    List<enums.BaseItemKind>? includeItemTypes,
  }) async {
    await _delay();
    return _ok(
      const dto.BaseItemDtoQueryResult(
        items: [dto.BaseItemDto(id: 'y-2024', name: '2024')],
        totalRecordCount: 1,
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _JourneySeerrService implements SeerrService {
  _JourneySeerrService(this.ref);

  @override
  final Ref ref;

  Future<void> _delay() => Future<void>.delayed(_rtt);

  @override
  Future<List<SeerrDashboardPosterModel>> discoverRelatedMovies({required int tmdbId, String? language}) async {
    await _delay();
    return const [];
  }

  @override
  Future<List<SeerrDashboardPosterModel>> discoverRecommendedMovies({required int tmdbId, String? language}) async {
    await _delay();
    return const [];
  }

  @override
  Future<List<SeerrDashboardPosterModel>> discoverRelatedSeries({required int tmdbId, String? language}) async {
    await _delay();
    return const [];
  }

  @override
  Future<List<SeerrDashboardPosterModel>> discoverRecommendedSeries({required int tmdbId, String? language}) async {
    await _delay();
    return const [];
  }

  @override
  Future<SeerrDashboardPosterModel?> fetchDashboardPosterFromIds({
    int? tmdbId,
    int? tvdbId,
    String? language,
    SeerrMediaType? mediaType,
  }) async {
    await _delay();
    final id = tmdbId ?? 0;
    return SeerrDashboardPosterModel(
      id: '$id',
      tmdbId: id,
      jellyfinItemId: null,
      type: mediaType ?? SeerrMediaType.movie,
      title: 'Title $id',
      overview: 'Overview',
      images: ImagesData(),
      mediaStatus: SeerrMediaStatus.available,
      mediaInfo: SeerrMediaInfo(status: 5),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AccountModel _makeAccount({String url = 'https://jellyfin.maktep.example', String? localUrl}) => AccountModel(
      name: 'BenchUser',
      id: 'user-bench-1',
      avatar: '',
      lastUsed: DateTime(2026),
      credentials: CredentialsModel(
        token: 'tok',
        url: url,
        localUrl: localUrl,
        serverId: 'srv-1',
        serverName: 'Maktep',
        deviceId: 'dev-1',
      ),
      seerrCredentials: const SeerrCredentialsModel(
        serverUrl: 'https://seerr.maktep.example/',
        apiKey: 'key-123',
      ),
      userSettings: UserSettings(
        pDashboardSorting: const {
          DashboardSorting.nextUp: true,
          DashboardSorting.recentlyAdded: true,
          DashboardSorting.recommendations: true,
          DashboardSorting.popular: true,
          DashboardSorting.genres: true,
          DashboardSorting.topRated: true,
        },
      ),
    );

class _FakeUser extends User {
  _FakeUser([this._account]);
  final AccountModel? _account;

  @override
  AccountModel? build() => _account ?? _makeAccount();
}

class _FakeJellyApi extends JellyApi {
  @override
  JellyService build() => _JourneyJellyService(ref);
}

class _FakeSeerrApi extends SeerrApi {
  @override
  SeerrService build() => _JourneySeerrService(ref);
}

class _PreloadedDashboard extends DashboardNotifier {
  _PreloadedDashboard(super.ref, HomeModel initial) {
    state = initial;
  }
}

class _PreloadedViews extends ViewsNotifier {
  _PreloadedViews(super.ref, ViewsModel initial) {
    state = initial;
  }
}

class _HiddenBannerSettings extends HomeSettingsNotifier {
  _HiddenBannerSettings(super.ref) {
    state = HomeSettingsModel.defaultModel().copyWith(homeBanner: HomeBanner.hide);
  }
}

class _StubDashboardRouter extends Fake implements StackRouter {
  @override
  RouteData get topRoute => _StubRouteData();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

class _StubRouteData extends Fake implements RouteData {
  @override
  String get name => DashboardRoute.name;
}

class _StaticWifiConnectivity extends app_conn.ConnectivityStatus {
  @override
  app_conn.ConnectionState build() => app_conn.ConnectionState.wifi;
}

class _PassthroughHttpOverrides extends HttpOverrides {}

String _generate500ItemsJson() {
  final items = List<Map<String, dynamic>>.generate(500, (i) {
    return {
      'Id': '00000000-0000-0000-0000-${i.toString().padLeft(12, '0')}',
      'Name': 'Benchmark Movie Title Number $i',
      'OriginalTitle': 'Original Benchmark Movie $i',
      'SortName': 'benchmark movie title ${i.toString().padLeft(4, '0')}',
      'ServerId': 'srv-1',
      'Type': 'Movie',
      'ProductionYear': 1980 + (i % 46),
      'PremiereDate': '2024-05-15T00:00:00.0000000Z',
      'DateCreated': '2025-01-10T12:00:00.0000000Z',
      'RunTimeTicks': 72000000000 + (i * 10000000),
      'CommunityRating': 7.5 + (i % 20) * 0.1,
      'CriticRating': 70 + (i % 30),
      'OfficialRating': 'PG-13',
      'Overview':
          'Detailed movie synopsis for benchmark item $i with enough realistic text to match a real Jellyfin library page response.',
      'Genres': ['Action', 'Sci-Fi', 'Thriller'],
      'Tags': ['4K', 'HDR'],
      'ParentId': 'lib-movies',
      'PrimaryImageAspectRatio': 0.6667,
      'CanDownload': true,
      'CanDelete': false,
      'ProviderIds': {'Tmdb': '${10000 + i}', 'Imdb': 'tt${1000000 + i}'},
      'ImageTags': {'Primary': 'tag_p_$i', 'Thumb': 'tag_t_$i'},
      'BackdropImageTags': ['bd_${i}_0'],
      'ImageBlurHashes': {
        'Primary': {'tag_p_$i': 'LEHV6nWB2yk8pyo0adR*.7kCMdnj'},
      },
      'UserData': {
        'PlaybackPositionTicks': (i % 3 == 0) ? 18000000000 : 0,
        'PlayCount': i % 4,
        'IsFavorite': i % 5 == 0,
        'Played': i % 4 > 0,
        'PlayedPercentage': (i % 3 == 0) ? 25.0 : 0.0,
        'UnplayedItemCount': 0,
        'Key': 'key_$i',
      },
    };
  });
  return jsonEncode({
    'Items': items,
    'TotalRecordCount': items.length,
    'StartIndex': 0,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (call) async => ['wifi'],
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('io.material.plugins/dynamic_color'),
      (call) async => null,
    );
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('io.material.plugins/dynamic_color'),
      null,
    );
  });

  test('U1 + U2: Accueil première rangée & Accueil complet (50ms RTT)', () async {
    final firstRowSamples = <double>[];
    final fullDashboardSamples = <double>[];

    for (var run = 0; run < 4; run++) {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWith((ref) => prefs),
          serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
          app_conn.offlineStateProvider.overrideWith((ref) => false),
          userProvider.overrideWith(_FakeUser.new),
          jellyApiProvider.overrideWith(_FakeJellyApi.new),
        ],
      );
      try {
        final subLiveTv = container.listen(liveTvProvider, (_, _) {});
        final sw = Stopwatch()..start();
        double? firstRowMs;
        final subDash = container.listen(dashboardProvider, (_, next) {
          if (firstRowMs == null &&
              next.loadedSections.contains(DashboardSorting.nextUp) &&
              next.nextUp.isNotEmpty) {
            firstRowMs = sw.elapsedMicroseconds / 1000.0;
          }
        });
        await container.read(dashboardProvider.notifier).refreshDashboard();
        sw.stop();
        final fullMs = sw.elapsedMicroseconds / 1000.0;
        final home = container.read(dashboardProvider);
        expect(home.nextUp, isNotEmpty);
        expect(home.recommendations, isNotEmpty);
        expect(home.genreRows, isNotEmpty);
        expect(home.topRated, isNotEmpty);
        expect(firstRowMs, isNotNull);
        if (run >= 1) {
          firstRowSamples.add(firstRowMs!);
          fullDashboardSamples.add(fullMs);
        }
        subDash.close();
        subLiveTv.close();
      } finally {
        container.dispose();
      }
    }

    BenchResult(name: 'U1_accueil_premiere_rangee', unit: 'ms', samples: firstRowSamples).report();
    BenchResult(name: 'U2_accueil_complet', unit: 'ms', samples: fullDashboardSamples).report();
  });

  test('U3: Fiche série complète (15 saisons × 25 ép + Seerr, 50ms RTT)', () async {
    await measureAsync(
      'U3_fiche_serie_complete',
      () async {
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
            userProvider.overrideWith(_FakeUser.new),
            jellyApiProvider.overrideWith(_FakeJellyApi.new),
            seerrApiProvider.overrideWith(_FakeSeerrApi.new),
          ],
        );
        try {
          late Ref capturedRef;
          container.read(Provider<int>((ref) {
            capturedRef = ref;
            return 0;
          }));
          final seedSeries = SeriesModel.fromBaseDto(
            _seriesDto('series-1', 'Breaking Bad', tmdbId: 1399),
            capturedRef,
          );
          final sub = container.listen(seriesDetailsProvider('series-1'), (_, _) {});
          await container.read(seriesDetailsProvider('series-1').notifier).fetchDetails(seedSeries);
          final loaded = container.read(seriesDetailsProvider('series-1'));
          expect(loaded?.seasons, hasLength(15));
          expect(loaded?.availableEpisodes, hasLength(375));
          expect(loaded?.overview.seerrUrl, isNotNull);
          sub.close();
        } finally {
          container.dispose();
        }
      },
      warmup: 1,
      runs: 3,
    );
  });

  test('U4: Fiche film complète (+ Seerr, 50ms RTT)', () async {
    await measureAsync(
      'U4_fiche_film_complete',
      () async {
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
            userProvider.overrideWith(_FakeUser.new),
            jellyApiProvider.overrideWith(_FakeJellyApi.new),
            seerrApiProvider.overrideWith(_FakeSeerrApi.new),
          ],
        );
        try {
          late Ref capturedRef;
          container.read(Provider<int>((ref) {
            capturedRef = ref;
            return 0;
          }));
          final seedMovie = MovieModel.fromBaseDto(
            _movieDto('movie-1', 'Inception', tmdbId: 27205),
            capturedRef,
          );
          final sub = container.listen(movieDetailsProvider('movie-1'), (_, _) {});
          await container.read(movieDetailsProvider('movie-1').notifier).fetchDetails(seedMovie);
          final loaded = container.read(movieDetailsProvider('movie-1'));
          expect(loaded?.related, isNotEmpty);
          expect(loaded?.overview.seerrUrl, isNotNull);
          sub.close();
        } finally {
          container.dispose();
        }
      },
      warmup: 1,
      runs: 3,
    );
  });

  test('U5: Bibliothèque, premières affiches (50ms RTT, viewsProvider déjà chargé)', () async {
    final samples = <double>[];
    for (var run = 0; run < 4; run++) {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWith((ref) => prefs),
          serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
          app_conn.offlineStateProvider.overrideWith((ref) => false),
          userProvider.overrideWith(_FakeUser.new),
          jellyApiProvider.overrideWith(_FakeJellyApi.new),
        ],
      );
      try {
        // App already loaded views when opening Home/Sidebar (not part of library tap latency).
        await container.read(viewsProvider.notifier).fetchViews();

        const libKey = ValueKey('bench-lib-movies');
        final completer = Completer<void>();
        final sw = Stopwatch()..start();
        double? firstPostersMs;
        final sub = container.listen(librarySearchProvider(libKey), (_, next) {
          if (firstPostersMs == null && next.posters.isNotEmpty) {
            firstPostersMs = sw.elapsedMicroseconds / 1000.0;
            completer.complete();
          }
        });
        final initFuture = container
            .read(librarySearchProvider(libKey).notifier)
            .initRefresh(parentIds: const ['lib-movies']);
        await completer.future;
        await initFuture;
        expect(container.read(librarySearchProvider(libKey)).posters, isNotEmpty);
        if (run >= 1) {
          samples.add(firstPostersMs!);
        }
        sub.close();
      } finally {
        container.dispose();
      }
    }
    BenchResult(name: 'U5_bibliotheque_premieres_affiches', unit: 'ms', samples: samples).report();
  });

  test('U6: Requête hors de chez toi pendant la vérification de connexion (latence 20 ms)', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      // Local URL blackholes (simulates unreachable LAN IP while away from home).
      final blackholeServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final pendingSockets = <HttpResponse>[];
      blackholeServer.listen((req) {
        pendingSockets.add(req.response);
        // Intentionally never respond within the 2s client timeout.
      });

      // Remote URL answers in 20 ms.
      final remoteServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      remoteServer.listen((req) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'Id': 'srv-1', 'ServerName': 'Maktep', 'Version': '10.10.0'}));
        await req.response.close();
      });

      try {
        final account = _makeAccount(
          url: 'http://127.0.0.1:${remoteServer.port}',
          localUrl: 'http://127.0.0.1:${blackholeServer.port}',
        );
        await measureAsync(
          'U6_requete_hors_domicile_probe_20ms',
          () async {
            final container = ProviderContainer(
              overrides: [
                sharedPreferencesProvider.overrideWith((ref) => prefs),
                userProvider.overrideWith(() => _FakeUser(account)),
              ],
            );
            try {
              final notifier = container.read(app_conn.connectivityStatusProvider.notifier);
              // Wait for build()'s probe to start, then measure how long a request calling waitForProbe() waits.
              await Future<void>.delayed(const Duration(milliseconds: 2));
              await notifier.waitForProbe();
              expect(container.read(app_conn.connectivityStatusProvider), isNot(app_conn.ConnectionState.offline));
            } finally {
              container.dispose();
            }
          },
          warmup: 1,
          runs: 3,
        );
      } finally {
        for (final res in pendingSockets) {
          try {
            await res.close();
          } catch (_) {}
        }
        await blackholeServer.close(force: true);
        await remoteServer.close(force: true);
      }
    }, _PassthroughHttpOverrides());
  });

  testWidgets('U7: Construction de l accueil (13 rangées × 16 affiches sur 1400×900)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    List<ItemBaseModel> makeRow(String prefix) =>
        List.generate(16, (i) => _uiMovie('${prefix}_$i', '$prefix Title $i'));

    final preloadedHome = HomeModel(
      resumeVideo: makeRow('resume'), // row 1
      nextUp: makeRow('nextup'), // row 2
      recommendations: [
        RecommendedModel(name: const Other('Inception'), posters: makeRow('rec1')), // row 3
        RecommendedModel(name: const Other('Interstellar'), posters: makeRow('rec2')), // row 4
      ],
      popular: makeRow('popular'), // row 5
      genreRows: [
        RecommendedModel(name: const Other('Action'), posters: makeRow('g1')), // row 6
        RecommendedModel(name: const Other('Sci-Fi'), posters: makeRow('g2')), // row 7
        RecommendedModel(name: const Other('Drama'), posters: makeRow('g3')), // row 8
      ],
      topRated: makeRow('top'), // row 9
      dashboardFilters: [
        DashboardFilterModel(
          filter: LibraryFiltersModel(id: 'f1', name: '4K HDR', isFavourite: false, ids: const ['lib-movies']),
          items: makeRow('filter1'),
        ), // row 10
      ],
      loadedSections: DashboardSorting.values.toSet(),
    );

    final dashViews = [
      ViewModel(
        name: 'Films',
        id: 'lib-movies',
        serverId: 'srv-1',
        dateCreated: DateTime(2024),
        canDelete: false,
        canDownload: false,
        parentId: '',
        collectionType: enums.CollectionType.movies,
        playAccess: enums.PlayAccess.full,
        imageData: ImagesData(),
        childCount: 500,
        path: '',
        recentlyAdded: makeRow('recent_movies'), // row 11
      ),
      ViewModel(
        name: 'Séries',
        id: 'lib-tv',
        serverId: 'srv-1',
        dateCreated: DateTime(2024),
        canDelete: false,
        canDownload: false,
        parentId: '',
        collectionType: enums.CollectionType.tvshows,
        playAccess: enums.PlayAccess.full,
        imageData: ImagesData(),
        childCount: 200,
        path: '',
        recentlyAdded: makeRow('recent_tv'), // row 12
      ),
      ViewModel(
        name: 'Documentaires',
        id: 'lib-docs',
        serverId: 'srv-1',
        dateCreated: DateTime(2024),
        canDelete: false,
        canDownload: false,
        parentId: '',
        collectionType: enums.CollectionType.movies,
        playAccess: enums.PlayAccess.full,
        imageData: ImagesData(),
        childCount: 80,
        path: '',
        recentlyAdded: makeRow('recent_docs'), // row 13
      ),
    ];

    final preloadedViews = ViewsModel(
      views: dashViews,
      dashboardViews: dashViews,
    );

    final account = AccountModel(
      name: 'BenchUser',
      id: 'user-bench-1',
      avatar: '',
      lastUsed: DateTime(2026),
      credentials: CredentialsModel(
        token: 'tok',
        url: 'https://jellyfin.maktep.example',
        serverId: 'srv-1',
        serverName: 'Maktep',
        deviceId: 'dev-1',
      ),
      userSettings: UserSettings(
        pDashboardSorting: const {
          DashboardSorting.nextUp: true,
          DashboardSorting.recommendations: true,
          DashboardSorting.popular: true,
          DashboardSorting.recentlyAdded: true,
          DashboardSorting.genres: true,
          DashboardSorting.topRated: true,
          DashboardSorting.filters: true,
        },
      ),
    );

    final samples = <double>[];
    final stubRouter = _StubDashboardRouter();

    for (var run = 0; run < 4; run++) {
      final scrollController = ScrollController();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      final sw = Stopwatch()..start();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            argumentsStateProvider.overrideWith((ref) => ArgumentsModel.fromArguments(const [], '', false)),
            userProvider.overrideWith(() => _FakeUser(account)),
            homeSettingsProvider.overrideWith((ref) => _HiddenBannerSettings(ref)),
            app_conn.connectivityStatusProvider.overrideWith(_StaticWifiConnectivity.new),
            app_conn.offlineStateProvider.overrideWith((ref) => false),
            jellyfinWebSocketProvider.overrideWith((ref) => const Stream.empty()),
            dashboardProvider.overrideWith((ref) => _PreloadedDashboard(ref, preloadedHome)),
            viewsProvider.overrideWith((ref) => _PreloadedViews(ref, preloadedViews)),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: FladderLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: StackRouterScope(
              controller: stubRouter,
              stateHash: run,
              child: AdaptiveLayout(
                data: AdaptiveLayoutModel(
                  viewSize: ViewSize.desktop,
                  layoutMode: LayoutMode.single,
                  inputDevice: InputDevice.pointer,
                  platform: TargetPlatform.windows,
                  isDesktop: true,
                  posterDefaults: const PosterDefaults(size: 350, ratio: 0.55),
                  controller: {HomeTabs.dashboard: scrollController},
                  sideBarWidth: 80,
                  topBarHeight: 0,
                  statusBarHeight: 0,
                ),
                child: const DashboardScreen(),
              ),
            ),
          ),
        ),
      );
      sw.stop();
      scrollController.dispose();

      if (run >= 1) {
        samples.add(sw.elapsedMicroseconds / 1000.0);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    BenchResult(name: 'U7_construction_accueil_13_rangees', unit: 'ms', samples: samples).report();
  });

  test('U8: Plus long blocage de l écran (500 éléments end-to-end JSON + DTO + ItemBaseModel)', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final payloadBytes = utf8.encode(_generate500ItemsJson());
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..add(payloadBytes);
        await req.response.close();
      });

      try {
        final baseUrl = 'http://127.0.0.1:${server.port}';
        final account = _makeAccount(url: baseUrl);
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            serverUrlProvider.overrideWith((ref) => baseUrl),
            app_conn.offlineStateProvider.overrideWith((ref) => false),
            userProvider.overrideWith(() => _FakeUser(account)),
          ],
        );
        try {
          // Warm up JIT & persistent worker isolate + HTTP keep-alive connection.
          final warmRes = await container.read(jellyApiProvider).itemsGet(parentId: 'lib-movies', limit: 500);
          expect(warmRes.body?.items, hasLength(500));

          final maxBlockSamples = <double>[];
          final totalWallSamples = <double>[];

          for (var run = 0; run < 5; run++) {
            final sw = Stopwatch()..start();
            int lastTickUs = 0;
            int maxGapUs = 0;

            final heartbeat = Timer.periodic(const Duration(milliseconds: 1), (_) {
              final nowUs = sw.elapsedMicroseconds;
              final gapUs = nowUs - lastTickUs;
              if (gapUs > maxGapUs) {
                maxGapUs = gapUs;
              }
              lastTickUs = nowUs;
            });

            // Give heartbeat one tick before starting the request.
            await Future<void>.delayed(const Duration(milliseconds: 3));
            lastTickUs = sw.elapsedMicroseconds;
            maxGapUs = 0;

            final reqSw = Stopwatch()..start();
            final res = await container.read(jellyApiProvider).itemsGet(parentId: 'lib-movies', limit: 500);
            reqSw.stop();

            // One final gap check right after itemsGet completes.
            final endGapUs = sw.elapsedMicroseconds - lastTickUs;
            if (endGapUs > maxGapUs) {
              maxGapUs = endGapUs;
            }
            heartbeat.cancel();
            sw.stop();

            expect(res.body?.items, hasLength(500));
            maxBlockSamples.add(maxGapUs / 1000.0);
            totalWallSamples.add(reqSw.elapsedMicroseconds / 1000.0);
          }

          final avgWall = totalWallSamples.reduce((a, b) => a + b) / totalWallSamples.length;
          BenchResult(
            name: 'U8_plus_long_blocage_ecran_500',
            unit: 'ms',
            samples: maxBlockSamples,
            extra: {'avgTotalWallMs': double.parse(avgWall.toStringAsFixed(2))},
          ).report();
        } finally {
          container.dispose();
        }
      } finally {
        await server.close(force: true);
      }
    }, _PassthroughHttpOverrides());
  });
}
