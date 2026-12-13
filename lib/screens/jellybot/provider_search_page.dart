import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_search_state.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/screens/jellybot/widgets/adaptive_results_view.dart';
import 'package:fladder/screens/jellybot/widgets/add_flow_sheet.dart';
import 'package:fladder/screens/jellybot/widgets/search_advanced_controls.dart';
import 'package:fladder/screens/jellybot/widgets/search_empty_state.dart';
import 'package:fladder/screens/jellybot/widgets/search_error_state.dart';
import 'package:fladder/screens/jellybot/widgets/search_no_results_state.dart';
import 'package:fladder/screens/jellybot/widgets/search_skeleton_card.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/position_provider.dart';
import 'package:fladder/widgets/shared/button_group.dart';
import 'package:fladder/widgets/shared/fladder_scrollbar.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

@RoutePage()
class JellybotProviderSearchPage extends ConsumerStatefulWidget {
  /// Opens on "Tous les fournisseurs" and runs this search (the library's "Demander « X »").
  final String? query;
  const JellybotProviderSearchPage({@QueryParam('query') this.query, super.key});

  @override
  ConsumerState<JellybotProviderSearchPage> createState() => _JellybotProviderSearchPageState();
}

class _JellybotProviderSearchPageState extends ConsumerState<JellybotProviderSearchPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _refreshKey = GlobalKey<RefreshIndicatorState>();
  bool _showAdvanced = false;

  @override
  void initState() {
    super.initState();
    _searchAllProviders(widget.query);
  }

  @override
  void didUpdateWidget(covariant JellybotProviderSearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query) {
      _searchAllProviders(widget.query);
    }
  }

  void _searchAllProviders(String? query) {
    if (query == null || query.trim().isEmpty) {
      return;
    }
    _searchController.text = query;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(jellybotSearchControllerProvider.notifier)
        ..setQuery(query)
        ..setAllProviders(true);
      setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onCategoryQuickPick(MediaCategory cat) {
    ref.read(jellybotSearchControllerProvider.notifier).setCategory(cat);
    setState(() {});
  }

  void _clearFilters() {
    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
    ctrl.setSelectedFilters(const {});
    ctrl.toggleExactMatch(false);
    ctrl.setMinScore(null);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final floatingAppBar = AdaptiveLayout.layoutModeOf(context) != LayoutMode.single;

    final providersAsync = ref.watch(jellybotProvidersProvider);
    final searchState = ref.watch(jellybotSearchControllerProvider);
    final controllerState = ref.read(jellybotSearchControllerProvider.notifier).searchState;
    final filtersAsync = controllerState.provider == null
        ? const AsyncValue<List<ISearchFilter>>.data(<ISearchFilter>[])
        : ref.watch(jellybotSearchFiltersProvider(controllerState.provider!.id!, controllerState.category));

    return NestedScaffold(
      // The rail's fade overlay is wider than sideBarWidth; adaptivePadding adds the gap other routed pages keep.
      body: Padding(
        padding: AdaptiveLayout.adaptivePadding(context),
        child: Scaffold(
          backgroundColor: null,
          body: FladderScrollbar(
            controller: _scrollController,
            child: PullToRefresh(
              refreshKey: _refreshKey,
              onRefresh: () async {
                ref.invalidate(jellybotProvidersProvider);
                ref.invalidate(addedCrawlLinkUrlsProvider);
                await ref.read(jellybotSearchControllerProvider.notifier).search();
              },
              child: (context) => CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  _buildAppBar(context, floatingAppBar, surfaceColor, providersAsync, filtersAsync),
                  if (_showAdvanced && !controllerState.allProviders)
                    const SliverToBoxAdapter(child: SearchAdvancedControls()),
                  ..._buildResultsSlivers(searchState, controllerState, providersAsync.value ?? const []),
                  SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 80)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildResultsSlivers(
    AsyncValue<PaginatedResponseOfProviderSearchItemDto?> searchState,
    JellybotSearchState controllerState,
    List<IProvider> providers,
  ) {
    final allProvidersResult = ref.read(jellybotSearchControllerProvider.notifier).allProvidersResult;
    return [
      // Above every result branch, the empty one included: a partial failure is never a bare "no results".
      if (allProvidersResult != null && allProvidersResult.failed > 0)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Text(
              context.localized.providersFailed(allProvidersResult.failed, allProvidersResult.total),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      searchState.when(
        data: (response) {
          if (response == null) {
            if (_searchController.text.isEmpty) {
              return SliverFillRemaining(child: SearchEmptyState(onCategoryTap: _onCategoryQuickPick));
            }
            return SliverFillRemaining(
              child: SearchNoResultsState(
                onClearFilters: _clearFilters,
                hasActiveFilters: controllerState.activeFilterCount > 0,
              ),
            );
          }
          final items = response.items ?? const <ProviderSearchItemDto>[];
          if (items.isEmpty) {
            return SliverFillRemaining(
              child: SearchNoResultsState(
                onClearFilters: _clearFilters,
                hasActiveFilters: controllerState.activeFilterCount > 0,
              ),
            );
          }
          return SliverMainAxisGroup(
            slivers: [
              AdaptiveResultsView(
                items: items,
                provider: controllerState.provider,
                itemProviders: allProvidersResult?.hits
                    .map((hit) => providers.where((provider) => provider.id == hit.providerId).firstOrNull)
                    .toList(),
                onAdd: (item) => showAddFlowSheet(context, ref, item),
              ),
              if ((response.totalPages ?? 0) > 1)
                SliverToBoxAdapter(
                  child: _PaginationBar(
                    currentPage: response.currentPage ?? 0,
                    totalPages: response.totalPages ?? 0,
                    totalCount: response.totalCount ?? 0,
                    onJump: (p) => ref.read(jellybotSearchControllerProvider.notifier).search(page: p),
                  ),
                ),
            ],
          );
        },
        loading: () =>
            SliverList(delegate: SliverChildBuilderDelegate((context, _) => const SearchSkeletonCard(), childCount: 6)),
        error: (e, _) => SliverFillRemaining(
          child: SearchErrorState(
            message: e.toString(),
            onRetry: () => ref.read(jellybotSearchControllerProvider.notifier).search(),
          ),
        ),
      ),
    ];
  }

  Widget _buildAppBar(
    BuildContext context,
    bool floatingAppBar,
    Color surfaceColor,
    AsyncValue<List<IProvider>> providersAsync,
    AsyncValue<List<ISearchFilter>> filtersAsync,
  ) {
    return SliverAppBar(
      floating: !floatingAppBar,
      collapsedHeight: 80,
      automaticallyImplyLeading: false,
      pinned: floatingAppBar,
      // Like the library search header: no slab. Clear at the top; once scrolled, a translucent surface fading out
      // at the bottom.
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      backgroundColor: Colors.transparent,
      titleSpacing: 4,
      flexibleSpace: ListenableBuilder(
        listenable: _scrollController,
        builder: (context, _) => AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: _scrollController.hasClients && _scrollController.offset > 0 ? 1 : 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  surfaceColor.withValues(alpha: 0.85),
                  surfaceColor.withValues(alpha: 0.85),
                  surfaceColor.withValues(alpha: 0),
                ],
                stops: const [0, 0.75, 1],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
      ),
      title: _buildTitle(context),
      bottom: PreferredSize(
        preferredSize: const Size(0, 50),
        child: Transform.translate(
          offset: Offset(0, AdaptiveLayout.of(context).isDesktop ? -20 : -15),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(8),
            scrollDirection: Axis.horizontal,
            child: _buildFilterChips(context, providersAsync, filtersAsync),
          ),
        ),
      ),
    );
  }

  /// Back button (like the library search header's) when pushed over another route, e.g. by "Demander « X »".
  /// In the single-pane JellyBot tab it also leads back to the JellyBot list, as the old leading arrow did.
  Widget _buildTitle(BuildContext context) {
    final showBack = context.router.canPop() || AdaptiveLayout.layoutModeOf(context) == LayoutMode.single;
    if (!showBack) {
      return _buildSearchBar(context);
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Card(
              elevation: 2,
              shadowColor: Colors.transparent,
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(borderRadius: FladderTheme.smallShape.borderRadius),
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => context.router.maybePop(),
                icon: const BackButtonIcon(),
              ),
            ),
          ),
          Expanded(child: _buildSearchBar(context)),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: FladderTheme.smallShape.borderRadius),
      shadowColor: Colors.transparent,
      child: OutlinedTextField(
        controller: _searchController,
        placeHolder: '${context.localized.search}...',
        onSubmitted: (_) {
          final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
          ctrl.setQuery(_searchController.text);
          ctrl.search();
        },
        decoration: InputDecoration(
          hintText: '${context.localized.search}...',
          prefixIcon: const Icon(IconsaxPlusLinear.search_normal),
          contentPadding: const EdgeInsets.only(top: 13),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  onPressed: () {
                    _searchController.clear();
                    ref.read(jellybotSearchControllerProvider.notifier)
                      ..setQuery('')
                      ..clearResults();
                    setState(() {});
                  },
                  icon: const Icon(Icons.clear),
                )
              : IconButton(
                  onPressed: () {
                    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
                    ctrl.setQuery(_searchController.text);
                    ctrl.search();
                  },
                  icon: const Icon(IconsaxPlusLinear.arrow_right_3),
                ),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _buildFilterChips(
    BuildContext context,
    AsyncValue<List<IProvider>> providersAsync,
    AsyncValue<List<ISearchFilter>> filtersAsync,
  ) {
    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
    final state = ctrl.searchState;
    final providers = providersAsync.value ?? const <IProvider>[];
    final filters = filtersAsync.value ?? const <ISearchFilter>[];

    if (state.provider == null && !state.allProviders && providers.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ctrl.setProvider(providers.first);
        setState(() {});
      });
    }

    return Row(
      spacing: 4,
      children: [
        if (providers.isNotEmpty)
          PositionProvider(
            position: PositionContext.first,
            child: ExpressiveButton(
              isSelected: state.provider != null || state.allProviders,
              icon: const Icon(IconsaxPlusLinear.global),
              label: Row(
                spacing: 6,
                children: [
                  Text(
                    state.allProviders
                        ? context.localized.allProviders
                        : state.provider?.displayName ?? state.provider?.name ?? context.localized.jellybotProvider,
                  ),
                  const Icon(IconsaxPlusLinear.arrow_down, size: 16),
                ],
              ),
              onPressed: () => _showProviderPicker(context, providers),
            ),
          ),
        ..._buildCategoryChips(context, providers.isEmpty),
        if (!state.allProviders) ...filters.map((filter) => _buildFilterChip(context, filter)),
        if (!state.allProviders)
          PositionProvider(
            position: PositionContext.last,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ExpressiveButton(
                  isSelected: _showAdvanced || state.activeFilterCount > 0,
                  icon: const Icon(IconsaxPlusLinear.setting_4),
                  label: Text(context.localized.jellybotAdvancedSearch),
                  onPressed: () => setState(() => _showAdvanced = !_showAdvanced),
                ),
                if (state.activeFilterCount > 0)
                  Positioned(right: -4, top: -4, child: _CountBadge(count: state.activeFilterCount)),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _buildCategoryChips(BuildContext context, bool noProviders) {
    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
    final state = ctrl.searchState;
    final defs = [
      (MediaCategory.movie, context.localized.jellybotMovie, IconsaxPlusBold.video_play),
      (MediaCategory.show, context.localized.jellybotShow, IconsaxPlusBold.monitor),
      (MediaCategory.anime, context.localized.jellybotAnime, IconsaxPlusBold.star),
    ];
    return defs.asMap().entries.map((e) {
      final i = e.key;
      final (category, label, selectedIcon) = e.value;
      final isSelected = state.category == category;
      final position = noProviders && i == 0
          ? PositionContext.first
          : state.allProviders && i == defs.length - 1
          ? PositionContext.last
          : PositionContext.middle;
      return PositionProvider(
        position: position,
        child: ExpressiveButton(
          isSelected: isSelected,
          icon: isSelected ? Icon(selectedIcon) : null,
          label: Text(label),
          onPressed: () {
            // setCategory triggers _maybeAutoSearch internally.
            ctrl.setCategory(category);
            setState(() {});
          },
        ),
      );
    }).toList();
  }

  Widget _buildFilterChip(BuildContext context, ISearchFilter filter) {
    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
    final state = ctrl.searchState;
    final isSelected = state.selectedFilters.containsKey(filter.name);
    return PositionProvider(
      position: PositionContext.middle,
      child: ExpressiveButton(
        isSelected: isSelected,
        icon: isSelected ? const Icon(IconsaxPlusBold.filter_tick) : null,
        label: Row(
          spacing: 6,
          children: [
            Text(
              isSelected
                  ? state.selectedFilters[filter.name] ?? filter.label ?? filter.name ?? ''
                  : filter.label ?? filter.name ?? '',
            ),
            const Icon(IconsaxPlusLinear.arrow_down, size: 16),
          ],
        ),
        onPressed: () => _showFilterPicker(context, filter),
      ),
    );
  }

  void _showProviderPicker(BuildContext context, List<IProvider> providers) {
    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
    final state = ctrl.searchState;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.localized.jellybotProvider),
        content: SizedBox(
          width: 300,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: providers.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return ListTile(
                  leading: state.allProviders
                      ? Icon(IconsaxPlusBold.tick_circle, color: Theme.of(context).colorScheme.primary)
                      : const Icon(IconsaxPlusLinear.global),
                  title: Text(context.localized.allProviders),
                  selected: state.allProviders,
                  onTap: () {
                    Navigator.pop(context);
                    ctrl.setAllProviders(true);
                    setState(() {});
                  },
                );
              }
              final provider = providers[index - 1];
              final isSelected = !state.allProviders && state.provider?.id == provider.id;
              return ListTile(
                leading: isSelected
                    ? Icon(IconsaxPlusBold.tick_circle, color: Theme.of(context).colorScheme.primary)
                    : const Icon(IconsaxPlusLinear.global),
                title: Text(provider.displayName ?? provider.name ?? 'Unknown'),
                selected: isSelected,
                onTap: () {
                  Navigator.pop(context);
                  // setProvider auto-searches if there is a query; otherwise no-op.
                  ctrl.setProvider(provider);
                  setState(() {});
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void _showFilterPicker(BuildContext context, ISearchFilter filter) {
    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(filter.label ?? filter.name ?? ''),
        content: SizedBox(
          width: 300,
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: !ctrl.searchState.selectedFilters.containsKey(filter.name)
                    ? Icon(IconsaxPlusBold.tick_circle, color: Theme.of(context).colorScheme.primary)
                    : const Icon(IconsaxPlusLinear.filter_remove),
                title: Text(context.localized.all),
                selected: !ctrl.searchState.selectedFilters.containsKey(filter.name),
                onTap: () {
                  Navigator.pop(context);
                  final next = Map<String, String>.from(ctrl.searchState.selectedFilters)..remove(filter.name);
                  ctrl.setSelectedFilters(next);
                  setState(() {});
                },
              ),
              const Divider(),
              ...?filter.options?.map((option) {
                final isSelected = ctrl.searchState.selectedFilters[filter.name] == option.value;
                return ListTile(
                  leading: isSelected
                      ? Icon(IconsaxPlusBold.tick_circle, color: Theme.of(context).colorScheme.primary)
                      : null,
                  title: Text(option.label ?? option.value ?? ''),
                  selected: isSelected,
                  onTap: () {
                    Navigator.pop(context);
                    final next = Map<String, String>.from(ctrl.searchState.selectedFilters);
                    next[filter.name ?? ''] = option.value ?? '';
                    ctrl.setSelectedFilters(next);
                    setState(() {});
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final int count;
  const _CountBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(8)),
      child: Text(
        '$count',
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onPrimary, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _PaginationBar extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final int totalCount;
  final void Function(int) onJump;

  const _PaginationBar({
    required this.currentPage,
    required this.totalPages,
    required this.totalCount,
    required this.onJump,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filled(
                icon: const Icon(Icons.chevron_left),
                onPressed: currentPage > 0 ? () => onJump(currentPage - 1) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('${currentPage + 1} / $totalPages', style: Theme.of(context).textTheme.titleMedium),
              ),
              IconButton.filled(
                icon: const Icon(Icons.chevron_right),
                onPressed: currentPage < totalPages - 1 ? () => onJump(currentPage + 1) : null,
              ),
            ],
          ),
          if (totalCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                context.localized.jellybotResultsCount(totalCount),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
