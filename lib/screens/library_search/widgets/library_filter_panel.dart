import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/reviews_provider.dart';
import 'package:fladder/screens/seerr/widgets/seerr_filter_dialogs.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/map_bool_helper.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';
import 'package:fladder/widgets/shared/modal_side_sheet.dart';

/// Opens the filter panel: a right-side sheet over the still-visible grid, a bottom sheet on phones (spec §6).
/// Every change applies live; the screen refreshes on its own when the filters change.
Future<void> openLibraryFilterPanel(BuildContext context, {required Key uniqueKey, required bool isGlobalSearch}) {
  final body = _FilterPanelBody(uniqueKey: uniqueKey, isGlobalSearch: isGlobalSearch);
  if (AdaptiveLayout.viewSizeOf(context) == ViewSize.phone) {
    return showBottomSheetPill(
      context: context,
      content: (context, scrollController) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(),
          body,
          _PanelFooter(uniqueKey: uniqueKey),
        ],
      ),
    );
  }
  return showModalSideSheet(
    context,
    header: _PanelHeader(),
    addDivider: true,
    content: SingleChildScrollView(child: body),
    actions: [Expanded(child: _PanelFooter(uniqueKey: uniqueKey))],
  );
}

class _PanelHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 16),
      child: Row(
        children: [
          Expanded(child: Text(context.localized.filter(2), style: Theme.of(context).textTheme.titleLarge)),
          IconButton(
            autofocus: true,
            tooltip: context.localized.close,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _PanelFooter extends ConsumerWidget {
  final Key uniqueKey;
  const _PanelFooter({required this.uniqueKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(librarySearchProvider(uniqueKey));
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        spacing: 12,
        children: [
          OutlinedButton(
            onPressed: model.hasActiveFilters
                ? ref.read(librarySearchProvider(uniqueKey).notifier).clearAllFilters
                : null,
            child: Text(context.localized.clearFilters),
          ),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.localized.showResultsCount(model.totalItemCount)),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPanelBody extends ConsumerWidget {
  final Key uniqueKey;
  final bool isGlobalSearch;
  const _FilterPanelBody({required this.uniqueKey, required this.isGlobalSearch});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(librarySearchProvider(uniqueKey));
    final notifier = ref.read(librarySearchProvider(uniqueKey).notifier);
    final filters = model.filters;
    final l10n = context.localized;

    Widget itemFilterChip(ItemFilter filter, String label) {
      final on = filters.itemFilters[filter] == true;
      return FilterChip(
        label: Text(label),
        selected: on,
        onSelected: (_) => notifier.setFilters(filters.itemFilters.setKey(filter, !on, addIfNotExists: true)),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Group(
            title: l10n.filterGroupState,
            children: [
              FilterChip(
                label: Text(l10n.favorites),
                selected: filters.favourites == true,
                onSelected: (value) => notifier.setFavourites(value ? true : null),
              ),
              itemFilterChip(ItemFilter.isplayed, l10n.filterWatched),
              itemFilterChip(ItemFilter.isunplayed, l10n.filterUnwatched),
              itemFilterChip(ItemFilter.isresumable, l10n.filterInProgress),
              if (watchReviewsAvailable(ref) && model.reviewLibrary != null)
                for (final (value, label) in [(true, l10n.filterRatedByMe), (false, l10n.filterNotRatedYet)])
                  FilterChip(
                    label: Text(label),
                    selected: filters.rated == value,
                    onSelected: (on) => notifier.setRated(on ? value : null),
                  ),
            ],
          ),
          if (filters.genres.isNotEmpty)
            _Group(title: l10n.genre(2), children: _toggleChips(filters.genres, (e) => e, notifier.toggleGenre)),
          if (filters.years.isNotEmpty)
            _Group(
              title: l10n.year(2),
              children: [
                FilterChip(
                  label: Text(yearLabel(context, model.yearRange)),
                  selected: model.yearRange.$1 != null || model.yearRange.$2 != null,
                  onSelected: (_) => openYearDialog(
                    context,
                    notifier.setYearsRange,
                    model.yearRange,
                    fullYearRange: model.availableYearRange,
                  ),
                ),
              ],
            ),
          if (filters.officialRatings.isNotEmpty)
            _CollapsedGroup(
              title: l10n.parentalRating,
              children: _toggleChips(filters.officialRatings, (e) => e, notifier.toggleRatings),
            ),
          if (filters.studios.isNotEmpty)
            _CollapsedGroup(
              title: l10n.studio(2),
              children: _toggleChips(filters.studios, (e) => e.name, notifier.toggleStudio),
            ),
          if (model.panelTags.isNotEmpty)
            _CollapsedGroup(
              title: l10n.label(2),
              children: _toggleChips(model.panelTags, (e) => e, notifier.toggleTag),
            ),
          _CollapsedGroup(
            title: l10n.filterGroupAdvanced,
            children: [
              SwitchListTile(
                title: Text(l10n.includeSubfolders),
                value: filters.recursive == true,
                onChanged: (_) => notifier.toggleRecursive(),
              ),
              SwitchListTile(
                title: Text(l10n.showEmptyItems),
                value: !filters.hideEmptyShows,
                onChanged: (_) => notifier.toggleEmptyShows(),
              ),
              _Group(
                title: l10n.groupByLabel,
                children: GroupBy.values
                    .map(
                      (group) => ChoiceChip(
                        label: Text(group.value(context)),
                        selected: filters.groupBy == group,
                        onSelected: (_) => notifier.setGroupBy(group),
                      ),
                    )
                    .toList(),
              ),
              if (model.folderOverwrite.isEmpty && model.views.isNotEmpty)
                _Group(title: l10n.library(2), children: _toggleChips(model.views, (e) => e.name, notifier.toggleView))
              else if (model.folderOverwrite.length > 1)
                _Group(
                  title: l10n.mediaTypeFolder(2),
                  children: _toggleChips(
                    model.folderOverwrite,
                    (e) => e.name,
                    (e) => notifier.setFolderOverwrite(model.folderOverwrite.toggleKey(e)),
                  ),
                ),
              if (!isGlobalSearch && filters.types.isNotEmpty)
                _Group(
                  title: l10n.type(2),
                  children: _toggleChips<FladderItemType>(filters.types, (e) => e.label(l10n), notifier.toggleType),
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  List<Widget> _toggleChips<T>(Map<T, bool> items, String Function(T) label, void Function(T) toggle) => items.entries
      .map((e) => FilterChip(label: Text(label(e.key)), selected: e.value, onSelected: (_) => toggle(e.key)))
      .toList();
}

class _Group extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Group({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          Wrap(spacing: 8, runSpacing: 8, children: children),
        ],
      ),
    );
  }
}

class _CollapsedGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _CollapsedGroup({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final isWrapChips = children.every((e) => e is FilterChip);
    return ExpansionTile(
      title: Text(title),
      childrenPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: isWrapChips ? [Wrap(spacing: 8, runSpacing: 8, children: children)] : children,
    );
  }
}
