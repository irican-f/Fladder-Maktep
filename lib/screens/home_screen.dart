import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/settings/client_settings_model.dart';
import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/dashboard_mode_provider.dart';
import 'package:fladder/providers/friends_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/jellybot_notifications_provider.dart';
import 'package:fladder/providers/notification_feed_provider.dart';
import 'package:fladder/providers/reviews_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/syncplay/syncplay_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/providers/window_title_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/routes/jellybot_guard.dart';
import 'package:fladder/screens/notifications/notification_inbox_page.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/global_hotkeys.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/string_extensions.dart';
import 'package:fladder/widgets/keyboard/slide_in_keyboard.dart';
import 'package:fladder/widgets/navigation_scaffold/components/adaptive_fab.dart';
import 'package:fladder/widgets/navigation_scaffold/components/destination_model.dart';
import 'package:fladder/widgets/navigation_scaffold/navigation_scaffold.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';
import 'package:fladder/widgets/syncplay/syncplay_utils.dart';

enum HomeTabs {
  dashboard,
  books,
  favorites,
  sync,
  jellybot,
  myReviews,
  notifications,
  friends,
  jellybotLiveTv;

  const HomeTabs();

  IconData get icon => switch (this) {
    HomeTabs.dashboard => IconsaxPlusLinear.home_1,
    HomeTabs.books => IconsaxPlusLinear.book_1,
    HomeTabs.favorites => IconsaxPlusLinear.heart,
    HomeTabs.sync => IconsaxPlusLinear.cloud,
    HomeTabs.jellybot => IconsaxPlusLinear.import_3,
    HomeTabs.myReviews => IconsaxPlusLinear.star_1,
    HomeTabs.notifications => IconsaxPlusLinear.notification,
    HomeTabs.friends => IconsaxPlusLinear.profile_2user,
    HomeTabs.jellybotLiveTv => IconsaxPlusLinear.monitor,
  };

  IconData get selectedIcon => switch (this) {
    HomeTabs.dashboard => IconsaxPlusBold.home_1,
    HomeTabs.books => IconsaxPlusBold.book_1,
    HomeTabs.favorites => IconsaxPlusBold.heart,
    HomeTabs.sync => IconsaxPlusBold.cloud,
    HomeTabs.jellybot => IconsaxPlusBold.import_3,
    HomeTabs.myReviews => IconsaxPlusBold.star_1,
    HomeTabs.notifications => IconsaxPlusBold.notification,
    HomeTabs.friends => IconsaxPlusBold.profile_2user,
    HomeTabs.jellybotLiveTv => IconsaxPlusBold.monitor,
  };

  PageRouteInfo get route => switch (this) {
    HomeTabs.dashboard => const DashboardRoute(),
    HomeTabs.books => const BooksHomeRoute(),
    HomeTabs.favorites => const FavouritesRoute(),
    HomeTabs.sync => const SyncedRoute(),
    HomeTabs.jellybot => const JellybotRoute(),
    HomeTabs.myReviews => const MyReviewsRoute(),
    HomeTabs.notifications => const NotificationInboxRoute(),
    HomeTabs.friends => const FriendsRoute(),
    HomeTabs.jellybotLiveTv => const JellybotLiveTvChannelsRoute(),
  };

  Future navigate(BuildContext context) {
    final route = this.route;
    // The first page is Livres when the app opened on it.
    context.router
        .innerRouterOf<StackRouter>(HomeRoute.name)
        ?.popUntil(
          (page) => page.isFirst || page.settings.name == DashboardRoute.name || page.settings.name == route.routeName,
        );
    return context.router.navigate(route);
  }

  String label(BuildContext context) => switch (this) {
    HomeTabs.dashboard => context.localized.dashboard,
    HomeTabs.books => context.localized.bookTab,
    HomeTabs.favorites => context.localized.favorites,
    HomeTabs.sync => context.localized.sync,
    HomeTabs.jellybot => context.localized.jellybot,
    HomeTabs.myReviews => context.localized.myReviews,
    HomeTabs.notifications => context.localized.notifications,
    HomeTabs.friends => context.localized.friends,
    HomeTabs.jellybotLiveTv => context.localized.liveTv,
  };
}

final Set<GlobalHotKeys> _allGlobalHotKeys = Set<GlobalHotKeys>.unmodifiable(GlobalHotKeys.values);

@RoutePage()
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final HeroController _heroController = HeroController();

  Future<void> _showDashboardSwitcher(BuildContext context, WidgetRef ref) async {
    void switchDashboard(PageRouteInfo route) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.router.navigate(route);
        }
      });
    }

    await showBottomSheetPill(
      context: context,
      content: (sheetContext, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(IconsaxPlusLinear.home_1),
              title: Text(sheetContext.localized.dashboard),
              onTap: () {
                Navigator.of(sheetContext).pop();
                ref.read(musicDashboardModeProvider.notifier).state = false;
                ref.read(windowTitleProvider.notifier).refreshTitle();
                switchDashboard(const DashboardRoute());
              },
            ),
            ListTile(
              leading: const Icon(IconsaxPlusLinear.music),
              title: Text(context.localized.musicDashboard),
              onTap: () {
                Navigator.of(sheetContext).pop();
                ref.read(musicDashboardModeProvider.notifier).state = true;
                ref.read(windowTitleProvider.notifier).refreshTitle();
                switchDashboard(const DashboardRoute());
              },
            ),
          ],
        );
      },
    );
  }

  /// Of the pages the user chose: an account without books is always on the Accueil, which says nothing.
  void _rememberPage(String page) {
    final isBooks = page == BooksHomeRoute.name;
    if ((isBooks || page == DashboardRoute.name) && ref.read(showsBooksPageProvider)) {
      Future.microtask(() {
        if (mounted) ref.read(lastPageIsBooksProvider.notifier).remember(isBooks);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canDownload = ref.watch(showSyncButtonProviderProvider);
    final isMusicDashboardMode = ref.watch(musicDashboardModeProvider);
    // Admin "popup" messages: on open (first load) and live (the plugin's websocket signal reloads the feed).
    ref.listen(notificationFeedProvider, (_, next) => showNextPopup(context, ref, next.value));
    // Its pages go with it: another account, or the admin took it away.
    ref.listen(hasJellybotProvider, (had, has) {
      final pages = context.router.innerRouterOf<StackRouter>(HomeRoute.name)?.stack ?? const [];
      if (had == true && !has && pages.any((page) => jellybotRoutes.contains(page.name))) {
        HomeTabs.dashboard.navigate(context);
        sayNotOnThisServer(ref);
      }
    });
    final showsBooks =
        ref.watch(showsBooksPageProvider) ||
        // Opened on it, before the libraries are known.
        ref.watch(opensOnBooksProvider) && ref.watch(viewsProvider.select((value) => value.views.isEmpty));
    final destinations = HomeTabs.values
        .map((e) {
          switch (e) {
            case HomeTabs.dashboard:
              return DestinationModel(
                label: context.localized.navigationDashboard,
                icon: Icon(isMusicDashboardMode ? IconsaxPlusLinear.music_square : IconsaxPlusLinear.home_1),
                selectedIcon: Icon(isMusicDashboardMode ? IconsaxPlusBold.music_square : IconsaxPlusBold.home_1),
                route: const DashboardRoute(),
                action: () => e.navigate(context),
                onLongPress: () => _showDashboardSwitcher(context, ref),
                onSecondaryTapDown: (_) => _showDashboardSwitcher(context, ref),
                floatingActionButton: AdaptiveFab(
                  context: context,
                  title: context.localized.search,
                  key: const Key('Search'),
                  onPressed: () => context.router.navigate(LibrarySearchRoute()),
                  child: const Icon(IconsaxPlusLinear.search_normal_1),
                ),
              );
            case HomeTabs.books:
              if (showsBooks) {
                return DestinationModel(
                  label: e.label(context),
                  icon: Icon(e.icon),
                  selectedIcon: Icon(e.selectedIcon),
                  route: e.route,
                  action: () => e.navigate(context),
                  // On a phone the search is at the top of the page.
                  floatingActionButton:
                      AdaptiveLayout.viewSizeOf(context) == ViewSize.phone &&
                          (ref.watch(jellybotKnowsBooksProvider).value ?? false)
                      ? AdaptiveFab(
                          context: context,
                          title: context.localized.booksAdd,
                          key: const Key('AddBook'),
                          onPressed: () => context.router.navigate(JellybotAddRoute(books: true)),
                          child: const Icon(IconsaxPlusLinear.add),
                        )
                      : AdaptiveFab(
                          context: context,
                          title: context.localized.search,
                          key: const Key('Search'),
                          onPressed: () => context.router.navigate(LibrarySearchRoute()),
                          child: const Icon(IconsaxPlusLinear.search_normal_1),
                        ),
                );
              }
            case HomeTabs.favorites:
              return DestinationModel(
                label: context.localized.navigationFavorites,
                icon: Icon(e.icon),
                selectedIcon: Icon(e.selectedIcon),
                route: const FavouritesRoute(),
                floatingActionButton: AdaptiveFab(
                  context: context,
                  title: context.localized.filter(0),
                  key: Key(e.name.capitalize()),
                  onPressed: () => context.router.navigate(LibrarySearchRoute(favourites: true)),
                  child: const Icon(IconsaxPlusLinear.heart_search),
                ),
                action: () => e.navigate(context),
              );
            case HomeTabs.sync:
              if (canDownload && !kIsWeb) {
                return DestinationModel(
                  label: context.localized.navigationSync,
                  icon: Icon(e.icon),
                  badge: Consumer(
                    builder: (context, ref, child) {
                      final length = ref.watch(activeDownloadTasksProvider.select((value) => value.length));
                      return length != 0
                          ? CircleAvatar(radius: 10, child: FittedBox(child: Text(length.toString())))
                          : const SizedBox.shrink();
                    },
                  ),
                  selectedIcon: Icon(e.selectedIcon),
                  route: const SyncedRoute(),
                  action: () => e.navigate(context),
                );
              }
            case HomeTabs.jellybot:
              if (ref.watch(hasJellybotProvider)) {
                return DestinationModel(
                  label: context.localized.jellybot,
                  icon: _JellybotTabIcon(e.icon),
                  selectedIcon: _JellybotTabIcon(e.selectedIcon),
                  route: const JellybotRoute(),
                  action: () => e.navigate(context),
                );
              }
            case HomeTabs.myReviews:
              // Only with the JellyMaktep plugin; independent of JellyBot.
              if (watchReviewsAvailable(ref)) {
                return DestinationModel(
                  label: e.label(context),
                  icon: Icon(e.icon),
                  selectedIcon: Icon(e.selectedIcon),
                  route: e.route,
                  action: () => e.navigate(context),
                );
              }
            case HomeTabs.notifications:
              // The JellyMaktep inbox, only with the plugin.
              if (watchNotificationFeedAvailable(ref)) {
                return DestinationModel(
                  label: e.label(context),
                  icon: _NotificationsTabIcon(e.icon),
                  selectedIcon: _NotificationsTabIcon(e.selectedIcon),
                  route: e.route,
                  action: () => e.navigate(context),
                );
              }
            case HomeTabs.friends:
              // Only with the JellyMaktep plugin's friends.
              if (watchFriendsAvailable(ref)) {
                return DestinationModel(
                  label: e.label(context),
                  icon: Icon(e.icon),
                  selectedIcon: Icon(e.selectedIcon),
                  route: e.route,
                  action: () => e.navigate(context),
                );
              }
            case HomeTabs.jellybotLiveTv:
              // Only show Live TV if channels are available
              final hasChannels = ref.watch(hasJellybotLiveTvChannelsProvider);
              if (hasChannels) {
                return DestinationModel(
                  label: context.localized.liveTv,
                  icon: Icon(e.icon),
                  selectedIcon: Icon(e.selectedIcon),
                  route: const JellybotLiveTvChannelsRoute(),
                  action: () => e.navigate(context),
                );
              }
          }
        })
        .nonNulls
        .toList();
    // "Regarder ensemble" sits right under Accueil on every route: a plain rail item (no route), not a FAB.
    final syncPlayGroupName = ref.watch(isSyncPlayActiveProvider) ? ref.watch(syncPlayGroupNameProvider) : null;
    destinations.insert(
      showsBooks ? 2 : 1,
      DestinationModel(
        label: syncPlayGroupName ?? context.localized.watchTogether,
        tooltip: context.localized.watchTogether,
        icon: const _WatchTogetherIcon(IconsaxPlusLinear.people),
        selectedIcon: const _WatchTogetherIcon(IconsaxPlusBold.people),
        action: () => showSyncPlaySheet(context),
      ),
    );
    return NotificationManagerInitializer(
      child: GlobalHotkeys(
        enabledHotkeys: _allGlobalHotKeys,
        child: HeroControllerScope(
          controller: _heroController,
          child: AutoRouter(
            builder: (context, child) {
              _rememberPage(context.router.current.name);
              return CustomKeyboardWrapper(
                child: NavigationScaffold(
                  destinations: destinations,
                  // A profile opened from Amis keeps Amis selected.
                  currentRouteName:
                      context.router.current.name == FriendProfileRoute.name &&
                          context.router.stack.any((page) => page.name == FriendsRoute.name)
                      ? FriendsRoute.name
                      : context.router.current.name,
                  nestedChild: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// JellyBot tab icon with a dot while JellyBot has unread "ready to watch" events; none with the JellyMaktep inbox,
/// whose bell counts them.
class _JellybotTabIcon extends ConsumerWidget {
  const _JellybotTabIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasUnread =
        !watchNotificationFeedAvailable(ref) &&
        ref.watch(jellybotUnreadNotificationsProvider.select((value) => (value.value ?? 0) > 0));
    return Badge(isLabelVisible: hasUnread, child: Icon(icon));
  }
}

/// The inbox bell with my unread count.
class _NotificationsTabIcon extends ConsumerWidget {
  const _NotificationsTabIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(shownNotificationFeedProvider.select((page) => page?.unreadCount ?? 0));
    return Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: Icon(icon));
  }
}

/// "Regarder ensemble" icon with a dot while the user is in a SyncPlay group.
class _WatchTogetherIcon extends ConsumerWidget {
  const _WatchTogetherIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Badge(isLabelVisible: ref.watch(isSyncPlayActiveProvider), child: Icon(icon));
  }
}
