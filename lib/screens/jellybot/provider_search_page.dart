import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/screens/jellybot/widgets/add_flow_sheet.dart';
import 'package:fladder/screens/jellybot/widgets/provider_search_parts.dart';
import 'package:fladder/screens/jellybot/widgets/search_advanced_controls.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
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

  @override
  Widget build(BuildContext context) {
    final surfaceColor = Theme.of(context).colorScheme.surface;
    final floatingAppBar = AdaptiveLayout.layoutModeOf(context) != LayoutMode.single;

    ref.watch(jellybotSearchControllerProvider);
    final controllerState = ref.read(jellybotSearchControllerProvider.notifier).searchState;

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
                  _buildAppBar(context, floatingAppBar, surfaceColor),
                  if (_showAdvanced && !controllerState.allProviders)
                    const SliverToBoxAdapter(child: SearchAdvancedControls()),
                  ProviderSearchResults(
                    hasQuery: _searchController.text.isNotEmpty,
                    onCategoryTap: _onCategoryQuickPick,
                    onAdd: (item) => showAddFlowSheet(context, ref, item),
                  ),
                  SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 80)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, bool floatingAppBar, Color surfaceColor) {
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
            child: ProviderSearchChips(
              showAdvanced: _showAdvanced,
              onToggleAdvanced: () => setState(() => _showAdvanced = !_showAdvanced),
              onChanged: () => setState(() {}),
            ),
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
}
