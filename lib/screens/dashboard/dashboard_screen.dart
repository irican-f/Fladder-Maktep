import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/collection_types.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/library_filters_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/media_playback_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart' show serverUnreachableProvider;
import 'package:fladder/providers/dashboard_mode_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/library_filters_provider.dart';
import 'package:fladder/providers/music_dashboard_provider.dart';
import 'package:fladder/providers/recent_books_provider.dart';
import 'package:fladder/providers/server_return_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/dashboard/dashboard_states.dart';
import 'package:fladder/screens/dashboard/external_list_row.dart';
import 'package:fladder/screens/dashboard/home_banner_widget.dart';
import 'package:fladder/screens/dashboard/music_dashboard_screen.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/screens/notifications/notification_inbox_page.dart';
import 'package:fladder/screens/shared/media/poster_row.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/nested_sliver_appbar.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/focus_helper.dart';
import 'package:fladder/util/home_rows.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/sliver_list_padding.dart';
import 'package:fladder/widgets/navigation_scaffold/components/background_image.dart';
import 'package:fladder/widgets/shared/keep_alive.dart';
import 'package:fladder/widgets/shared/pinch_poster_zoom.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';
import 'package:fladder/widgets/shared/server_address.dart';

@RoutePage()
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  late final Timer _refreshTimer;
  late final AppLifecycleListener _lifecycleListener;
  bool _visible = true;
  final GlobalKey<RefreshIndicatorState> _refreshIndicatorKey = GlobalKey<RefreshIndicatorState>();

  final selectedPoster = ValueNotifier<ItemBaseModel?>(null);

  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(onResume: _refreshOnReturn);
    ref.listenManual(serverReturnProvider, (_, _) {});
    ref.listenManual(serverUnreachableProvider, (wasLost, isLost) {
      if (wasLost == true && !isLost && ref.read(userProvider) != null) {
        askPluginAgain(ProviderScope.containerOf(context, listen: false));
        ref.read(musicDashboardModeProvider) ? _refresh() : _refreshHome();
      }
    });
    _refreshTimer = Timer.periodic(const Duration(minutes: 2), (timer) {
      if (!_canRefresh) return;
      if (!ref.read(jellyfinWebSocketConnectedProvider)) {
        _refresh();
      } else if (!ref.read(musicDashboardModeProvider)) {
        ref.read(dashboardProvider.notifier).refreshLiveTV();
      }
    });
  }

  void _refresh() {
    ref.read(musicDashboardModeProvider)
        ? ref.read(musicDashboardProvider.notifier).fetchMusicHome(silent: true)
        : ref.read(dashboardProvider.notifier).refreshLoadedSections();
  }

  void _refreshOnReturn() {
    if (_canRefresh) _refresh();
  }

  bool get _canRefresh {
    final appInForeground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    final videoFullScreen = ref.read(mediaPlaybackProvider).state == VideoPlayerState.fullScreen;
    return _visible && appInForeground && !videoFullScreen;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = context.watchRouter.topRoute.name == DashboardRoute.name;
    final entered = visible && !_visible;
    _visible = visible;
    if (entered) Future.microtask(_refreshOnReturn);
  }

  @override
  void dispose() {
    _refreshTimer.cancel();
    _lifecycleListener.dispose();
    selectedPoster.dispose();
    super.dispose();
  }

  Future<void> _refreshHome() async {
    if (!mounted) return;
    _refreshing = true;
    try {
      await ref.read(userProvider.notifier).updateInformation();
      if (!mounted) return;
      await ref.read(dashboardProvider.notifier).refreshDashboard();
    } finally {
      _refreshing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(musicDashboardModeProvider)) {
      return const MusicDashboardScreen();
    }

    ref.listen(libraryFiltersByKeyProvider(FilterSortKey.dashboard), (previous, next) {
      if (_refreshing || const ListEquality<LibraryFiltersModel>().equals(previous, next)) return;
      ref.read(dashboardProvider.notifier).fetchDashboardFilters();
    });

    // The rows change after something was played, and the item that had the focus can be gone.
    ref.listen(dashboardProvider, (_, _) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted &&
            _visible &&
            (ModalRoute.isCurrentOf(context) ?? true) &&
            AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
          focusSomethingVisible(context);
        }
      });
    });

    final padding = AdaptiveLayout.adaptivePadding(context);
    final l10n = context.localized;
    final bannerType = ref.watch(homeSettingsProvider.select((value) => value.homeBanner));
    final dashboardData = ref.watch(dashboardProvider);
    final views = ref.watch(viewsProvider);
    final newBooks = ref.watch(newBooksBySeriesProvider);
    final booksPage = ref.watch(showsBooksPageProvider);
    final homeBanner = bannerType != HomeBanner.hide;
    final tvChannels = dashboardData.activePrograms;

    final dashboardSorting =
        ref.watch(userProvider.select((value) => value?.userSettings?.dashboardSorting)) ??
        DashboardSorting.defaultSorting;

    final allResume = byLastPlayed([
      ...dashboardData.resumeVideo,
      ...dashboardData.resumeAudio,
      if (!booksPage) ...dashboardData.resumeBooks,
    ], (item) => item.userData.lastPlayed);

    // The banner holds the "Reprendre" items, or the "À suivre" ones when nothing is in progress; without a banner
    // they get rows of their own. "À suivre" skips whatever the banner shows.
    final banner = homeBanner ? bannerItems(allResume, dashboardData.nextUp) : <ItemBaseModel>[];
    final showsBanner = banner.isNotEmpty;
    final upNext = withoutIds(dashboardData.nextUp, {
      for (final item in showsBanner ? banner : allResume) item.id,
    }, (item) => item.id);

    // The user's order (dashboardSorting's key order); a row shows once it and every visible row above it has loaded.
    // The banner stays on top wherever "nextUp" sits; its Reprendre / À suivre rows follow "nextUp"'s place.
    final loadedSections = dashboardData.loadedSections;
    final visibleSections = homeBanner && !loadedSections.contains(DashboardSorting.nextUp)
        ? <DashboardSorting>[]
        : dashboardSorting.entries
              .where((entry) => entry.value)
              .map((entry) => entry.key)
              .takeWhile(loadedSections.contains)
              .toList();

    final useTVExpandedLayout = ref.watch(clientSettingsProvider.select((value) => value.useTVExpandedLayout));
    final viewSize = AdaptiveLayout.viewSizeOf(context);

    PosterRow row(
      String label,
      List<ItemBaseModel> posters, {
      String? subtext,
      double? aspectRatio,
      bool inBooksLibrary = false,
      Function()? onLabelClick,
      String? Function(int index)? posterSubtitle,
    }) => PosterRow(
      tvMode: useTVExpandedLayout,
      contentPadding: padding,
      label: label,
      subtext: subtext,
      collectionAspectRatio: aspectRatio,
      inBooksLibrary: inBooksLibrary,
      onLabelClick: onLabelClick,
      posterSubtitle: posterSubtitle,
      posters: posters,
    );

    final rows = <Widget>[
      for (final section in visibleSections)
        ...switch (section) {
          DashboardSorting.nextUp => [
            if (!showsBanner && allResume.isNotEmpty) row(l10n.resumeSection, allResume),
            if (upNext.isNotEmpty) row(l10n.upNext, upNext),
          ],
          DashboardSorting.recommendations => [
            for (final recommendation in dashboardData.recommendations)
              if (recommendation.posters.isNotEmpty)
                row(l10n.becauseYouWatched(recommendation.name.label(l10n)), recommendation.posters),
          ],
          DashboardSorting.popular => [
            if (dashboardData.popular.isNotEmpty)
              row(
                l10n.dashboardPopular,
                dashboardData.popular,
                posterSubtitle: (index) {
                  final viewers = dashboardData.popularViewers[dashboardData.popular[index].id] ?? 0;
                  return viewers > 0 ? '${index + 1} · ${l10n.viewersCount(viewers)}' : null;
                },
              ),
          ],
          DashboardSorting.recentlyAdded => [
            ...views.dashboardViews
                .where((view) => view.recentlyAdded.isNotEmpty && view.collectionType != CollectionType.livetv)
                .where((view) => !booksPage || view.collectionType != CollectionType.books)
                .map(
                  (view) => row(
                    // On a phone the end of the title is cut: the library's name comes first.
                    viewSize == ViewSize.phone ? l10n.recentlyAddedInShort(view.name) : l10n.recentlyAddedIn(view.name),
                    view.recentlyAdded,
                    aspectRatio: view.collectionType.aspectRatio,
                    inBooksLibrary: view.collectionType == CollectionType.books,
                    posterSubtitle: view.collectionType == CollectionType.books
                        ? (index) => newBooks[view.recentlyAdded[index].id]?.text(l10n)
                        : null,
                    onLabelClick: () => context.router.push(
                      view.collectionType == CollectionType.books
                          // The library as it always opens: its series, not every file.
                          ? LibrarySearchRoute(parentId: [view.id])
                          : LibrarySearchRoute(
                              parentId: [view.id],
                              types: switch (view.collectionType) {
                                CollectionType.tvshows => {FladderItemType.episode: true},
                                _ => {},
                              },
                              sortingOptions: switch (view.collectionType) {
                                CollectionType.boxsets ||
                                CollectionType.folders ||
                                CollectionType.music => SortingOptions.dateLastContentAdded,
                                _ => SortingOptions.dateAdded,
                              },
                              sortOrder: SortingOrder.descending,
                              recursive: true,
                            ),
                    ),
                  ),
                ),
          ],
          DashboardSorting.genres => [
            for (final genre in dashboardData.genreRows)
              if (genre.posters.isNotEmpty) row(genre.name.label(l10n), genre.posters, subtext: l10n.dashboardGenres),
          ],
          DashboardSorting.topRated => [
            if (dashboardData.topRated.isNotEmpty) row(l10n.dashboardTopRated, dashboardData.topRated),
          ],
          DashboardSorting.filters => [
            ...dashboardData.dashboardFilters
                .where((dashboardFilter) => dashboardFilter.items.isNotEmpty)
                .map(
                  (dashboardFilter) => row(
                    dashboardFilter.filter.name,
                    dashboardFilter.items,
                    onLabelClick: () => dashboardFilter.filter.navigateTo(context),
                  ),
                ),
          ],
          DashboardSorting.liveTV => [
            if (tvChannels.isNotEmpty)
              row(
                l10n.activeTvChannels,
                tvChannels,
                aspectRatio: 0.55,
                onLabelClick: () => LiveTvRoute().navigate(context),
              ),
          ],
          DashboardSorting.letterboxdTop250 ||
          DashboardSorting.imdbTop250 ||
          DashboardSorting.tmdbTrendingWeek ||
          DashboardSorting.netflixFr ||
          DashboardSorting.primeVideoFr ||
          DashboardSorting.disneyPlusFr => [ExternalListRow(section: section, contentPadding: padding)],
        },
    ];

    final hasContent = showsBanner || rows.isNotEmpty;
    final serverUnreachable = ref.watch(serverUnreachableProvider);
    final account = serverUnreachable ? ref.watch(userProvider) : null;
    final firstLoad = dashboardData.loadedSections.isEmpty && dashboardData.error == null;
    final dPad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;

    return NestedScaffold(
      background: ValueListenableBuilder<ItemBaseModel?>(
        valueListenable: selectedPoster,
        builder: (_, value, _) {
          return BackgroundImage(
            images: (value != null ? [value] : [...allResume, ...dashboardData.nextUp])
                .map((e) => e.images)
                .nonNulls
                .toList(),
          );
        },
      ),
      body: PullToRefresh(
        refreshKey: _refreshIndicatorKey,
        contextRefresh: false,
        displacement: 80 + MediaQuery.viewPaddingOf(context).top,
        onRefresh: () async => await _refreshHome(),
        child: (context) => PinchPosterZoom(
          scaleDifference: (difference) => ref.read(clientSettingsProvider.notifier).addPosterSize(difference),
          child: CustomScrollView(
            controller: AdaptiveLayout.scrollOf(context, HomeTabs.dashboard),
            physics: const AlwaysScrollableScrollPhysics(),
            // A remote moves focus only to rows that exist: keep the next ones ready for a held-down key.
            scrollCacheExtent: dPad ? const ScrollCacheExtent.viewport(1.5) : null,
            slivers: [
              if (bannerType != HomeBanner.detailedBanner) const DefaultSliverTopBadding(),
              if (viewSize == ViewSize.phone) NestedSliverAppBar(route: LibrarySearchRoute(), parent: context),
              SliverToBoxAdapter(
                child: MessageBanner(
                  padding: padding.copyWith(
                    top: bannerType == HomeBanner.detailedBanner ? MediaQuery.paddingOf(context).top + 8 : 0,
                    bottom: 16,
                  ),
                ),
              ),
              if (serverUnreachable && account != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: padding.copyWith(top: 0, bottom: 16),
                    child: ServerUnreachableNotice(account: account),
                  ),
                ),
              if (showsBanner)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: AdaptiveLayout.adaptivePadding(context, horizontalPadding: 0),
                    child: HomeBannerWidget(posters: banner, onSelect: (poster) => selectedPoster.value = poster),
                  ),
                ),
              if (!hasContent)
                if (dashboardData.loading || firstLoad)
                  DashboardSkeletonSliver(padding: padding)
                else if (dashboardData.error != null)
                  DashboardMessageSliver(
                    text: l10n.serverUnreachable,
                    actions: [
                      FilledButton(
                        autofocus: dPad,
                        onPressed: () => ref.read(dashboardProvider.notifier).refreshDashboard(),
                        child: Text(l10n.retry),
                      ),
                    ],
                  )
                else
                  DashboardMessageSliver(
                    text: l10n.nothingInProgress,
                    actions: [
                      for (final (index, view) in views.views.indexed)
                        FilledButton.tonal(
                          autofocus: dPad && index == 0,
                          onPressed: () => view.navigateToView(context),
                          child: Text(view.name),
                        ),
                    ],
                  ),
              if (rows.isNotEmpty)
                SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) => KeepAliveChild(
                    Padding(
                      padding: EdgeInsets.only(bottom: index < rows.length - 1 ? 16 : 0),
                      child: FocusProvider(autoFocus: !showsBanner && index == 0, child: rows[index]),
                    ),
                  ),
                ),
              const DefaultSliverBottomPadding(),
            ],
          ),
        ),
      ),
    );
  }
}
