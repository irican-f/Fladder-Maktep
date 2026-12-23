import 'dart:convert';
import 'dart:io';

import 'package:chopper/chopper.dart' as chopper;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart' as enums;
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/channel_model.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/items/series_model.dart';
import 'package:fladder/models/seerr/seerr_dashboard_model.dart';
import 'package:fladder/models/seerr_credentials_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/models/syncing/database_item.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/items/episode_details_provider.dart';
import 'package:fladder/providers/items/movies_details_provider.dart';
import 'package:fladder/providers/items/series_details_provider.dart';
import 'package:fladder/providers/library_screen_provider.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/live_tv_provider.dart';
import 'package:fladder/providers/seerr/seerr_details_provider.dart';
import 'package:fladder/providers/seerr_api_provider.dart';
import 'package:fladder/providers/seerr_service_provider.dart';
import 'package:fladder/providers/seerr_user_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/seerr/seerr_models.dart';

import 'benchmark_harness.dart';

const _simRtt = Duration(milliseconds: 25);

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

/// Fake JellyService simulating realistic 25ms network RTT per HTTP call and counting requests.
class _SimulatedJellyService implements JellyService {
  _SimulatedJellyService(this.ref);

  @override
  final Ref ref;

  int requestCount = 0;

  Future<void> _delay() async {
    requestCount++;
    await Future<void>.delayed(_simRtt);
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> usersUserIdViewsGet({
    bool? includeExternalContent,
    List<enums.CollectionType>? presetViews,
    bool? includeHidden,
  }) async {
    await _delay();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: [
          dto.BaseItemDto(id: 'lib-movies', name: 'Films', collectionType: enums.CollectionType.movies),
          dto.BaseItemDto(id: 'lib-tv', name: 'Séries', collectionType: enums.CollectionType.tvshows),
          dto.BaseItemDto(id: 'lib-music', name: 'Musique', collectionType: enums.CollectionType.music),
          dto.BaseItemDto(id: 'lib-livetv', name: 'TV', collectionType: enums.CollectionType.livetv),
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
    return _ok(List.generate(6, (i) => _movieDto('latest-${parentId}_$i', 'Latest $i')));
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
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: List.generate(
          12,
          (i) => dto.BaseItemDto(
            id: 'ch-$i',
            name: 'Channel $i',
            type: enums.BaseItemKind.tvchannel,
          ),
        ),
        totalRecordCount: 12,
      ),
    );
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> liveTvChannelPrograms({
    required List<String> channelIds,
    DateTime? minStartDate,
    DateTime? maxStartDate,
    DateTime? minEndDate,
    DateTime? maxEndDate,
  }) async {
    await _delay();
    final ids = channelIds;
    final now = DateTime.now();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: [
          for (final cid in ids)
            dto.BaseItemDto(
              id: 'prog-$cid',
              name: 'Program on $cid',
              channelId: cid,
              type: enums.BaseItemKind.program,
              startDate: now.subtract(const Duration(minutes: 15)),
              endDate: now.add(const Duration(minutes: 45)),
            ),
        ],
        totalRecordCount: ids.length,
      ),
    );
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
        items: List.generate(8, (i) => ItemBaseModel.fromBaseDto(_movieDto('item-${parentId ?? "all"}_$i', 'Item $i'), ref)),
        totalRecordCount: 8,
        startIndex: 0,
      ),
    );
  }

  @override
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> usersUserIdItemsGet({
    String? parentId,
    List<enums.ItemSortBy>? sortBy,
    List<enums.SortOrder>? sortOrder,
    int? limit,
    bool? recursive,
    List<enums.BaseItemKind>? includeItemTypes,
  }) async {
    await _delay();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: List.generate(8, (i) => _movieDto('uitem-${parentId ?? "all"}_$i', 'UItem $i')),
        totalRecordCount: 8,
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
  Future<chopper.Response<dto.BaseItemDtoQueryResult>> genresGet({
    String? parentId,
    List<enums.ItemSortBy>? sortBy,
    List<enums.SortOrder>? sortOrder,
    List<enums.BaseItemKind>? includeItemTypes,
  }) async {
    await _delay();
    return _ok(
      dto.BaseItemDtoQueryResult(
        items: List.generate(
          10,
          (i) => dto.BaseItemDto(id: 'genre-$i', name: 'Genre $i', type: enums.BaseItemKind.genre),
        ),
        totalRecordCount: 10,
      ),
    );
  }

  @override
  Future<chopper.Response<ItemBaseModel>> usersUserIdItemsItemIdGet({String? itemId}) async {
    await _delay();
    final isSeries = itemId?.startsWith('series') == true;
    final isEp = itemId?.startsWith('ep') == true;
    final raw = isSeries
        ? _seriesDto(itemId!, 'Benchmark Series', tmdbId: 1399)
        : isEp
            ? _episodeDto(itemId!, 'series-1', 1, 1)
            : _movieDto(itemId ?? 'movie-1', 'Benchmark Movie', tmdbId: 27205);
    return _ok(ItemBaseModel.fromBaseDto(raw, ref));
  }

  @override
  Future<chopper.Response<List<dto.BaseItemDto>>> itemsItemIdSpecialFeaturesGet({required String itemId}) async {
    await _delay();
    return _ok([_movieDto('sf-1', 'Making Of')]);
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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SimulatedSeerrService implements SeerrService {
  _SimulatedSeerrService(this.ref);

  @override
  final Ref ref;

  int requestCount = 0;

  Future<void> _delay() async {
    requestCount++;
    await Future<void>.delayed(_simRtt);
  }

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
  Future<chopper.Response<SeerrMovieDetails>> movieDetails({required int tmdbId, String? language}) async {
    await _delay();
    return _ok(
      SeerrMovieDetails(
        id: tmdbId,
        title: 'Movie $tmdbId',
        overview: 'Movie overview',
        releaseDate: '2024-05-01',
        voteAverage: 8.1,
        genres: [SeerrGenre(id: 1, name: 'Sci-Fi')],
        mediaInfo: SeerrMediaInfo(status: 5),
      ),
    );
  }

  @override
  Future<chopper.Response<SeerrTvDetails>> tvDetails({required int tvId, String? language}) async {
    await _delay();
    return _ok(
      SeerrTvDetails(
        id: tvId,
        name: 'TV $tvId',
        overview: 'TV overview',
        firstAirDate: '2023-01-01',
        voteAverage: 8.6,
        genres: [SeerrGenre(id: 2, name: 'Drama')],
        mediaInfo: SeerrMediaInfo(status: 5),
      ),
    );
  }

  @override
  Future<SeerrRatingsResponse?> movieRatings(int movieId) async {
    await _delay();
    return SeerrRatingsResponse();
  }

  @override
  Future<SeerrRtRating?> tvRatings(int tvId) async {
    await _delay();
    return SeerrRtRating(criticsScore: 92, audienceScore: 88);
  }

  @override
  Future<chopper.Response<SeerrUserModel>> me() async {
    await _delay();
    return _ok(SeerrUserModel(id: 1, displayName: 'Tester', settings: SeerrUserSettings(discoverRegion: 'FR')));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AccountModel _testAccount() => AccountModel(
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
      seerrCredentials: const SeerrCredentialsModel(
        serverUrl: 'https://seerr.maktep.example/',
        apiKey: 'key-123',
      ),
      userSettings: UserSettings(
        pDashboardSorting: const {
          DashboardSorting.nextUp: true,
          DashboardSorting.liveTV: true,
          DashboardSorting.recentlyAdded: true,
          DashboardSorting.recommendations: true,
          DashboardSorting.popular: true,
          DashboardSorting.genres: true,
          DashboardSorting.topRated: true,
        },
      ),
    );

class _FakeUser extends User {
  @override
  AccountModel? build() => _testAccount();
}

class _FakeJellyApi extends JellyApi {
  _FakeJellyApi(this.onCreate);
  final void Function(_SimulatedJellyService) onCreate;

  @override
  JellyService build() {
    final s = _SimulatedJellyService(ref);
    onCreate(s);
    return s;
  }
}

class _FakeSeerrApi extends SeerrApi {
  _FakeSeerrApi(this.onCreate);
  final void Function(_SimulatedSeerrService) onCreate;

  @override
  SeerrService build() {
    final s = _SimulatedSeerrService(ref);
    onCreate(s);
    return s;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late Directory tempDir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    tempDir = await Directory.systemTemp.createTemp('fladder_net_bench_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    if (await tempDir.exists()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  test('B6: Dashboard cold load waterfall (4 libraries, 12 LiveTV channels, 25ms RTT)', () async {
    int lastRequests = 0;
    await measureAsync(
      'B6_dashboard_cold_load',
      () async {
        late _SimulatedJellyService fakeJelly;
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
            userProvider.overrideWith(_FakeUser.new),
            jellyApiProvider.overrideWith(() => _FakeJellyApi((s) => fakeJelly = s)),
          ],
        );
        try {
          // Keep liveTvProvider alive for the duration of the refresh just like the live UI.
          final subLiveTv = container.listen(liveTvProvider, (_, _) {});
          await container.read(dashboardProvider.notifier).refreshDashboard();
          final home = container.read(dashboardProvider);
          expect(home.nextUp, isNotEmpty);
          expect(home.activePrograms, hasLength(12));
          expect(home.recommendations, isNotEmpty);
          expect(home.genreRows, isNotEmpty);
          expect(home.topRated, isNotEmpty);
          lastRequests = fakeJelly.requestCount;
          subLiveTv.close();
        } finally {
          container.dispose();
        }
      },
      warmup: 1,
      runs: 3,
      extraBuilder: () => {'httpRequests': lastRequests},
    );
  });

  test('B7: Detail screens load (Movie + 15-season Series + Episode + Seerr TV, 25ms RTT)', () async {
    int jellyReqs = 0;
    int seerrReqs = 0;

    await measureAsync(
      'B7_detail_screens_load',
      () async {
        late _SimulatedJellyService fakeJelly;
        late _SimulatedSeerrService fakeSeerr;
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
            userProvider.overrideWith(_FakeUser.new),
            jellyApiProvider.overrideWith(() => _FakeJellyApi((s) => fakeJelly = s)),
            seerrApiProvider.overrideWith(() => _FakeSeerrApi((s) => fakeSeerr = s)),
          ],
        );
        try {
          late Ref capturedRef;
          final refGrab = Provider<int>((ref) {
            capturedRef = ref;
            return 0;
          });
          container.read(refGrab);

          final seedMovie = MovieModel.fromBaseDto(_movieDto('movie-1', 'Inception', tmdbId: 27205), capturedRef);
          final seedSeries = SeriesModel.fromBaseDto(_seriesDto('series-1', 'Breaking Bad', tmdbId: 1399), capturedRef);
          final seedEpisode = EpisodeModel.fromBaseDto(_episodeDto('ep-1_1', 'series-1', 1, 1), capturedRef);

          // Keep autoDispose detail providers alive while open (matching real mounted screens)
          final sMovie = container.listen(movieDetailsProvider('movie-1'), (_, _) {});
          final sSeries = container.listen(seriesDetailsProvider('series-1'), (_, _) {});
          final sEp = container.listen(episodeDetailsProvider('ep-1_1'), (_, _) {});
          final sSeerr = container.listen(
            seerrDetailsProvider(tmdbId: 1399, mediaType: SeerrMediaType.tvshow),
            (_, _) {},
          );

          // Measure sequential user navigations across 4 detail screens:
          await container.read(movieDetailsProvider('movie-1').notifier).fetchDetails(seedMovie);
          await container.read(seriesDetailsProvider('series-1').notifier).fetchDetails(seedSeries);
          await container.read(episodeDetailsProvider('ep-1_1').notifier).fetchDetails(seedEpisode);
          await container.read(seerrDetailsProvider(tmdbId: 1399, mediaType: SeerrMediaType.tvshow).notifier).fetch();

          expect(container.read(movieDetailsProvider('movie-1'))?.related, isNotEmpty);
          expect(container.read(seriesDetailsProvider('series-1'))?.seasons, hasLength(15));
          expect(container.read(episodeDetailsProvider('ep-1_1')).episodes, hasLength(375));
          jellyReqs = fakeJelly.requestCount;
          seerrReqs = fakeSeerr.requestCount;
          sMovie.close();
          sSeries.close();
          sEp.close();
          sSeerr.close();
        } finally {
          container.dispose();
        }
      },
      warmup: 1,
      runs: 3,
      extraBuilder: () => {'jellyRequests': jellyReqs, 'seerrRequests': seerrReqs},
    );
  });

  test('B8: LibraryScreen.loadLibrary + LibrarySearch bulk updateMultiUserData (50/500)', () async {
    int lastRequests = 0;
    await measureAsync(
      'B8_library_load_and_bulk_update',
      () async {
        late _SimulatedJellyService fakeJelly;
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWith((ref) => prefs),
            serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
            userProvider.overrideWith(_FakeUser.new),
            jellyApiProvider.overrideWith(() => _FakeJellyApi((s) => fakeJelly = s)),
          ],
        );
        try {
          final viewModel = ViewModel(
            name: 'Films',
            id: 'lib-movies',
            serverId: 'srv-1',
            dateCreated: DateTime(2024),
            canDelete: false,
            canDownload: false,
            parentId: 'root',
            imageData: null,
            collectionType: enums.CollectionType.movies,
            playAccess: enums.PlayAccess.full,
            recentlyAdded: const [],
            childCount: 100,
            path: null,
          );
          await container.read(libraryScreenProvider.notifier).setViewType({
            LibraryViewType.recommended,
            LibraryViewType.favourites,
          });
          await container.read(libraryScreenProvider.notifier).loadLibrary(viewModel);

          // Also benchmark bulk updateMultiUserData on 500 posters (50 updates):
          late Ref capturedRef;
          container.read(Provider<int>((ref) {
            capturedRef = ref;
            return 0;
          }));
          const searchKey = ValueKey('bench-search');
          final searchNotifier = container.read(librarySearchProvider(searchKey).notifier);
          final posters = List<ItemBaseModel>.generate(
            500,
            (i) => MovieModel.fromBaseDto(_movieDto('m-$i', 'Movie $i'), capturedRef),
          );
          searchNotifier.state = searchNotifier.state.copyWith(posters: posters);
          final updates = <String, UserData?>{
            for (var i = 0; i < 50; i++) 'm-${i * 7}': const UserData(played: true, isFavourite: true),
          };
          await searchNotifier.updateMultiUserData(updates);
          lastRequests = fakeJelly.requestCount;
        } finally {
          container.dispose();
        }
      },
      warmup: 1,
      runs: 3,
      extraBuilder: () => {'httpRequests': lastRequests},
    );
  });

  test('B9: Drift SQLite Sync DB (200 synced items + disk data.json + queries + inserts)', () async {
    final syncDir = await Directory.systemTemp.createTemp('fladder_drift_bench_');
    addTearDown(() async {
      if (await syncDir.exists()) {
        try {
          await syncDir.delete(recursive: true);
        } catch (_) {}
      }
    });

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        serverUrlProvider.overrideWith((ref) => 'https://jellyfin.maktep.example'),
        userProvider.overrideWith(_FakeUser.new),
      ],
    );
    addTearDown(container.dispose);

    late Ref capturedRef;
    container.read(Provider<int>((ref) {
      capturedRef = ref;
      return 0;
    }));

    final db = AppDatabase(capturedRef, NativeDatabase.memory());
    addTearDown(db.close);

    // Seed 10 series x 19 episodes = 200 items, each with a realistic data.json on disk.
    final itemsToSeed = <SyncedItem>[];
    for (var s = 0; s < 10; s++) {
      final seriesId = 'sync-series-$s';
      final seriesPath = '${syncDir.path}${Platform.pathSeparator}$seriesId';
      await Directory(seriesPath).create(recursive: true);
      await File('$seriesPath${Platform.pathSeparator}data.json')
          .writeAsString(jsonEncode(_seriesDto(seriesId, 'Synced Series $s').toJson()));
      itemsToSeed.add(
        SyncedItem(
          id: seriesId,
          userId: 'user-bench-1',
          parentId: null,
          sortName: 'series_${s.toString().padLeft(2, '0')}',
          path: seriesPath,
          unSyncedData: false,
          userData: const UserData(),
        ),
      );
      for (var e = 0; e < 19; e++) {
        final epId = 'sync-ep-${s}_$e';
        final epPath = '${syncDir.path}${Platform.pathSeparator}$epId';
        await Directory(epPath).create(recursive: true);
        await File('$epPath${Platform.pathSeparator}data.json')
            .writeAsString(jsonEncode(_episodeDto(epId, seriesId, 1, e + 1).toJson()));
        itemsToSeed.add(
          SyncedItem(
            id: epId,
            userId: 'user-bench-1',
            parentId: seriesId,
            sortName: 'ep_${e.toString().padLeft(2, '0')}',
            path: epPath,
            unSyncedData: false,
            userData: const UserData(),
          ),
        );
      }
    }
    await db.insertMultipleEntries(itemsToSeed);

    int loadedParents = 0;
    await measureAsync(
      'B9_drift_sync_db_200_items',
      () async {
        // 1. Read root items (as SyncNotifier does)
        final roots = await db.getParentItems.get();
        loadedParents = roots.length;
        // 2. Read all items (simulates full sync scan / watch emission)
        final all = await db.getAllItems.get();
        expect(all.length, 200);
        // 3. Upsert 30 items via insertItem
        for (var i = 0; i < 30; i++) {
          await db.insertItem(itemsToSeed[i].copyWith(fileSize: 100000 + i));
        }
        // 4. Recursive children lookup for all 10 series
        for (var s = 0; s < 10; s++) {
          final children = await db.getNestedChildrenRecursive('sync-series-$s');
          expect(children.length, 19);
        }
      },
      warmup: 1,
      runs: 5,
      extraBuilder: () => {'roots': loadedParents, 'total': 200},
    );
  });
}
