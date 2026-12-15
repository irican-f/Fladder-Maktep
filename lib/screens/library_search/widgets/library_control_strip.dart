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
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

/// The library/search screen's one-row header (spec §6): type tabs (global search) or the item count (library)
/// on the left, the tools (sort, filters, clear, play all, grid/list) on the right, one thin divider under it.
/// On narrow widths the tools wrap onto a second line. In selection mode the tools become "{n} sélectionnés"
/// and [selectionActions].
/// On phones: tabs on their own row, then one never-wrapping row (sort left, filter + view icons right); the count
/// moves to the start of the results ([LibraryResultCount]).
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

    final phone = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
    final showCount = shouldShowResultCount(model, isGlobalSearch: isGlobalSearch);
    final count = Text(
      l10n.titlesCount(model.totalItemCount),
      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
    );
    final divider = Divider(
      height: 1,
      thickness: 1,
      indent: 0,
      endIndent: 0,
      color: theme.colorScheme.outlineVariant.withAlpha(90),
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
      if (phone) {
        // One line, never wraps: the sort label ellipsizes first. Clearing filters lives in the filter panel.
        tools = Row(
          spacing: 4,
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: SortMenu(uniqueKey: uniqueKey),
              ),
            ),
            IconButton(
              tooltip: l10n.filtersCount(filterCount),
              style: IconButton.styleFrom(minimumSize: const Size.square(44)),
              color: filterCount > 0 ? theme.colorScheme.primary : null,
              onPressed: openFilters,
              icon: Badge.count(
                count: filterCount,
                isLabelVisible: filterCount > 0,
                child: const Icon(IconsaxPlusLinear.filter),
              ),
            ),
            const _ViewTypeToggle(compact: true),
          ],
        );
      } else {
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
    }

    if (phone) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isGlobalSearch) SearchTypeTabs(uniqueKey: uniqueKey),
          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: tools),
          divider,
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
        divider,
      ],
    );
  }
}

/// Whether the "{n} titres" count shows: not while the first page loads, and not on an idle global search.
bool shouldShowResultCount(LibrarySearchModel model, {required bool isGlobalSearch}) {
  final resultCount = model.totalItemCount;
  return (!model.loading || resultCount > 0) &&
      !(isGlobalSearch && model.filters.searchQuery.isEmpty && resultCount == 0);
}

/// Phones only: the result count as small muted text at the start of the results (it leaves the control row).
class LibraryResultCount extends ConsumerWidget {
  final Key uniqueKey;
  final bool isGlobalSearch;
  const LibraryResultCount({required this.uniqueKey, required this.isGlobalSearch, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(librarySearchProvider(uniqueKey));
    if (!shouldShowResultCount(model, isGlobalSearch: isGlobalSearch)) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Padding(
      padding: AdaptiveLayout.adaptivePadding(context).copyWith(top: 0, bottom: 8),
      child: Text(
        context.localized.titlesCount(model.totalItemCount),
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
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
/// [compact] (phones): one icon button that switches grid ↔ list, showing and naming the target mode.
class _ViewTypeToggle extends ConsumerWidget {
  final bool compact;
  const _ViewTypeToggle({this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewType = ref.watch(libraryViewTypeProvider);
    final scheme = Theme.of(context).colorScheme;
    if (compact) {
      final target = viewType == LibraryViewTypes.list ? LibraryViewTypes.grid : LibraryViewTypes.list;
      return IconButton(
        tooltip: target.label(context),
        style: IconButton.styleFrom(minimumSize: const Size.square(44)),
        onPressed: () => ref.read(libraryViewTypeProvider.notifier).state = target,
        icon: Icon(target.icon),
      );
    }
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
/// On phones the row fades at a clipped edge and scrolls the selected tab into view when it changes.
class SearchTypeTabs extends ConsumerStatefulWidget {
  final Key uniqueKey;
  const SearchTypeTabs({required this.uniqueKey, super.key});

  @override
  ConsumerState<SearchTypeTabs> createState() => _SearchTypeTabsState();
}

class _SearchTypeTabsState extends ConsumerState<SearchTypeTabs> {
  final selectedKey = GlobalKey();
  ({bool start, bool end}) clipped = (start: false, end: false);

  Key get uniqueKey => widget.uniqueKey;

  bool onMetrics(ScrollMetrics metrics) {
    final next = (start: metrics.extentBefore > 0, end: metrics.extentAfter > 0);
    if (next != clipped) {
      setState(() => clipped = next);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(librarySearchProvider(uniqueKey).select((v) => v.typeTab), (_, _) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final tabContext = selectedKey.currentContext;
        if (tabContext != null && tabContext.mounted) {
          Scrollable.ensureVisible(tabContext, alignment: 0.5, duration: const Duration(milliseconds: 250));
        }
      });
    });
    final current = ref.watch(librarySearchProvider(uniqueKey).select((v) => v.typeTab));
    final libraries = ref.watch(librarySearchProvider(uniqueKey).select((v) => v.videoLibraries));
    final tabs = [
      SearchTypeTab.all,
      ...libraries.map((view) => SearchTypeTab.library(view.id)),
      SearchTypeTab.episodes,
      SearchTypeTab.people,
    ];
    final row = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 4,
        children: tabs.map((tab) {
          return UnderlineTab(
            key: tab == current ? selectedKey : null,
            selected: tab == current,
            label: searchTabLabel(context, tab, libraries),
            onPressed: () => ref.read(librarySearchProvider(uniqueKey).notifier).setTypeTab(tab),
          );
        }).toList(),
      ),
    );
    if (AdaptiveLayout.viewSizeOf(context) != ViewSize.phone) {
      return row;
    }
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) => onMetrics(notification.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) => onMetrics(notification.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            stops: const [0, 0.1, 0.9, 1],
            colors: [
              clipped.start ? Colors.transparent : Colors.white,
              Colors.white,
              Colors.white,
              clipped.end ? Colors.transparent : Colors.white,
            ],
          ).createShader(bounds),
          child: row,
        ),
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
