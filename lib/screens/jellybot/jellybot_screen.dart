import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/jellybot_notifications_provider.dart';
import 'package:fladder/providers/jellybot_tab_provider.dart';
import 'package:fladder/providers/notification_feed_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_add_view.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_my_adds_view.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/router_extension.dart';

/// JellyBot (spec §6): underline tabs Ajouter / Mes ajouts, notifications, and Administration for admins.
@RoutePage()
class JellybotScreen extends ConsumerWidget {
  const JellybotScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Users who can't add only get Mes ajouts (and the notifications).
    final canAdd = canAddTitles(ref.watch(jellybotCanAddProvider));
    final tab = canAdd ? ref.watch(jellybotActiveTabProvider) : JellybotTab.myAdds;
    final tabs = ref.read(jellybotActiveTabProvider.notifier);
    return NestedScaffold(
      body: Padding(
        padding: AdaptiveLayout.adaptivePadding(context).copyWith(top: MediaQuery.paddingOf(context).top + 8),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              JellybotTabsHeader(current: tab, onSelect: tabs.select, canAdd: canAdd),
              Expanded(
                child: IndexedStack(
                  index: tab.index,
                  children: [
                    JellybotAddView(onViewMyAdds: () => tabs.select(JellybotTab.myAdds)),
                    // Mounted only while shown: its 30 s refresh runs only then.
                    if (tab == JellybotTab.myAdds)
                      JellybotMyAddsView(onAdd: () => tabs.select(JellybotTab.add))
                    else
                      const SizedBox.shrink(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ajouter / Mes ajouts underline tabs (round 1 library header style), notifications and, for admins only, the
/// Administration link at the right.
class JellybotTabsHeader extends ConsumerWidget {
  final JellybotTab current;
  final ValueChanged<JellybotTab> onSelect;
  final bool canAdd;
  const JellybotTabsHeader({required this.current, required this.onSelect, this.canAdd = true, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isAdmin = ref.watch(userProvider.select((value) => value?.policy?.isAdministrator));
    // With the JellyMaktep plugin the inbox replaces JellyBot's notifications page.
    final inbox = watchNotificationFeedAvailable(ref);
    final unread = inbox
        ? ref.watch(notificationFeedProvider.select((value) => value.value?.unreadCount ?? 0))
        : ref.watch(jellybotUnreadNotificationsProvider).value ?? 0;
    final compact = AdaptiveLayout.layoutModeOf(context) == LayoutMode.single;

    final myAddsCount = ref.watch(jellybotMyAddsBadgeProvider);

    Widget tab(JellybotTab value, String label, {int count = 0}) {
      final selected = value == current;
      return Semantics(
        selected: selected,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(width: 3, color: selected ? scheme.primary : Colors.transparent)),
          ),
          child: TextButton(
            autofocus: false,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 52),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              foregroundColor: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              textStyle: theme.textTheme.titleLarge?.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
            ),
            onPressed: () => onSelect(value),
            child: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              offset: const Offset(14, -6),
              child: Text(label),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad) ?context.router.backButton(),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 16,
                  children: [
                    if (canAdd) tab(JellybotTab.add, l10n.jellybotTabAdd),
                    tab(JellybotTab.myAdds, l10n.jellybotTabMyAdds, count: myAddsCount),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: l10n.notifications,
              onPressed: () =>
                  context.router.push(inbox ? const NotificationInboxRoute() : const JellybotNotificationsRoute()),
              icon: Badge(
                isLabelVisible: unread > 0,
                child: Icon(unread > 0 ? IconsaxPlusBold.notification : IconsaxPlusLinear.notification),
              ),
            ),
            if (canSeeJellybotAdministration(isAdministrator: isAdmin))
              compact
                  ? IconButton(
                      tooltip: l10n.jellybotAdministration,
                      onPressed: () => context.router.push(const JellybotAdministrationRoute()),
                      icon: const Icon(IconsaxPlusLinear.setting_2),
                    )
                  : TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: scheme.onSurfaceVariant),
                      onPressed: () => context.router.push(const JellybotAdministrationRoute()),
                      icon: const Icon(IconsaxPlusLinear.setting_2, size: 18),
                      label: Text(l10n.jellybotAdministration),
                    ),
          ],
        ),
        Divider(height: 1, thickness: 1, color: scheme.outlineVariant.withAlpha(90)),
      ],
    );
  }
}
