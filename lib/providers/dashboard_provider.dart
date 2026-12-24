import 'dart:async';
import 'dart:developer';
import 'dart:math' show Random;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/home_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/channel_model.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/library_filters_model.dart';
import 'package:fladder/models/recommended_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/anime_markers_provider.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/dashboard_filters_mixin.dart';
import 'package:fladder/providers/external_list_provider.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/live_tv_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/util/guarded_loading.dart';
import 'package:fladder/util/home_data_fetch.dart';
import 'package:fladder/util/home_rows.dart';
import 'package:fladder/util/list_extensions.dart';

final dashboardProvider = StateNotifierProvider<DashboardNotifier, HomeModel>((ref) {
  return DashboardNotifier(ref);
});

class DashboardNotifier extends StateNotifier<HomeModel> with DashboardFiltersMixin<HomeModel> {
  DashboardNotifier(this.ref) : super(HomeModel()) {
    ref.listen(jellyfinWebSocketProvider, (previous, next) {
      next.whenData(_handleWebSocketEvent);
    });
    // The books come back. A load under way left without them: another follows it.
    ref.listen(homeSettingsProvider.select((value) => value.booksPage), (_, booksPage) {
      if (!booksPage) {
        state.loading ? refreshDashboard() : refreshLoadedSections();
      }
    });
  }

  @override
  final Ref ref;
  bool _refreshRequested = false;

  late final JellyService api = ref.read(jellyApiProvider);

  Timer? _userDataTimer;

  /// Picked once per app opening so the genre rows rotate between openings but not during one.
  final int _genreSeed = Random().nextInt(1 << 30);

  /// Discovery sections whose last attempt failed: shown as empty rows, fetched again on the next refresh.
  final Set<DashboardSorting> _failedDiscoverySections = {};

  /// Discovery rows load once per app opening: not refreshed by [refreshLoadedSections] or a later refresh.
  static const _discoverySections = {
    DashboardSorting.recommendations,
    DashboardSorting.popular,
    DashboardSorting.genres,
    DashboardSorting.topRated,
  };

  @override
  FilterSortKey get filterSortKey => FilterSortKey.dashboard;

  @override
  List<DashboardFilterModel> get dashboardFilters => state.dashboardFilters;

  @override
  set dashboardFilters(List<DashboardFilterModel> filters) => state = state.copyWith(dashboardFilters: filters);

  void _handleWebSocketEvent(JellyfinWebSocketEvent event) {
    switch (event) {
      case JellyfinUserDataChanged():
        if (!event.isForUser(ref.read(userProvider)?.id)) return;
        final userData = event.userDataByItemId;
        requests.invalidate(userData.keys);
        _updateDashboardItems((item) => userData[item.id] == null ? item : item.copyWith(userData: userData[item.id]!));
        _userDataTimer?.cancel();
        _userDataTimer = Timer(const Duration(seconds: 1), () {
          refreshNextUpAndResume();
          refreshDashboardFilters((filter) => filter.usesUserData);
        });
      case JellyfinLibraryChanged():
        _removeDashboardItems(event.removedIds);
        final loadedIds = _dashboardItems().map((item) => item.id).toSet();
        for (final id in event.updatedIds.intersection(loadedIds)) {
          unawaited(_fetchChangedItem(id));
        }
        if (event.addedIds.isNotEmpty) {
          if (state.loadedSections.contains(DashboardSorting.recentlyAdded)) {
            unawaited(ref.read(viewsProvider.notifier).fetchRecentlyAdded(libraryIds: event.libraryIds));
          }
          final libraryIds = {...event.libraryIds, ...event.folderIds};
          unawaited(refreshDashboardFilters((filter) => filter.includesLibrary(libraryIds)));
        }
      case JellyfinWebSocketReconnected():
        unawaited(refreshLoadedSections());
    }
  }

  List<ItemBaseModel> _dashboardItems() => [
    ...state.resumeVideo,
    ...state.resumeAudio,
    ...state.resumeBooks,
    ...state.activePrograms,
    ...state.nextUp,
    ...state.dashboardFilters.expand((filter) => filter.items),
    ...state.recommendations.expand((row) => row.posters),
    ...state.popular,
    ...state.genreRows.expand((row) => row.posters),
    ...state.topRated,
    ...ref.read(viewsProvider).dashboardViews.expand((view) => view.recentlyAdded),
  ];

  void _updateDashboardItems(ItemBaseModel Function(ItemBaseModel) update) {
    List<ItemBaseModel> updateList(List<ItemBaseModel> items) => items.map(update).toList();
    List<RecommendedModel> updateRows(List<RecommendedModel> rows) =>
        rows.map((row) => row.copyWith(posters: updateList(row.posters))).toList();

    state = state.copyWith(
      resumeVideo: updateList(state.resumeVideo),
      resumeAudio: updateList(state.resumeAudio),
      resumeBooks: updateList(state.resumeBooks),
      activePrograms: updateList(state.activePrograms),
      nextUp: updateList(state.nextUp),
      dashboardFilters: state.dashboardFilters
          .map((filter) => DashboardFilterModel(filter: filter.filter, items: updateList(filter.items)))
          .toList(),
      recommendations: updateRows(state.recommendations),
      popular: updateList(state.popular),
      genreRows: updateRows(state.genreRows),
      topRated: updateList(state.topRated),
    );
    ref.read(viewsProvider.notifier).updateRecentlyAddedItems(update);
  }

  void _removeDashboardItems(Set<String> ids) {
    if (ids.isEmpty) return;
    requests.invalidate(ids);
    List<ItemBaseModel> removeFrom(List<ItemBaseModel> items) => withoutIds(items, ids, (item) => item.id);
    List<RecommendedModel> removeFromRows(List<RecommendedModel> rows) =>
        rows.map((row) => row.copyWith(posters: removeFrom(row.posters))).toList();

    state = state.copyWith(
      resumeVideo: removeFrom(state.resumeVideo),
      resumeAudio: removeFrom(state.resumeAudio),
      resumeBooks: removeFrom(state.resumeBooks),
      activePrograms: removeFrom(state.activePrograms),
      nextUp: removeFrom(state.nextUp),
      dashboardFilters: state.dashboardFilters
          .map((filter) => DashboardFilterModel(filter: filter.filter, items: removeFrom(filter.items)))
          .toList(),
      recommendations: removeFromRows(state.recommendations),
      popular: removeFrom(state.popular),
      genreRows: removeFromRows(state.genreRows),
      topRated: removeFrom(state.topRated),
    );
    ref.read(viewsProvider.notifier).removeRecentlyAddedItems(ids);
  }

  Future<void> refreshItem(String id) async {
    await Future.wait([
      if (_dashboardItems().any((item) => item.id == id)) _fetchChangedItem(id),
      refreshNextUpAndResume(),
    ]);
  }

  Future<void> refreshNextUpAndResume() async {
    if (state.loading || !state.loadedSections.contains(DashboardSorting.nextUp)) return;
    try {
      await _fetchNextUpAndResume();
    } catch (_) {}
  }

  Future<void> _fetchChangedItem(String id) async {
    final item = await requests.fetchItem(ref, id);
    if (item != null) _updateDashboardItems((current) => current.id == id ? item : current);
  }

  Future<void> refreshLoadedSections() async {
    if (state.loading) return;
    final sections = state.loadedSections;
    try {
      await Future.wait([
        if (sections.contains(DashboardSorting.liveTV)) _fetchLiveTV(),
        if (sections.contains(DashboardSorting.nextUp)) _fetchNextUpAndResume(),
        if (sections.contains(DashboardSorting.recentlyAdded)) ref.read(viewsProvider.notifier).fetchRecentlyAdded(),
        if (sections.contains(DashboardSorting.filters)) fetchDashboardFilters(),
      ]);
    } catch (_) {}
  }

  Future<void> refreshDashboard() async {
    if (state.loading) {
      _refreshRequested = true;
      return;
    }
    state = state.copyWith(clearError: true);
    ref.invalidate(jellybotCanAddProvider);

    final error = await runGuarded(() async {
      final dashboardSorting =
          ref.read(userProvider.select((value) => value?.userSettings?.dashboardSorting)) ??
          DashboardSorting.defaultSorting;

      // Load sections in the order they're shown, hidden sections last. Next-up/resume always comes first: the banner
      // shows it and the recommendations need the latest episode from it, even when its row is hidden.
      final sections = {
        DashboardSorting.nextUp,
        ...dashboardSorting.entries.where((e) => e.value).map((e) => e.key),
        ...DashboardSorting.values,
      };

      // Kick off views, filler-mask prefs, nextUp/resume, and every view-independent section at T=0
      // so the first row resolves in 1 RTT instead of waiting on fetchViews() first.
      final hadViews = ref.read(viewsProvider).dashboardViews.isNotEmpty;
      final viewsFuture = ref.read(viewsProvider.notifier).fetchViews();
      unawaited(ref.read(hiddenFillerSeriesProvider.future).catchError((Object _) => null));

      final futures = <DashboardSorting, Future<void>>{};
      final discoveryResults = <DashboardSorting, Future<bool>>{};
      final pendingExtraFutures = <Future<void>>[];

      bool needsDiscovery(DashboardSorting section) =>
          !state.loadedSections.contains(section) || _failedDiscoverySections.contains(section);

      // Next-up & resume video start immediately at T=0; if views were cold and turn out to contain
      // music/books libraries, their resume rows load right after views resolve without delaying first paint.
      final nextUpFuture = _fetchNextUpAndResume(
        viewsFuture: hadViews ? null : viewsFuture,
        onExtraResume: (future) => pendingExtraFutures.add(future..ignore()),
      );
      futures[DashboardSorting.nextUp] = nextUpFuture;

      // Pre-start movie recommendations alongside views when enabled (does not depend on nextUp).
      // Captured into a safe record so a failure before nextUpFuture finishes never leaks an unhandled error.
      Future<({List<RecommendedModel>? rows, Object? error, StackTrace? stack})> captureMovieRecs() async {
        try {
          if (!hadViews) await viewsFuture;
          if (!_viewTypes.contains(CollectionType.movies)) {
            return (rows: const <RecommendedModel>[], error: null, stack: null);
          }
          final rows = await fetchMovieRecommendations(api, ref, categoryLimit: 2, itemLimit: _limit);
          return (rows: rows, error: null, stack: null);
        } catch (e, s) {
          return (rows: null, error: e, stack: s);
        }
      }

      final Future<({List<RecommendedModel>? rows, Object? error, StackTrace? stack})>? earlyMovieRecsFuture =
          sections.contains(DashboardSorting.recommendations) && needsDiscovery(DashboardSorting.recommendations)
          ? captureMovieRecs()
          : null;

      for (final section in sections) {
        if (section == DashboardSorting.nextUp) continue;
        if (_discoverySections.contains(section)) {
          if (!needsDiscovery(section)) continue;
          if (section == DashboardSorting.recommendations) {
            discoveryResults[section] = Future.wait<void>([
              nextUpFuture,
              if (!hadViews) viewsFuture,
            ]).then((_) => _loadDiscoverySection(section, prestartedMovieRecs: earlyMovieRecsFuture));
          } else {
            discoveryResults[section] = _loadDiscoverySection(section);
          }
          continue;
        }
        switch (section) {
          case DashboardSorting.liveTV:
            futures[section] = hadViews ? _fetchLiveTV() : viewsFuture.then((_) => _fetchLiveTV());
          case DashboardSorting.recentlyAdded:
            // Books take more requests: the sections after this one don't wait for them.
            Future<void> fetchRecents() =>
                ref.read(viewsProvider.notifier).fetchRecentlyAdded(onBooks: pendingExtraFutures.add);
            futures[section] = hadViews ? fetchRecents() : viewsFuture.then((_) => fetchRecents());
          case DashboardSorting.filters:
            futures[section] = fetchDashboardFilters();
          case DashboardSorting.letterboxdTop250 ||
              DashboardSorting.imdbTop250 ||
              DashboardSorting.tmdbTrendingWeek ||
              DashboardSorting.netflixFr ||
              DashboardSorting.primeVideoFr ||
              DashboardSorting.disneyPlusFr:
            ref.invalidate(externalListProvider(section));
          default:
            break;
        }
      }
      // One failing before its turn below must not surface as an uncaught error; awaiting it still throws.
      for (final future in [...futures.values, ...discoveryResults.values]) {
        future.ignore();
      }

      for (final section in sections) {
        if (_discoverySections.contains(section)) {
          final future = discoveryResults[section];
          if (future != null) {
            if (await future) {
              _failedDiscoverySections.remove(section);
            } else {
              _failedDiscoverySections.add(section);
            }
            // Loaded even when it failed (empty row): the Accueil shows rows up to the first unloaded one.
            state = state.copyWith(loadedSections: {...state.loadedSections, section});
          }
          continue;
        }
        final future = futures[section];
        if (future != null) {
          await future;
        }
        state = state.copyWith(loadedSections: {...state.loadedSections, section});
      }

      await viewsFuture;
      if (pendingExtraFutures.isNotEmpty) {
        await Future.wait(pendingExtraFutures);
      }
    }, setLoading: (loading) => state = state.copyWith(loading: loading));

    if (error != null) {
      log('Dashboard refresh failed', error: error);
      state = state.copyWith(error: error);
    }

    if (_refreshRequested) {
      _refreshRequested = false;
      await refreshDashboard();
    }
  }

  List<CollectionType?> get _viewTypes => ref
      .read(viewsProvider.select((value) => value.dashboardViews))
      .map((e) => e.collectionType)
      // The books have a page of their own.
      .where((type) => type != CollectionType.books || !ref.read(homeSettingsProvider).booksPage)
      .toSet()
      .toList();

  static const _limit = 16;

  static final _imagesToFetch = {
    ImageType.logo,
    ImageType.thumb,
    ImageType.primary,
    ImageType.backdrop,
    ImageType.banner,
  }.toList();

  static final _fieldsToFetch = {
    ItemFields.parentid,
    ItemFields.mediastreams,
    ItemFields.mediasources,
    ItemFields.candelete,
    ItemFields.candownload,
    ItemFields.primaryimageaspectratio,
    ItemFields.overview,
    ItemFields.airtime,
  }.toList();

  Future<void> refreshLiveTV() async {
    if (state.loading || !state.loadedSections.contains(DashboardSorting.liveTV)) return;
    try {
      await _fetchLiveTV();
    } catch (_) {}
  }

  Future<void> _fetchLiveTV() async {
    if (!_viewTypes.containsAny([CollectionType.livetv])) {
      state = state.copyWith(activePrograms: []);
      return;
    }

    List<ChannelModel> channels =
        (await api.liveTvChannelsGet(
          limit: _limit,
        )).body?.items?.map((e) => ChannelModel.fromBaseDto(e, ref)).toList() ??
        [];

    if (channels.isNotEmpty) {
      final programsByChannel = await ref.read(liveTvProvider.notifier).fetchProgramsForChannels(channels);
      channels = [
        for (final channel in channels) channel.copyChannelWith(programs: programsByChannel[channel.id] ?? const []),
      ];
    }

    state = state.copyWith(activePrograms: channels);
  }

  Future<List<ItemBaseModel>?> _fetchResume(MediaType mediaType) async {
    final response = await api.usersUserIdItemsResumeGet(
      enableImageTypes: _imagesToFetch,
      fields: [..._fieldsToFetch, if (mediaType == MediaType.book) ItemFields.path],
      mediaTypes: [mediaType],
      enableTotalRecordCount: false,
      limit: _limit,
    );
    return response.body?.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList();
  }

  Future<void> _fetchNextUpAndResume({Future<Object?>? viewsFuture, void Function(Future<void>)? onExtraResume}) async {
    final revision = requests.start(DashboardSorting.nextUp);

    if (viewsFuture == null) {
      final viewTypes = _viewTypes;

      // Fetched together (resume + nextUp in parallel) and applied in one update.
      final (resumeVideo, resumeAudio, resumeBooks, nextResponse) = await (
        viewTypes.containsAny([CollectionType.movies, CollectionType.tvshows])
            ? _fetchResume(MediaType.video)
            : Future<List<ItemBaseModel>?>.value(null),
        viewTypes.contains(CollectionType.music)
            ? _fetchResume(MediaType.audio)
            : Future<List<ItemBaseModel>?>.value(null),
        viewTypes.contains(CollectionType.books)
            ? _fetchResume(MediaType.book)
            : Future<List<ItemBaseModel>?>.value(null),
        api.showsNextUpGet(
          nextUpDateCutoff: DateTime.now().subtract(
            ref.read(clientSettingsProvider.select((value) => value.nextUpDateCutoff ?? const Duration(days: 28))),
          ),
          fields: _fieldsToFetch,
          enableImageTypes: _imagesToFetch,
          imageTypeLimit: 1,
          limit: _limit,
        ),
      ).wait;

      final next = await skipHiddenNextUp(
        ref,
        nextResponse.body?.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? [],
      );

      if (!requests.isLatest(DashboardSorting.nextUp, revision)) return;

      state = state.copyWith(
        resumeVideo: resumeVideo,
        resumeAudio: resumeAudio,
        resumeBooks: resumeBooks,
        nextUp: next,
      );
      return;
    }

    // Cold start: fire resumeVideo and nextUp at T=0 alongside viewsFuture (1 RTT to first row).
    final resumeVideoFuture = _fetchResume(MediaType.video);
    final nextResponseFuture = api.showsNextUpGet(
      nextUpDateCutoff: DateTime.now().subtract(
        ref.read(clientSettingsProvider.select((value) => value.nextUpDateCutoff ?? const Duration(days: 28))),
      ),
      fields: _fieldsToFetch,
      enableImageTypes: _imagesToFetch,
      imageTypeLimit: 1,
      limit: _limit,
    );

    final (resumeVideoRaw, nextResponse, _) = await (resumeVideoFuture, nextResponseFuture, viewsFuture).wait;

    final viewTypes = _viewTypes;
    final resumeVideo = viewTypes.containsAny([CollectionType.movies, CollectionType.tvshows]) ? resumeVideoRaw : null;
    final next = await skipHiddenNextUp(
      ref,
      nextResponse.body?.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? [],
    );

    if (!requests.isLatest(DashboardSorting.nextUp, revision)) return;

    state = state.copyWith(resumeVideo: resumeVideo, nextUp: next);

    final needsAudio = viewTypes.contains(CollectionType.music);
    final needsBooks = viewTypes.contains(CollectionType.books);
    if (needsAudio || needsBooks) {
      final extraFuture = () async {
        final (resumeAudio, resumeBooks) = await (
          needsAudio ? _fetchResume(MediaType.audio) : Future<List<ItemBaseModel>?>.value(null),
          needsBooks ? _fetchResume(MediaType.book) : Future<List<ItemBaseModel>?>.value(null),
        ).wait;
        if (!requests.isLatest(DashboardSorting.nextUp, revision)) return;
        state = state.copyWith(resumeAudio: resumeAudio, resumeBooks: resumeBooks);
      }();
      if (onExtraResume != null) {
        onExtraResume(extraFuture);
      } else {
        await extraFuture;
      }
    }
  }

  /// Loads one discovery row in isolation: a failure is logged and leaves that row empty, without flagging the
  /// dashboard as failed or stopping the sections after it. Returns false on failure.
  Future<bool> _loadDiscoverySection(
    DashboardSorting section, {
    Future<({List<RecommendedModel>? rows, Object? error, StackTrace? stack})>? prestartedMovieRecs,
  }) async {
    try {
      switch (section) {
        case DashboardSorting.recommendations:
          await _fetchRecommendations(prestartedMovieRecs: prestartedMovieRecs);
        case DashboardSorting.popular:
          await _fetchPopular();
        case DashboardSorting.genres:
          await _fetchGenreRows();
        case DashboardSorting.topRated:
          await _fetchTopRated();
        default:
          break;
      }
      return true;
    } catch (e, stack) {
      log('Dashboard section ${section.name} failed', error: e, stackTrace: stack);
      state = switch (section) {
        DashboardSorting.recommendations => state.copyWith(recommendations: []),
        DashboardSorting.popular => state.copyWith(popular: [], popularViewers: {}),
        DashboardSorting.genres => state.copyWith(genreRows: []),
        DashboardSorting.topRated => state.copyWith(topRated: []),
        _ => state,
      };
      return false;
    }
  }

  /// Up to two "because you watched" rows: movies similar to recently played (`/Movies/Recommendations`) and
  /// titles similar to the series of the latest resume/next-up episode.
  Future<void> _fetchRecommendations({
    Future<({List<RecommendedModel>? rows, Object? error, StackTrace? stack})>? prestartedMovieRecs,
  }) async {
    final lastEpisode = [...state.resumeVideo, ...state.nextUp].whereType<EpisodeModel>().firstOrNull;
    final seriesId = lastEpisode?.parentId;
    final Future<List<RecommendedModel>> movieRowsFuture = prestartedMovieRecs != null
        ? prestartedMovieRecs.then((captured) {
            if (captured.error != null) {
              Error.throwWithStackTrace(captured.error!, captured.stack ?? StackTrace.current);
            }
            return captured.rows ?? const <RecommendedModel>[];
          })
        : (_viewTypes.contains(CollectionType.movies)
              ? fetchMovieRecommendations(api, ref, categoryLimit: 2, itemLimit: _limit)
              : Future.value(<RecommendedModel>[]));
    final (movieRows, similar) = await (
      movieRowsFuture,
      seriesId != null ? api.itemsItemIdSimilarGet(itemId: seriesId, limit: _limit) : Future.value(null),
    ).wait;

    final similarMovies = movieRows
        .where((row) => row.type == RecommendationType.similartorecentlyplayed && row.posters.isNotEmpty)
        .toList();
    final similarPosters = similar?.body?.items?.map((e) => ItemBaseModel.fromBaseDto(e, ref)).toList() ?? [];
    final seriesRow = similarPosters.isEmpty
        ? null
        : RecommendedModel(
            name: Other(lastEpisode?.seriesName ?? ''),
            posters: similarPosters,
            type: RecommendationType.similartorecentlyplayed,
          );

    state = state.copyWith(
      recommendations: [...similarMovies.take(1), ?seriesRow, ...similarMovies.skip(1)].take(2).toList(),
    );
  }

  /// JellyBot's most watched titles over 30 days, resolved through Jellyfin with the viewer's own session so items
  /// they cannot see drop out. A refused request (401, 404, not configured) leaves the row empty.
  Future<void> _fetchPopular() async {
    state = state.copyWith(popular: [], popularViewers: {});
    // Right after the first sign-in on a server, its answer is on its way.
    await ref.read(currentJellybotProvider.notifier).settled;
    final account = ref.read(userProvider);
    if (account == null || !ref.read(hasJellybotProvider)) {
      return;
    }
    final response = await ref
        .read(jellybotApiProvider)
        .apiDiscoverPopularGet(xJellyfinToken: account.credentials.token, days: 30, limit: 20);
    final titles = response.isSuccessful ? response.body ?? <TopTitleDto>[] : <TopTitleDto>[];
    final ids = titles.map((title) => title.itemId).nonNulls.toList();
    if (ids.isEmpty) {
      return;
    }
    final items = await api.itemsGet(
      ids: ids,
      fields: _fieldsToFetch,
      enableImageTypes: _imagesToFetch,
      imageTypeLimit: 1,
      enableTotalRecordCount: false,
    );
    final byId = {for (final item in items.body?.items ?? <ItemBaseModel>[]) item.id: item};
    state = state.copyWith(
      popular: ids.map((id) => byId[id]).nonNulls.toList(),
      popularViewers: {
        for (final title in titles)
          if (title.itemId != null) title.itemId!: title.viewers ?? 0,
      },
    );
  }

  /// Rows for a few genres from the last 50 played items, rotating per app opening.
  Future<void> _fetchGenreRows() async {
    final played = await api.itemsGet(
      isPlayed: true,
      sortBy: [ItemSortBy.dateplayed],
      sortOrder: [SortOrder.descending],
      includeItemTypes: [BaseItemKind.movie, BaseItemKind.series, BaseItemKind.episode],
      recursive: true,
      limit: 50,
      fields: [ItemFields.genres],
      enableTotalRecordCount: false,
    );
    final counts = <String, int>{};
    for (final genre in (played.body?.items ?? []).expand((item) => item.overview.genres)) {
      counts[genre] = (counts[genre] ?? 0) + 1;
    }
    final rows = await Future.wait(
      pickGenres(counts, count: 3, seed: _genreSeed).map(
        (genre) => fetchGenreRow(
          api,
          name: genre,
          includeItemTypes: [BaseItemKind.movie, BaseItemKind.series],
          limit: _limit,
          isPlayed: false,
        ),
      ),
    );
    state = state.copyWith(genreRows: rows.nonNulls.toList());
  }

  Future<void> _fetchTopRated() async {
    final response = await api.itemsGet(
      sortBy: [ItemSortBy.communityrating],
      sortOrder: [SortOrder.descending],
      isPlayed: false,
      includeItemTypes: [BaseItemKind.movie, BaseItemKind.series],
      recursive: true,
      limit: _limit,
      fields: _fieldsToFetch,
      enableImageTypes: _imagesToFetch,
      imageTypeLimit: 1,
      enableTotalRecordCount: false,
    );
    state = state.copyWith(topRated: response.body?.items ?? []);
  }

  void clear() {
    _userDataTimer?.cancel();
    requests.clear();
    _failedDiscoverySections.clear();
    state = HomeModel();
  }

  @override
  void dispose() {
    _userDataTimer?.cancel();
    super.dispose();
  }
}
