import 'package:material_ui/material_ui.dart';

import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/navigation_scaffold/components/destination_model.dart';

/// More buttons than this, and the last one is "Plus", which opens the side menu.
const phoneBarSize = 5;

/// The order of the buttons, which is also who keeps one when there are too many. Notifications, whose count must be
/// seen, is among the first four.
const _order = [
  HomeTabs.dashboard,
  HomeTabs.books,
  HomeTabs.jellybot,
  HomeTabs.notifications,
  HomeTabs.favorites,
  HomeTabs.sync,
  HomeTabs.jellybotLiveTv,
  HomeTabs.myReviews,
  HomeTabs.friends,
];

/// The buttons of a phone's bottom bar, among the [tabs] of the menu. The others are behind "Plus".
({List<HomeTabs> shown, bool hasMore}) phoneBarTabs(List<HomeTabs> tabs) {
  final hasMore = tabs.length > phoneBarSize;
  return (
    shown: _order.where(tabs.contains).take(hasMore ? phoneBarSize - 1 : phoneBarSize).toList(),
    hasMore: hasMore,
  );
}

/// Those buttons. "Regarder ensemble", which has no page, is only in the menu.
List<Widget> phoneBarButtons(
  List<DestinationModel> destinations,
  String? currentRouteName, {
  required VoidCallback openMenu,
}) {
  final byTab = {
    for (final tab in HomeTabs.values)
      for (final destination in destinations)
        if (destination.route?.routeName == tab.route.routeName) tab: destination,
  };
  final (:shown, :hasMore) = phoneBarTabs(byTab.keys.toList());
  bool isOpen(HomeTabs tab) => tab.route.routeName == currentRouteName;
  final hidden = byTab.keys.where((tab) => !shown.contains(tab));
  return [
    for (final tab in shown) _BarButton(byTab[tab]!, selected: isOpen(tab)),
    if (hasMore)
      _MoreButton(
        selected: hidden.any(isOpen),
        // The downloads under way, when their entry is in the menu.
        badge: hidden.contains(HomeTabs.sync) ? byTab[HomeTabs.sync]?.badge : null,
        onPressed: openMenu,
      ),
  ];
}

class _BarButton extends StatelessWidget {
  final DestinationModel destination;
  final bool selected;
  const _BarButton(this.destination, {required this.selected});

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      label: destination.label,
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: kMinInteractiveDimension),
        child: destination.toNavigationButton(selected, false, false),
      ),
    ),
  );
}

class _MoreButton extends StatelessWidget {
  final bool selected;
  final Widget? badge;
  final VoidCallback onPressed;
  const _MoreButton({required this.selected, required this.onPressed, this.badge});

  @override
  Widget build(BuildContext context) => _BarButton(
    DestinationModel(
      label: context.localized.navigationMore,
      icon: const Icon(IconsaxPlusLinear.menu),
      selectedIcon: const Icon(IconsaxPlusBold.menu),
      badge: badge,
      action: onPressed,
    ),
    selected: selected,
  );
}

/// The Back key closes the open menu before it leaves the page under it, as the gesture does.
class CloseMenuOnBack extends StatelessWidget {
  final Widget child;
  const CloseMenuOnBack({required this.child, super.key});

  @override
  Widget build(BuildContext context) => BackButtonListener(
    onBackButtonPressed: () async {
      final scaffold = Scaffold.maybeOf(context);
      final isOpen = scaffold?.isDrawerOpen ?? false;
      if (isOpen) {
        scaffold?.closeDrawer();
      }
      return isOpen;
    },
    child: child,
  );
}
