import 'package:material_ui/material_ui.dart';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/library_search/library_search_status.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/screens/library_search/widgets/library_filter_panel.dart';
import 'package:fladder/screens/library_search/widgets/library_views.dart';
import 'package:fladder/screens/library_search/widgets/sort_menu.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

/// The library/search screen's one-row header (spec §6): type tabs (global search) or the item count (library)
/// on the left, the tools (sort, filters, clear, play all, grid/list) on the right, one thin divider under it.
/// On narrow widths the tools wrap onto a second line. In selection mode the tools become "{n} sélectionnés"
/// and [selectionActions].
class LibraryControlStrip extends ConsumerWidget {
  final Key uniqueKey;
  final bool isGlobalSearch;
  final List<ItemAction> selectionActions;

  const LibraryControlStrip({
    required this.uniqueKey,
    required this.isGlobalSearch,
    required this.selectionActions,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(librarySearchProvider(uniqueKey));
    final notifier = ref.read(librarySearchProvider(uniqueKey).notifier);
    final l10n = context.localized;
    final theme = Theme.of(context);

    final resultCount = model.totalItemCount;
    // Idle global search (nothing typed, nothing shown): no "0 titre".
    final showCount =
        (!model.loading || resultCount > 0) &&
        !(isGlobalSearch && model.filters.searchQuery.isEmpty && resultCount == 0);
    final count = Text(
      l10n.titlesCount(resultCount),
      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );

    final Widget tools;
    if (model.selecteMode) {
      tools = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 4,
          children: [
            Text(l10n.selectedCount(model.selectedPosters.length), style: theme.textTheme.titleMedium),
            ...selectionActions.whereType<ItemActionButton>().map(
              (e) => TextButton.icon(onPressed: e.action, icon: e.icon, label: e.toLabel()),
            ),
          ],
        ),
      );
    } else {
      final filterCount = model.activeFilterCount;
      void openFilters() => openLibraryFilterPanel(context, uniqueKey: uniqueKey, isGlobalSearch: isGlobalSearch);
      tools = Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (isGlobalSearch && showCount) count,
          SortMenu(uniqueKey: uniqueKey),
          OutlinedButton.icon(
            style: _pillStyle(context, active: filterCount > 0),
            onPressed: openFilters,
            icon: const Icon(IconsaxPlusLinear.filter, size: 18),
            label: Text(l10n.filtersCount(filterCount)),
          ),
          if (model.hasActiveFilters)
            OutlinedButton.icon(
              style: _pillStyle(context),
              onPressed: notifier.clearAllFilters,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: Text(l10n.clearFilters),
            ),
          const _ViewTypeToggle(),
        ],
      );
    }

    // Always two children so the tools stay on the right even with no count yet (spaceBetween).
    final Widget leading = isGlobalSearch
        ? SearchTypeTabs(uniqueKey: uniqueKey)
        : (showCount ? count : const SizedBox.shrink());

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // spaceBetween: one line = tabs left, tools right; wrapped = each line starts at the left edge.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 8,
          spacing: 16,
          children: [leading, tools],
        ),
        Divider(
          height: 1,
          thickness: 1,
          indent: 0,
          endIndent: 0,
          color: theme.colorScheme.outlineVariant.withAlpha(90),
        ),
      ],
    );
  }
}

/// Outlined pill matching the sort control's height (40) and radius (20); accent-tinted when [active].
/// Keeps the theme's focus ring: focused → 3 px ring, otherwise a thin outline.
ButtonStyle _pillStyle(BuildContext context, {bool active = false}) {
  final scheme = Theme.of(context).colorScheme;
  return OutlinedButton.styleFrom(
    shape: const StadiumBorder(),
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    foregroundColor: active ? scheme.primary : scheme.onSurface,
    backgroundColor: active ? scheme.primary.withAlpha(30) : null,
  ).copyWith(
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(width: 3, color: scheme.onPrimaryContainer)
          : BorderSide(color: active ? scheme.primary : scheme.outlineVariant),
    ),
  );
}

/// Grid / list as two joined icon segments, same shape as the sort control (spec §6).
class _ViewTypeToggle extends ConsumerWidget {
  const _ViewTypeToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewType = ref.watch(libraryViewTypeProvider);
    final scheme = Theme.of(context).colorScheme;
    const radius = Radius.circular(20);

    Widget segment(LibraryViewTypes type, String tooltip, BorderRadius borderRadius) {
      final selected = viewType == type;
      return Semantics(
        selected: selected,
        child: IconButton(
          tooltip: tooltip,
          isSelected: selected,
          onPressed: () => ref.read(libraryViewTypeProvider.notifier).state = type,
          style: IconButton.styleFrom(
            fixedSize: const Size(48, 40),
            minimumSize: const Size(48, 40),
            shape: RoundedRectangleBorder(borderRadius: borderRadius),
            backgroundColor: selected ? scheme.secondaryContainer : scheme.secondaryContainer.withAlpha(80),
            foregroundColor: selected ? scheme.primary : scheme.onSurfaceVariant,
          ),
          icon: Icon(type.icon, size: 20),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        segment(LibraryViewTypes.grid, context.localized.grid, const BorderRadius.horizontal(left: radius)),
        segment(LibraryViewTypes.list, context.localized.list, const BorderRadius.horizontal(right: radius)),
      ],
    );
  }
}

/// Type tabs for the global search screen only (spec §6): Tout · Films · Séries · Épisodes · Personnes.
/// Text tabs: the active one in the accent colour over a 3 px accent underline, the others muted.
class SearchTypeTabs extends ConsumerWidget {
  final Key uniqueKey;
  const SearchTypeTabs({required this.uniqueKey, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(librarySearchProvider(uniqueKey).select((v) => v.typeTab));
    final libraries = ref.watch(librarySearchProvider(uniqueKey).select((v) => v.videoLibraries));
    final tabs = [
      SearchTypeTab.all,
      ...libraries.map((view) => SearchTypeTab.library(view.id)),
      SearchTypeTab.episodes,
      SearchTypeTab.people,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 4,
        children: tabs.map((tab) {
          return UnderlineTab(
            selected: tab == current,
            label: searchTabLabel(context, tab, libraries),
            onPressed: () => ref.read(librarySearchProvider(uniqueKey).notifier).setTypeTab(tab),
          );
        }).toList(),
      ),
    );
  }
}

/// One type tab: the active one in the accent colour over a 3 px accent underline, the others muted.
/// Shared by the global search and the JellyBot Ajouter page.
class UnderlineTab extends StatelessWidget {
  final bool selected;
  final String label;
  final VoidCallback onPressed;
  const UnderlineTab({required this.selected, required this.label, required this.onPressed, super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(width: 3, color: selected ? scheme.primary : Colors.transparent)),
        ),
        child: TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 44),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            foregroundColor: selected ? scheme.primary : scheme.onSurfaceVariant,
            textStyle: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 15),
          ),
          onPressed: onPressed,
          child: Text(label),
        ),
      ),
    );
  }
}

/// A global search tab's label: a library tab is named after its library.
String searchTabLabel(BuildContext context, SearchTypeTab tab, List<ViewModel> libraries) {
  final l10n = context.localized;
  return switch (tab.kind) {
    SearchTabKind.all => l10n.searchTabAll,
    SearchTabKind.library => libraries.firstWhereOrNull((view) => view.id == tab.libraryId)?.name ?? '',
    SearchTabKind.episodes => l10n.searchTabEpisodes,
    SearchTabKind.people => l10n.searchTabPeople,
  };
}
