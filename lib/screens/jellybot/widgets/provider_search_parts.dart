import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/screens/jellybot/widgets/adaptive_results_view.dart';
import 'package:fladder/screens/jellybot/widgets/search_empty_state.dart';
import 'package:fladder/screens/jellybot/widgets/search_error_state.dart';
import 'package:fladder/screens/jellybot/widgets/search_no_results_state.dart';
import 'package:fladder/screens/jellybot/widgets/search_skeleton_card.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/position_provider.dart';
import 'package:fladder/widgets/shared/button_group.dart';

/// The per-provider search controls, shared by Administration > Recherche par fournisseur and the Ajouter page's
/// "Recherche avancée": provider picker (with "Tous les fournisseurs"), optional Film/Série/Anime chips, the
/// provider's own filter chips and, when [onToggleAdvanced] is given, the "Avancé" chip (exact match, min score).
///
/// The search params live in [JellybotSearchController.searchState], which does not notify on its own: [onChanged]
/// lets the page rebuild what depends on them.
class ProviderSearchChips extends ConsumerStatefulWidget {
  final bool showCategories;
  final bool showAdvanced;
  final VoidCallback? onToggleAdvanced;
  final VoidCallback? onChanged;

  const ProviderSearchChips({
    this.showCategories = true,
    this.showAdvanced = false,
    this.onToggleAdvanced,
    this.onChanged,
    super.key,
  });

  @override
  ConsumerState<ProviderSearchChips> createState() => _ProviderSearchChipsState();
}

class _ProviderSearchChipsState extends ConsumerState<ProviderSearchChips> {
  JellybotSearchController get _ctrl => ref.read(jellybotSearchControllerProvider.notifier);

  void _changed() {
    if (!mounted) {
      return;
    }
    setState(() {});
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(jellybotSearchControllerProvider);
    final state = _ctrl.searchState;
    final providers = ref.watch(jellybotProvidersProvider).value ?? const <IProvider>[];
    final filters = state.provider == null || state.allProviders
        ? const <ISearchFilter>[]
        : ref.watch(jellybotSearchFiltersProvider(state.provider!.id!, state.category)).value ??
              const <ISearchFilter>[];

    if (state.provider == null && !state.allProviders && providers.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _ctrl.setProvider(providers.first);
        _changed();
      });
    }

    final buttons = <Widget>[
      if (providers.isNotEmpty)
        ExpressiveButton(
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
      if (widget.showCategories) ..._categoryButtons(context),
      ...filters.map((filter) => _filterButton(context, filter)),
      if (!state.allProviders && widget.onToggleAdvanced != null)
        Stack(
          clipBehavior: Clip.none,
          children: [
            ExpressiveButton(
              isSelected: widget.showAdvanced || state.activeFilterCount > 0,
              icon: const Icon(IconsaxPlusLinear.setting_4),
              label: Text(context.localized.jellybotAdvancedSearch),
              onPressed: widget.onToggleAdvanced,
            ),
            if (state.activeFilterCount > 0)
              Positioned(right: -4, top: -4, child: _CountBadge(count: state.activeFilterCount)),
          ],
        ),
    ];

    return Row(
      spacing: 4,
      children: buttons.indexed
          .map(
            (entry) => PositionProvider(
              position: entry.$1 == 0
                  ? PositionContext.first
                  : entry.$1 == buttons.length - 1
                  ? PositionContext.last
                  : PositionContext.middle,
              child: entry.$2,
            ),
          )
          .toList(),
    );
  }

  List<Widget> _categoryButtons(BuildContext context) {
    final state = _ctrl.searchState;
    final defs = [
      (MediaCategory.movie, context.localized.jellybotMovie, IconsaxPlusBold.video_play),
      (MediaCategory.show, context.localized.jellybotShow, IconsaxPlusBold.monitor),
      (MediaCategory.anime, context.localized.jellybotAnime, IconsaxPlusBold.star),
    ];
    return defs.map((def) {
      final (category, label, selectedIcon) = def;
      final isSelected = state.category == category;
      return ExpressiveButton(
        isSelected: isSelected,
        icon: isSelected ? Icon(selectedIcon) : null,
        label: Text(label),
        onPressed: () {
          // setCategory triggers _maybeAutoSearch internally.
          _ctrl.setCategory(category);
          _changed();
        },
      );
    }).toList();
  }

  Widget _filterButton(BuildContext context, ISearchFilter filter) {
    final state = _ctrl.searchState;
    final isSelected = state.selectedFilters.containsKey(filter.name);
    return ExpressiveButton(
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
    );
  }

  void _showProviderPicker(BuildContext context, List<IProvider> providers) {
    final state = _ctrl.searchState;
    Widget tile(
      BuildContext dialogContext, {
      required bool selected,
      required String title,
      required VoidCallback onTap,
    }) {
      return ListTile(
        leading: selected
            ? Icon(IconsaxPlusBold.tick_circle, color: Theme.of(dialogContext).colorScheme.primary)
            : const Icon(IconsaxPlusLinear.global),
        title: Text(title),
        selected: selected,
        onTap: () {
          Navigator.pop(dialogContext);
          onTap();
          _changed();
        },
      );
    }

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.localized.jellybotProvider),
        content: SizedBox(
          width: 300,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: providers.length + 1,
            itemBuilder: (dialogContext, index) {
              if (index == 0) {
                return tile(
                  dialogContext,
                  selected: state.allProviders,
                  title: dialogContext.localized.allProviders,
                  onTap: () => _ctrl.setAllProviders(true),
                );
              }
              final provider = providers[index - 1];
              return tile(
                dialogContext,
                selected: !state.allProviders && state.provider?.id == provider.id,
                title: provider.displayName ?? provider.name ?? 'Unknown',
                // setProvider auto-searches if there is a query; otherwise no-op.
                onTap: () => _ctrl.setProvider(provider),
              );
            },
          ),
        ),
      ),
    );
  }

  void _showFilterPicker(BuildContext context, ISearchFilter filter) {
    final ctrl = _ctrl;
    void select(BuildContext dialogContext, String? value) {
      Navigator.pop(dialogContext);
      final next = Map<String, String>.from(ctrl.searchState.selectedFilters);
      if (value == null) {
        next.remove(filter.name);
      } else {
        next[filter.name ?? ''] = value;
      }
      ctrl.setSelectedFilters(next);
      _changed();
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        final none = !ctrl.searchState.selectedFilters.containsKey(filter.name);
        final primary = Theme.of(dialogContext).colorScheme.primary;
        return AlertDialog(
          title: Text(filter.label ?? filter.name ?? ''),
          content: SizedBox(
            width: 300,
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  leading: none
                      ? Icon(IconsaxPlusBold.tick_circle, color: primary)
                      : const Icon(IconsaxPlusLinear.filter_remove),
                  title: Text(dialogContext.localized.all),
                  selected: none,
                  onTap: () => select(dialogContext, null),
                ),
                const Divider(),
                ...?filter.options?.map((option) {
                  final isSelected = ctrl.searchState.selectedFilters[filter.name] == option.value;
                  return ListTile(
                    leading: isSelected ? Icon(IconsaxPlusBold.tick_circle, color: primary) : null,
                    title: Text(option.label ?? option.value ?? ''),
                    selected: isSelected,
                    onTap: () => select(dialogContext, option.value ?? ''),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Per-release results of [jellybotSearchControllerProvider] (one sliver): partial-failure line, cards with the
/// add flow, pagination, and the empty / no-results / error states.
class ProviderSearchResults extends ConsumerWidget {
  final bool hasQuery;
  final ValueChanged<MediaCategory> onCategoryTap;
  final ValueChanged<ProviderSearchItemDto> onAdd;

  /// Inset of the results from the page edges; 0 where the page already pads its content (Ajouter).
  final double horizontalPadding;

  const ProviderSearchResults({
    required this.hasQuery,
    required this.onCategoryTap,
    required this.onAdd,
    this.horizontalPadding = 16,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchState = ref.watch(jellybotSearchControllerProvider);
    final ctrl = ref.read(jellybotSearchControllerProvider.notifier);
    final controllerState = ctrl.searchState;
    final providers = ref.watch(jellybotProvidersProvider).value ?? const <IProvider>[];
    final allProvidersResult = ctrl.allProvidersResult;

    Widget searching() =>
        SliverList(delegate: SliverChildBuilderDelegate((context, _) => const SearchSkeletonCard(), childCount: 6));

    Widget noResults() => ctrl.isSearching
        ? searching()
        : SliverFillRemaining(
            child: SearchNoResultsState(
              onClearFilters: () => ctrl
                ..setSelectedFilters(const {})
                ..toggleExactMatch(false)
                ..setMinScore(null),
              hasActiveFilters: controllerState.activeFilterCount > 0,
            ),
          );

    return SliverMainAxisGroup(
      slivers: [
        // Above every result branch, the empty one included: a partial failure is never a bare "no results".
        if (allProvidersResult != null && allProvidersResult.failed > 0)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(horizontalPadding, 0, horizontalPadding, 8),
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
              if (!hasQuery) {
                return SliverFillRemaining(child: SearchEmptyState(onCategoryTap: onCategoryTap));
              }
              return noResults();
            }
            final items = response.items ?? const <ProviderSearchItemDto>[];
            if (items.isEmpty) {
              return noResults();
            }
            return SliverMainAxisGroup(
              slivers: [
                AdaptiveResultsView(
                  horizontalPadding: horizontalPadding,
                  items: items,
                  provider: controllerState.provider,
                  itemProviders: allProvidersResult?.hits
                      .map((hit) => providers.where((provider) => provider.id == hit.providerId).firstOrNull)
                      .toList(),
                  onAdd: onAdd,
                ),
                if ((response.totalPages ?? 0) > 1)
                  SliverToBoxAdapter(
                    child: _PaginationBar(
                      currentPage: response.currentPage ?? 0,
                      totalPages: response.totalPages ?? 0,
                      totalCount: response.totalCount ?? 0,
                      onJump: (p) => ctrl.search(page: p),
                    ),
                  ),
              ],
            );
          },
          loading: searching,
          error: (e, _) => SliverFillRemaining(
            child: SearchErrorState(message: e.toString(), onRetry: () => ctrl.search()),
          ),
        ),
      ],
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
