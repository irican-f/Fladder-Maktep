import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/providers/jellybot_admin_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/jellybot/widgets/jellybot_admin_lock.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/settings_scaffold.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/theme_extensions.dart';

/// JellyBot's Administration (admins only): today's menu of links, downloads, providers, API clients, live TV source
/// and settings, opened from the link at the right of the Ajouter / Mes ajouts tabs.
@RoutePage()
class JellybotAdministrationScreen extends ConsumerStatefulWidget {
  const JellybotAdministrationScreen({super.key});

  @override
  ConsumerState<JellybotAdministrationScreen> createState() => _JellybotAdministrationScreenState();
}

class _JellybotAdministrationScreenState extends ConsumerState<JellybotAdministrationScreen> {
  final scrollController = ScrollController();

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(userProvider.select((value) => value?.policy?.isAdministrator));
    if (!canSeeJellybotAdministration(isAdministrator: isAdmin)) {
      return const JellybotAdminLock();
    }
    return AutoTabsRouter(
      builder: (context, content) {
        checkForNullIndex(context);
        return PopScope(
          canPop: context.tabsRouter.activeIndex == 0 || AdaptiveLayout.layoutModeOf(context) == LayoutMode.dual,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) {
              context.tabsRouter.setActiveIndex(0);
            }
          },
          child: AdaptiveLayout.layoutModeOf(context) == LayoutMode.single
              ? Card(elevation: 0, child: Stack(children: [_leftPane(context), content]))
              : Row(
                  mainAxisSize: MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 2, child: _leftPane(context)),
                    Expanded(flex: 3, child: content),
                  ],
                ),
        );
      },
    );
  }

  void checkForNullIndex(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final currentIndex = context.tabsRouter.activeIndex;
      if (AdaptiveLayout.layoutModeOf(context) == LayoutMode.dual && currentIndex == 0) {
        context.tabsRouter.setActiveIndex(1);
      }
    });
  }

  Widget _leftPane(BuildContext context) {
    void navigateTo(PageRouteInfo route) => context.tabsRouter.navigate(route);

    bool containsRoute(PageRouteInfo route) =>
        AdaptiveLayout.layoutModeOf(context) == LayoutMode.dual && context.tabsRouter.current.name == route.routeName;

    return Padding(
      padding: EdgeInsets.only(left: AdaptiveLayout.of(context).sideBarWidth),
      child: Container(
        color: context.colors.surface,
        child: SettingsScaffold(
          label: context.localized.jellybotAdministration,
          scrollController: scrollController,
          showBackButtonNested: true,
          items: [
            SettingsListTile(
              label: Text(context.localized.jellybotProviderSearch),
              autoFocus: true,
              subLabel: Text(context.localized.jellybotProviderSearchDesc),
              selected: containsRoute(JellybotProviderSearchRoute()),
              icon: IconsaxPlusLinear.search_normal,
              onTap: () => navigateTo(JellybotProviderSearchRoute()),
            ),
            SettingsListTile(
              label: Text(context.localized.jellybotCrawlLinks),
              subLabel: Text(context.localized.jellybotCrawlLinksDesc),
              selected: containsRoute(const JellybotCrawlLinksRoute()),
              icon: IconsaxPlusLinear.link_21,
              onTap: () => navigateTo(const JellybotCrawlLinksRoute()),
            ),
            SettingsListTile(
              label: Text(context.localized.jellybotDownloads),
              subLabel: Text(context.localized.jellybotDownloadsDesc),
              selected: containsRoute(const JellybotDownloadsRoute()),
              icon: IconsaxPlusLinear.arrow_down_2,
              onTap: () => navigateTo(const JellybotDownloadsRoute()),
            ),
            SettingsListTile(
              label: Text(context.localized.jellybotApiClients),
              subLabel: Text(context.localized.jellybotApiClientsDesc),
              selected: containsRoute(const JellybotApiClientsRoute()),
              icon: IconsaxPlusLinear.cloud,
              onTap: () => navigateTo(const JellybotApiClientsRoute()),
            ),
            SettingsListTile(
              label: Text(context.localized.jellybotProvidersManage),
              subLabel: Text(context.localized.jellybotProvidersManageDesc),
              selected: containsRoute(const JellybotProvidersRoute()),
              icon: IconsaxPlusLinear.global_edit,
              onTap: () => navigateTo(const JellybotProvidersRoute()),
            ),
            if (ref.watch(jellybotHasLiveTvSourceProvider).value ?? false)
              SettingsListTile(
                label: Text(context.localized.jellybotLiveTvSource),
                subLabel: Text(context.localized.jellybotLiveTvSourceDesc),
                selected: containsRoute(const JellybotLiveTvSourceRoute()),
                icon: IconsaxPlusLinear.monitor,
                onTap: () => navigateTo(const JellybotLiveTvSourceRoute()),
              ),
            SettingsListTile(
              label: Text(context.localized.jellybotAdmin),
              subLabel: Text(context.localized.jellybotAdminDesc),
              selected: containsRoute(const JellybotAdminRoute()),
              icon: IconsaxPlusLinear.setting_2,
              onTap: () => navigateTo(const JellybotAdminRoute()),
            ),
          ],
        ),
      ),
    );
  }
}
