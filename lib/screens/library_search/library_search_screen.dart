import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/boxset_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/playlist_model.dart';
import 'package:fladder/models/library_filter_model.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/library_search/library_search_status.dart';
import 'package:fladder/models/settings/client_settings_model.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/collections/add_to_collection.dart';
import 'package:fladder/screens/library_search/widgets/book_type_chips.dart';
import 'package:fladder/screens/library_search/widgets/library_control_strip.dart';
import 'package:fladder/screens/library_search/widgets/library_play_options_.dart';
import 'package:fladder/screens/library_search/widgets/library_saved_filters.dart';
import 'package:fladder/screens/library_search/widgets/library_search_states.dart';
import 'package:fladder/screens/library_search/widgets/library_views.dart';
import 'package:fladder/screens/library_search/widgets/suggestion_search_bar.dart';
import 'package:fladder/screens/playlists/add_to_playlists.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/screens/shared/animated_fade_size.dart';
import 'package:fladder/screens/shared/media/poster_row.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/debouncer.dart';
import 'package:fladder/util/item_base_model/item_base_model_extensions.dart';
import 'package:fladder/util/list_padding.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/map_bool_helper.dart';
import 'package:fladder/util/position_provider.dart';
import 'package:fladder/util/refresh_state.dart';
import 'package:fladder/util/router_extension.dart';
import 'package:fladder/widgets/navigation_scaffold/components/background_image.dart';
import 'package:fladder/widgets/navigation_scaffold/components/settings_user_icon.dart';
import 'package:fladder/widgets/shared/fladder_scrollbar.dart';
import 'package:fladder/widgets/shared/hide_on_scroll.dart';
import 'package:fladder/widgets/shared/item_actions.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';
import 'package:fladder/widgets/shared/pinch_poster_zoom.dart';
import 'package:fladder/widgets/shared/poster_size_slider.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';
import 'package:fladder/widgets/shared/scroll_position.dart';

@RoutePage()
class LibrarySearchScreen extends ConsumerStatefulWidget {
  final String? query;
  final List<String>? parentId;
  final bool? favourites;
  final SortingOrder? sortOrder;
  final SortingOptions? sortingOptions;
  final Map<FladderItemType, bool>? types;
  final Map<String, bool>? genres;
  final Map<Studio, bool>? studios;
  final Map<ItemFilter, bool>? itemFilters;
  final Map<String, bool>? tags;
  final Map<int, bool>? years;
  final bool? recursive;
  final bool? isDefault;
  const LibrarySearchScreen({
    @QueryParam("query") this.query,
    @QueryParam("parentId") this.parentId,
    @QueryParam("favourites") this.favourites,
    @QueryParam("sortOrder") this.sortOrder,
    @QueryParam("sortOptions") this.sortingOptions,
    @QueryParam("itemTypes") this.types,
    @QueryParam("genres") this.genres,
    @QueryParam("studios") this.studios,
    @QueryParam("itemFilters") this.itemFilters,
    @QueryParam("tags") this.tags,
    @QueryParam("years") this.years,
    @QueryParam("recursive") this.recursive,
    @QueryParam("isDefault") this.isDefault,
    super.key,
  });

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends ConsumerState<LibrarySearchScreen> {
  final Debouncer debouncer = Debouncer(const Duration(seconds: 1));
  final GlobalKey<RefreshIndicatorState> refreshKey = GlobalKey<RefreshIndicatorState>();
  final ScrollController scrollController = ScrollController();
  late double lastScale = 0;

  bool loadOnStart = false;

  /// Results wrapper; after a D-pad search its first focusable descendant (the first poster) gets focus.
  final FocusNode resultsFocus = FocusNode();
  bool focusFirstResultPending = false;

  /// Runs [query] as the search; on D-pad the first result takes focus once the results arrive (spec §6, TV).
  void runSearch(String query) {
    focusFirstResultPending = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    libraryProvider.setSearch(query);
  }

  @override
  void dispose() {
    resultsFocus.dispose();
    super.dispose();
  }

  Key get uniqueKey => Key(widget.parentId?.join(',').toString() ?? "EmptySearch");
  StateNotifierProvider<LibrarySearchNotifier, LibrarySearchModel> get providerKey => librarySearchProvider(uniqueKey);
  LibrarySearchNotifier get libraryProvider => ref.read(librarySearchProvider(uniqueKey).notifier);

  @override
  void didUpdateWidget(covariant LibrarySearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (kIsWeb && ref.read(librarySearchProvider(uniqueKey)).posters.isEmpty) {
      initLibrary();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((value) {
      initLibrary();
    });
  }

  Future<void> initLibrary() async {
    await refreshKey.currentState?.show();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge, overlays: []);
    scrollController.addListener(() {
      scrollPosition();
    });
  }

  void scrollPosition() {
    if (scrollController.position.pixels > scrollController.position.maxScrollExtent * 0.65) {
      libraryProvider.loadMore();
    }
  }

  Future<void> refreshSearch() async {
    await refreshKey.currentState?.show();
    scrollController.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final isEmptySearchScreen = widget.parentId == null && widget.favourites == null;
    final librarySearchResults = ref.watch(providerKey);
    final postersList = librarySearchResults.posters.hideEmptyChildren(librarySearchResults.filters.hideEmptyShows);
    final libraryViewType = ref.watch(libraryViewTypeProvider);

    final floatingAppBar = AdaptiveLayout.layoutModeOf(context) != LayoutMode.single;

    final toolbarHeight = 55.0;

    ref.listen(providerKey, (previous, next) {
      if (previous?.shouldRefresh(next) == true) {
        refreshSearch();
      }
      if (focusFirstResultPending && previous?.loading == true && !next.loading) {
        focusFirstResultPending = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          resultsFocus.traversalDescendants.firstOrNull?.requestFocus();
        });
      }
    });

    final status = libraryStatus(
      loading: librarySearchResults.loading,
      hasLoaded: librarySearchResults.hasLoadedCurrent,
      error: librarySearchResults.error,
      query: librarySearchResults.filters.searchQuery,
      hasActiveFilters: librarySearchResults.hasActiveFilters,
      resultCount: postersList.length,
      isGlobal: isEmptySearchScreen,
    );

    final adaptiveLayout = AdaptiveLayout.of(context);

    final mediaQuery = MediaQuery.of(context);
    final phone = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;

    final useBlurredBackground = ref.watch(
      clientSettingsProvider.select(
        (value) => value.backgroundImage == BackgroundType.blurred && value.enableBlurEffects,
      ),
    );

    List<ItemAction>? itemActions = librarySearchResults.folderOverwrite.included.firstOrNull?.generateActions(
      context,
      ref,
      exclude: {ItemActions.details, ItemActions.markPlayed, ItemActions.markUnplayed},
      onItemUpdated: (item) {
        libraryProvider.updateParentItem(item);
      },
      onUserDataChanged: (userData) {
        libraryProvider.updateUserDataMain(userData);
      },
    );

    Future<void> playLibrary(bool shuffle) async {
      if (librarySearchResults.showGalleryButtons &&
          !librarySearchResults.showPlayButtons &&
          !librarySearchResults.showMusicButtons) {
        libraryProvider.viewGallery(context, ref, shuffle: shuffle);
        return;
      } else if (!librarySearchResults.showGalleryButtons &&
          librarySearchResults.showPlayButtons &&
          !librarySearchResults.showMusicButtons) {
        libraryProvider.playLibraryItems(context, ref, shuffle: shuffle);
        return;
      } else if (!librarySearchResults.showGalleryButtons &&
          !librarySearchResults.showPlayButtons &&
          librarySearchResults.showMusicButtons) {
        libraryProvider.playMusicItems(context, ref, shuffle: shuffle);
        return;
      }

      await showLibraryPlayOptions(
        context,
        context.localized.libraryShuffleAndPlayItems,
        playVideos: librarySearchResults.showPlayButtons
            ? () => libraryProvider.playLibraryItems(context, ref, shuffle: shuffle)
            : null,
        playMusic: librarySearchResults.showMusicButtons
            ? () => libraryProvider.playMusicItems(context, ref, shuffle: shuffle)
            : null,
        viewGallery: librarySearchResults.showGalleryButtons
            ? () => libraryProvider.viewGallery(context, ref, shuffle: shuffle)
            : null,
      );
    }

    final seerrConfigured = ref.watch(userProvider.select((user) => user?.seerrCredentials?.isConfigured ?? false));
    final offerAdding = canAddTitles(ref.watch(jellybotCanAddProvider));

    List<ItemAction> menuActions = [
      ItemActionButton(
        label: Text(context.localized.savedFilters),
        action: () => showSavedFilters(context, uniqueKey),
        icon: const Icon(IconsaxPlusLinear.filter_edit),
      ),
      ItemActionButton(
        label: Text(context.localized.select),
        action: () => libraryProvider.toggleSelectMode(),
        icon: const Icon(IconsaxPlusLinear.category_2),
      ),
      ItemActionButton(
        label: Text(context.localized.displayType),
        icon: Icon(libraryViewType.icon),
        action: () {
          showAdaptiveDialog(
            context: context,
            barrierDismissible: true,
            builder: (context) => AlertDialog(
              content: Consumer(
                builder: (context, ref, child) {
                  final currentType = ref.watch(libraryViewTypeProvider);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(context.localized.selectViewType, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      ...LibraryViewTypes.values
                          .map(
                            (e) => FilledButton.tonal(
                              style: FilledButtonTheme.of(context).style?.copyWith(
                                padding: const WidgetStatePropertyAll(
                                  EdgeInsets.symmetric(horizontal: 12, vertical: 24),
                                ),
                                backgroundColor: WidgetStateProperty.resolveWith((states) {
                                  if (e != currentType) {
                                    return Colors.transparent;
                                  }
                                  return null;
                                }),
                              ),
                              onPressed: () {
                                ref.read(libraryViewTypeProvider.notifier).state = e;
                              },
                              child: Row(children: [Icon(e.icon), const SizedBox(width: 12), Text(e.label(context))]),
                            ),
                          )
                          .toList()
                          .addInBetween(const SizedBox(height: 12)),
                    ],
                  );
                },
              ),
            ),
          );
        },
      ),
      ItemActionButton(
        label: Text(context.localized.refresh),
        action: () => refreshKey.currentState?.show(),
        icon: const Icon(IconsaxPlusLinear.refresh),
      ),
      ItemActionDivider(),
      // Play all only makes sense for music and photo / home-video libraries; never for films, series or search.
      if (librarySearchResults.canPlayAll) ...[
        ItemActionButton(
          action: () => playLibrary(false),
          label: Text(context.localized.libraryPlayItems),
          icon: const Icon(IconsaxPlusBold.play),
        ),
        ItemActionButton(
          action: () => playLibrary(true),
          label: Text(context.localized.libraryShuffleAndPlayItems),
          icon: const Icon(IconsaxPlusBold.shuffle),
        ),
      ],
      if (librarySearchResults.activePosters.isNotEmpty)
        ItemActionButton(
          action: () => libraryProvider.openRandom(context),
          label: Text(context.localized.selectRandom),
          icon: const Icon(IconsaxPlusBold.slider_vertical),
        ),
      if (seerrConfigured)
        ItemActionButton(
          action: () => context.pushRoute(SeerrSearchRoute(mode: SeerrSearchMode.search)),
          label: Text(context.localized.discover),
          icon: const Icon(IconsaxPlusBold.discover),
        ),
      if (itemActions?.isNotEmpty == true) ItemActionDivider(),
      ...?itemActions,
    ];

    final selectedCount = librarySearchResults.selectedPosters.length;
    final hasSelection = librarySearchResults.selectedPosters.isNotEmpty;
    final selectedPostersId = librarySearchResults.selectedPosters.map((e) => e.id).toList();

    // Shown by the control strip in selection mode (spec §6); these were the old bottom bar's selection actions.
    final List<ItemAction> selectionActions = [
      ItemActionButton(
        action: () => playLibrary(false),
        label: Text(context.localized.libraryPlayItems),
        icon: const Icon(IconsaxPlusBold.play),
      ),
      ItemActionButton(
        action: () => playLibrary(true),
        label: Text(context.localized.libraryShuffleAndPlayItems),
        icon: const Icon(IconsaxPlusBold.shuffle),
      ),
      if (librarySearchResults.showOpenMultiple)
        ItemActionButton(
          action: () {
            LibrarySearchRoute(parentId: selectedPostersId, key: Key(selectedPostersId.join(','))).push(context);
          },
          label: Text(context.localized.openSelected),
          icon: const Icon(IconsaxPlusLinear.folder_open),
        ),
      ItemActionDivider(),
      ItemActionButton(
        action: () {
          libraryProvider.toggleSelectMode();
        },
        label: Text(context.localized.stopSelection(selectedCount)),
        icon: selectedCount != 0
            ? Badge(
                backgroundColor: Theme.of(context).colorScheme.primary,
                label: Text(
                  selectedCount.toString(),
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onPrimary),
                ),
                child: const Icon(IconsaxPlusLinear.category_2),
              )
            : const Icon(IconsaxPlusLinear.category_2),
      ),
      ItemActionDivider(),
      ItemActionButton(
        action: () => libraryProvider.selectAll(true),
        label: Text(context.localized.selectAll),
        icon: const Icon(IconsaxPlusLinear.tick_square),
      ),
      ItemActionButton(
        action: () => libraryProvider.selectAll(false),
        label: Text(context.localized.clearSelection),
        icon: const Icon(IconsaxPlusLinear.minus_square),
      ),
      ItemActionDivider(),
      ItemActionButton(
        action: hasSelection
            ? () async {
                await libraryProvider.setSelectedAsFavorite(true);
                if (context.mounted) context.refreshData();
              }
            : null,
        label: Text(context.localized.addAsFavorite),
        icon: const Icon(IconsaxPlusLinear.heart_add),
      ),
      ItemActionButton(
        action: hasSelection
            ? () async {
                await libraryProvider.setSelectedAsFavorite(false);
                if (context.mounted) context.refreshData();
              }
            : null,
        label: Text(context.localized.removeAsFavorite),
        icon: const Icon(IconsaxPlusLinear.heart_remove),
      ),
      ItemActionButton(
        action: hasSelection
            ? () async {
                await libraryProvider.setSelectedAsWatched(true);
                if (context.mounted) context.refreshData();
              }
            : null,
        label: Text(context.localized.markAsWatched),
        icon: const Icon(IconsaxPlusLinear.eye),
      ),
      ItemActionButton(
        action: hasSelection
            ? () async {
                await libraryProvider.setSelectedAsWatched(false);
                if (context.mounted) context.refreshData();
              }
            : null,
        label: Text(context.localized.markAsUnwatched),
        icon: const Icon(IconsaxPlusLinear.eye_slash),
      ),
      if (librarySearchResults.folderOverwrite.included.firstOrNull is BoxSetModel)
        ItemActionButton(
          action: hasSelection
              ? () async {
                  await libraryProvider.removeSelectedFromCollection();
                  if (context.mounted) context.refreshData();
                }
              : null,
          label: Text(context.localized.removeFromCollection),
          icon: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.onPrimary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Padding(padding: EdgeInsets.all(3.0), child: Icon(IconsaxPlusLinear.save_remove, size: 20)),
          ),
        ),
      if (librarySearchResults.folderOverwrite.included.firstOrNull is PlaylistModel)
        ItemActionButton(
          action: hasSelection
              ? () async {
                  await libraryProvider.removeSelectedFromPlaylist();
                  if (context.mounted) context.refreshData();
                }
              : null,
          label: Text(context.localized.removeFromPlaylist),
          icon: const Icon(IconsaxPlusLinear.save_remove),
        ),
      ItemActionButton(
        action: hasSelection
            ? () async {
                await addItemToCollection(context, librarySearchResults.selectedPosters);
                if (context.mounted) context.refreshData();
              }
            : null,
        label: Text(context.localized.addToCollection),
        icon: const Icon(IconsaxPlusLinear.save_add, size: 20),
      ),
      ItemActionButton(
        action: hasSelection
            ? () async {
                await addItemToPlaylist(context, librarySearchResults.selectedPosters);
                if (context.mounted) context.refreshData();
              }
            : null,
        label: Text(context.localized.addToPlaylist),
        icon: const Icon(IconsaxPlusLinear.save_add),
      ),
    ];

    LibraryFilterModel? incomingFilter() {
      if (widget.favourites != null ||
          widget.sortOrder != null ||
          widget.sortingOptions != null ||
          widget.types != null ||
          widget.genres != null ||
          widget.itemFilters != null ||
          widget.studios != null ||
          widget.years != null ||
          widget.tags != null ||
          widget.recursive != null ||
          widget.query != null) {
        final defaultFilter = const LibraryFilterModel();
        final settings = ref.read(userProvider)?.userSettings;
        final (sortingOption, sortOrder) = startSort(
          option: widget.sortingOptions,
          order: widget.sortOrder,
          defaultOption: settings?.defaultSortOption ?? SortingOptions.sortName,
          defaultOrder: settings?.defaultSortOrder ?? SortingOrder.ascending,
        );

        return defaultFilter.copyWith(
          searchQuery: widget.query ?? "",
          favourites: widget.favourites,
          sortOrder: sortOrder,
          sortingOption: sortingOption,
          types: widget.types ?? {},
          genres: widget.genres ?? {},
          itemFilters: widget.itemFilters ?? {},
          studios: widget.studios ?? {},
          years: widget.years ?? {},
          tags: widget.tags ?? {},
          recursive: widget.recursive,
          isDefault: widget.isDefault ?? false,
        );
      } else {
        return null;
      }
    }

    return MediaQuery(
      data: mediaQuery.copyWith(
        padding: mediaQuery.padding.copyWith(top: mediaQuery.padding.top + adaptiveLayout.topBarHeight),
        viewPadding: mediaQuery.viewPadding.copyWith(top: mediaQuery.viewPadding.top + adaptiveLayout.topBarHeight),
      ),
      child: PopScope(
        key: uniqueKey,
        canPop: !librarySearchResults.selecteMode,
        onPopInvokedWithResult: (didPop, result) {
          if (librarySearchResults.selecteMode) {
            libraryProvider.toggleSelectMode();
          }
        },
        child: NestedScaffold(
          background: BackgroundImage(images: postersList.map((e) => e.images).nonNulls.toList()),
          body: Scaffold(
            extendBody: true,
            backgroundColor: Colors.transparent,
            extendBodyBehindAppBar: true,
            // Phones: scroll-to-top floats bottom-right (above the bottom nav); elsewhere it sits in the header.
            floatingActionButton: phone && AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad
                ? ScrollStatePosition(
                    controller: scrollController,
                    positionBuilder: (state) => AnimatedFadeSize(
                      child: state != ScrollState.top
                          ? FloatingActionButton.small(
                              heroTag: null,
                              tooltip: context.localized.scrollToTop,
                              onPressed: () => scrollController.animateTo(
                                0,
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeInOutCubic,
                              ),
                              child: const Icon(IconsaxPlusLinear.arrow_up),
                            )
                          : const SizedBox.shrink(),
                    ),
                  )
                : null,
            body: PinchPosterZoom(
              scaleDifference: (difference) => ref.read(clientSettingsProvider.notifier).addPosterSize(difference),
              child: FladderScrollbar(
                visible: AdaptiveLayout.inputDeviceOf(context) != InputDevice.pointer,
                controller: scrollController,
                child: PullToRefresh(
                  refreshKey: refreshKey,
                  autoFocus: false,
                  contextRefresh: false,
                  onRefresh: () async {
                    final filter = incomingFilter();
                    if (libraryProvider.mounted) {
                      return libraryProvider.initRefresh(
                        parentIds: widget.parentId ?? [],
                        filters: filter,
                        browseCatalogue: widget.parentId == null && widget.favourites == null,
                      );
                    }
                  },
                  refreshOnStart: false,
                  child: (context) {
                    return CustomScrollView(
                      controller: scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        PinnedHeaderSliver(
                          child: HideOnScroll(
                            controller: scrollController,
                            visibleBuilder: (visible) => Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // Backdrop behind the whole header (search bar and tab/sort row), fading out just
                                // below it, so posters never show through the row; hidden with the header.
                                Positioned(
                                  top: 0,
                                  left: 0,
                                  right: 0,
                                  bottom: -24,
                                  child: IgnorePointer(
                                    child: AnimatedOpacity(
                                      duration: const Duration(milliseconds: 250),
                                      opacity: visible || floatingAppBar ? 1 : 0,
                                      child: RepaintBoundary(
                                        child: _HeaderBackdrop(useBlurredBackground: useBlurredBackground),
                                      ),
                                    ),
                                  ),
                                ),
                                // Stays when the header hides, and gives it its minimum height.
                                Container(
                                  width: double.infinity,
                                  height: AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad ? 160 : 80,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Theme.of(context).colorScheme.surface.withAlpha(255),
                                        Theme.of(context).colorScheme.surface.withAlpha(0),
                                      ],
                                    ),
                                  ),
                                  child: useBlurredBackground
                                      ? ShaderMask(
                                          shaderCallback: (bounds) {
                                            return LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [Colors.white.withAlpha(255), Colors.white.withAlpha(0)],
                                            ).createShader(Rect.fromLTRB(0, 10, bounds.width, bounds.height));
                                          },
                                          blendMode: BlendMode.dstIn,
                                          child: const BackgroundImage(),
                                        )
                                      : null,
                                ),
                                AnimatedSlide(
                                  duration: const Duration(milliseconds: 250),
                                  offset: visible || floatingAppBar ? Offset.zero : const Offset(0, -1),
                                  child: LibraryAppBar(
                                    toolbarHeight: toolbarHeight,
                                    menuActions: menuActions,
                                    librarySearchResults: librarySearchResults,
                                    controlStrip: LibraryControlStrip(
                                      uniqueKey: uniqueKey,
                                      isGlobalSearch: isEmptySearchScreen,
                                      selectionActions: selectionActions,
                                    ),
                                    isEmptySearchScreen: isEmptySearchScreen,
                                    onSearchSubmitted: () => focusFirstResultPending =
                                        AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
                                    refreshKey: refreshKey,
                                    uniqueKey: uniqueKey,
                                    libraryProvider: libraryProvider,
                                    scrollController: scrollController,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (librarySearchResults.isBooksLibrary)
                          SliverPadding(
                            padding: EdgeInsets.only(
                              left: mediaQuery.padding.left + 12,
                              right: mediaQuery.padding.right + 12,
                              // Clear of the header's fade.
                              top: 12,
                              bottom: 8,
                            ).add(EdgeInsetsDirectional.only(start: adaptiveLayout.sideBarWidth)),
                            sliver: SliverToBoxAdapter(child: LibraryBookTypes(uniqueKey: uniqueKey)),
                          ),
                        if (phone && status == LibrarySearchStatus.results)
                          SliverToBoxAdapter(
                            child: LibraryResultCount(uniqueKey: uniqueKey, isGlobalSearch: isEmptySearchScreen),
                          ),
                        if (AdaptiveLayout.of(context).isDesktop)
                          const SliverToBoxAdapter(
                            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [PosterSizeWidget()]),
                          ),
                        SliverPadding(
                          padding: EdgeInsets.only(
                            left: mediaQuery.padding.left,
                            right: mediaQuery.padding.right,
                          ).add(EdgeInsetsDirectional.only(start: adaptiveLayout.sideBarWidth)),
                          sliver: Focus(
                            focusNode: resultsFocus,
                            canRequestFocus: false,
                            skipTraversal: true,
                            includeSemantics: false,
                            child: status != LibrarySearchStatus.results
                                ? LibrarySearchStateSliver(
                                    status: status,
                                    query: librarySearchResults.filters.searchQuery,
                                    libraryName: librarySearchResults.libraryName,
                                    onSearch: runSearch,
                                    onClearFilters: libraryProvider.clearAllFilters,
                                    onRetry: () => refreshKey.currentState?.show(),
                                    onRequest: offerAdding
                                        ? (query) => context.pushRoute(JellybotAddRoute(query: query))
                                        : null,
                                  )
                                : isEmptySearchScreen &&
                                      librarySearchResults.typeTab == SearchTypeTab.all &&
                                      !librarySearchResults.selecteMode
                                ? SliverMainAxisGroup(
                                    slivers: [
                                      // Nothing typed: the catalogue's rows, under the recent searches.
                                      if (librarySearchResults.filters.searchQuery.isEmpty)
                                        SliverToBoxAdapter(child: RecentSearches(onSearch: runSearch)),
                                      _GroupedResults(
                                        items: postersList,
                                        model: librarySearchResults,
                                        onShowAll: libraryProvider.setTypeTab,
                                      ),
                                    ],
                                  )
                                : LibraryViews(
                                    key: uniqueKey,
                                    items: postersList,
                                    groupByType: librarySearchResults.filters.groupBy,
                                  ),
                          ),
                        ),
                        if (status == LibrarySearchStatus.results &&
                            isEmptySearchScreen &&
                            offerAdding &&
                            librarySearchResults.filters.searchQuery.isNotEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsetsDirectional.only(start: adaptiveLayout.sideBarWidth),
                              child: SearchRequestFooter(
                                query: librarySearchResults.filters.searchQuery,
                                onRequest: (query) => context.pushRoute(JellybotAddRoute(query: query)),
                              ),
                            ),
                          ),
                        SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.sizeOf(context).height * 0.20)),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LibraryAppBar extends ConsumerWidget {
  final double toolbarHeight;
  final List<ItemAction> menuActions;
  final LibrarySearchModel librarySearchResults;
  final Widget controlStrip;
  final bool isEmptySearchScreen;
  final VoidCallback onSearchSubmitted;
  final GlobalKey<RefreshIndicatorState> refreshKey;
  final Key uniqueKey;
  final LibrarySearchNotifier libraryProvider;
  final ScrollController scrollController;

  const LibraryAppBar({
    required this.toolbarHeight,
    required this.menuActions,
    required this.librarySearchResults,
    required this.controlStrip,
    required this.isEmptySearchScreen,
    required this.onSearchSubmitted,
    required this.refreshKey,
    required this.uniqueKey,
    required this.libraryProvider,
    required this.scrollController,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top,
        left: AdaptiveLayout.adaptivePadding(context).left,
        bottom: 16,
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Padding(
              padding: EdgeInsets.only(right: AdaptiveLayout.adaptivePadding(context).right),
              child: Row(
                spacing: 4,
                children: [
                  if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad)
                    SizedBox.square(
                      dimension: toolbarHeight,
                      child: PositionRoundedClip(
                        child: Container(
                          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerLow),
                          child: context.router.backButton(),
                        ),
                      ),
                    ),
                  Expanded(
                    child: PositionRoundedClip(
                      child: SuggestionSearchBar(
                        autoFocus: isEmptySearchScreen,
                        key: uniqueKey,
                        title: librarySearchResults.searchBarTitle(context),
                        debounceDuration: const Duration(seconds: 1),
                        onItem: (value) async {
                          await value.navigateTo(context);
                          refreshKey.currentState?.show();
                        },
                        onSubmited: (value) async {
                          if (librarySearchResults.filters.searchQuery != value) {
                            onSearchSubmitted();
                            libraryProvider.setSearch(value);
                            refreshKey.currentState?.show();
                          }
                        },
                      ),
                    ),
                  ),
                  SizedBox.square(
                    dimension: toolbarHeight,
                    child: PositionRoundedClip(
                      child: Container(
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerLow),
                        child: Tooltip(
                          message: context.localized.moreOptions,
                          child: AdaptiveLayout.inputDeviceOf(context) == InputDevice.pointer
                              ? PopupMenuButton(
                                  tooltip: context.localized.moreOptions,
                                  icon: const Icon(IconsaxPlusLinear.more),
                                  itemBuilder: (context) => menuActions.toList().popupMenuItems(useIcons: true),
                                )
                              : IconButton(
                                  onPressed: () async {
                                    await showBottomSheetPill(
                                      context: context,
                                      content: (context, scrollController) => ListView(
                                        shrinkWrap: true,
                                        controller: scrollController,
                                        children: menuActions
                                            .map((e) => e.toListItem(context, useIcons: true, shouldPop: true))
                                            .toList(),
                                      ),
                                    );
                                  },
                                  icon: const Padding(padding: EdgeInsets.all(6), child: Icon(IconsaxPlusLinear.more)),
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (AdaptiveLayout.layoutModeOf(context) == LayoutMode.single)
                    SizedBox.square(
                      dimension: toolbarHeight,
                      child: const PositionRoundedClip(child: SettingsUserIcon()),
                    ),
                ].withPositionProvider(),
              ),
            ),
          ),
          Row(
            spacing: 6,
            children: [
              // On phones the scroll-to-top button floats instead (the screen's FAB), so this row never shifts.
              if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad &&
                  AdaptiveLayout.viewSizeOf(context) != ViewSize.phone)
                ScrollStatePosition(
                  controller: scrollController,
                  positionBuilder: (state) => AnimatedFadeSize(
                    child: state != ScrollState.top
                        ? Tooltip(
                            message: context.localized.scrollToTop,
                            child: IconButton.filled(
                              onPressed: () => scrollController.animateTo(
                                0,
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeInOutCubic,
                              ),
                              icon: const Icon(IconsaxPlusLinear.arrow_up),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              Expanded(
                child: Padding(
                  // Left edge = the back button's, right edge = the ⋯ button's (spec §6 header).
                  padding: EdgeInsets.only(top: 8, right: AdaptiveLayout.adaptivePadding(context).right),
                  child: FocusTraversalGroup(child: controlStrip),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The "Tout" tab of the global search (spec §6): one poster row per video library, then episodes, people last.
/// A row's label (and on D-pad its trailing tile) is "Tout voir": it switches to that row's tab.
class _GroupedResults extends StatelessWidget {
  final List<ItemBaseModel> items;
  final LibrarySearchModel model;
  final ValueChanged<SearchTypeTab> onShowAll;
  const _GroupedResults({required this.items, required this.model, required this.onShowAll});

  @override
  Widget build(BuildContext context) {
    final libraries = model.videoLibraries;
    final groups = groupSearchResults(
      items,
      libraryIds: libraries.map((view) => view.id).toList(),
      typeOf: (item) => item.type,
      libraryOf: (item) => model.libraryOf[item.id],
    );
    return SliverList.list(
      children: groups.entries.map((group) {
        final tab = group.key;
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: PosterRow(
            key: ValueKey(tab),
            label: tab == null ? context.localized.other : searchTabLabel(context, tab, libraries),
            posters: group.value,
            onLabelClick: tab == null ? null : () => onShowAll(tab),
          ),
        );
      }).toList(),
    );
  }
}

/// The search header's backdrop: the page surface (or the blurred artwork) solid behind the header, fading out at its
/// bottom edge.
class _HeaderBackdrop extends StatelessWidget {
  final bool useBlurredBackground;
  const _HeaderBackdrop({required this.useBlurredBackground});

  @override
  Widget build(BuildContext context) {
    const stops = [0.0, 0.8, 1.0];
    final surface = Theme.of(context).colorScheme.surface;
    final surfaceFade = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: stops,
          colors: [surface, surface.withAlpha(235), surface.withAlpha(0)],
        ),
      ),
    );
    if (!useBlurredBackground) {
      return surfaceFade;
    }
    // The blurred artwork alone is see-through (it may be missing or translucent): the surface stays under it.
    return Stack(
      fit: StackFit.expand,
      children: [
        surfaceFade,
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: stops,
            colors: [Colors.white, Colors.white.withAlpha(235), Colors.white.withAlpha(0)],
          ).createShader(bounds),
          blendMode: BlendMode.dstIn,
          child: const BackgroundImage(),
        ),
      ],
    );
  }
}
