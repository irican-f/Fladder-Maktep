import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/library_search/sort_direction_label.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/providers/reviews_provider.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

/// Spec §6 "Sort control": `[Trier : {option} ▾]` joined to the one-press direction button.
/// The menu is the app's shared item-action popup menu, so it looks like every other menu.
class SortMenu extends ConsumerWidget {
  final Key uniqueKey;
  const SortMenu({required this.uniqueKey, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final option = ref.watch(librarySearchProvider(uniqueKey).select((v) => v.filters.sortingOption));
    final order = ref.watch(librarySearchProvider(uniqueKey).select((v) => v.filters.sortOrder));
    final notifier = ref.read(librarySearchProvider(uniqueKey).notifier);
    // Ma note: single libraries with the JellyMaktep plugin only.
    final myScore =
        watchReviewsAvailable(ref) && ref.watch(librarySearchProvider(uniqueKey).select((v) => v.reviewLibrary != null));
    final l10n = context.localized;
    final direction = sortDirectionLabel(option, order, l10n);
    final flipped = order == SortingOrder.ascending ? SortingOrder.descending : SortingOrder.ascending;

    void pick(SortingOptions picked) {
      if (picked == option) {
        notifier.setSortOrder(flipped);
      } else {
        notifier.setSorting(picked, naturalOrder(picked));
      }
    }

    ItemActionButton item(SortingOptions value, {String? hint}) => ItemActionButton(
      selected: value == option,
      icon: value == option ? const Icon(Icons.check_rounded) : const SizedBox(width: 24),
      label: Semantics(
        selected: value == option,
        child: Text.rich(
          TextSpan(
            text: value.label(context),
            children: [if (hint != null) TextSpan(text: '  $hint', style: Theme.of(context).textTheme.bodySmall)],
          ),
        ),
      ),
      action: () => pick(value),
    );

    // The shared kit has no labelled divider: a group title is a disabled (unfocusable) item under a divider.
    PopupMenuEntry header(String label) =>
        PopupMenuItem(enabled: false, height: 32, child: Text(label, style: Theme.of(context).textTheme.labelLarge));

    List<PopupMenuEntry> group(String label, List<ItemAction> actions) => [
      header(label),
      ...actions.popupMenuItems(useIcons: true),
    ];

    Future<void> open(BuildContext buttonContext) async {
      final button = buttonContext.findRenderObject()! as RenderBox;
      final overlay = Navigator.of(buttonContext).overlay!.context.findRenderObject()! as RenderBox;
      final position = RelativeRect.fromRect(
        Rect.fromPoints(
          button.localToGlobal(button.size.bottomLeft(Offset.zero), ancestor: overlay),
          button.localToGlobal(button.size.bottomRight(Offset.zero), ancestor: overlay),
        ),
        Offset.zero & overlay.size,
      );
      await showMenu(
        context: buttonContext,
        position: position,
        items: [
          ...group(l10n.sortGroupUseful, [
            item(SortingOptions.sortName),
            item(SortingOptions.dateAdded),
            item(SortingOptions.releaseDate),
            item(SortingOptions.communityRating),
            item(SortingOptions.criticRating),
          ]),
          ItemActionDivider().toPopupMenuItem(),
          ...group(l10n.sortGroupForMe, [
            item(SortingOptions.datePlayed),
            item(SortingOptions.playCount),
            item(SortingOptions.favorite),
            if (myScore) item(SortingOptions.myScore),
          ]),
          ItemActionDivider().toPopupMenuItem(),
          ...group(l10n.sortGroupOther, [
            item(SortingOptions.runTime),
            item(SortingOptions.dateLastContentAdded, hint: l10n.searchTabSeries.toLowerCase()),
            item(SortingOptions.parentalRating),
            item(SortingOptions.folders),
            item(SortingOptions.random),
          ]),
        ],
      );
    }

    const radius = Radius.circular(20);
    // Phones: 44 px touch targets; a long option label ellipsizes instead of pushing the row.
    final minimumSize = AdaptiveLayout.maybeOf(context)?.data.viewSize == ViewSize.phone ? const Size(0, 44) : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Builder(
            builder: (buttonContext) => FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: minimumSize,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: radius)),
              ),
              onPressed: () => open(buttonContext),
              child: Text('${l10n.sortByValue(option.label(context))} ▾', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
        const SizedBox(width: 2),
        Semantics(
          button: true,
          label: l10n.flipSortDirection(direction),
          excludeSemantics: true,
          onTap: () => notifier.setSortOrder(flipped),
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              minimumSize: minimumSize,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: radius)),
            ),
            onPressed: () => notifier.setSortOrder(flipped),
            icon: Icon(
              order == naturalOrder(option) ? IconsaxPlusLinear.arrow_down : IconsaxPlusLinear.arrow_up,
              size: 18,
            ),
            label: Text(direction),
          ),
        ),
      ],
    );
  }
}
