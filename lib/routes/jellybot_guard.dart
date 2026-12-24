import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/util/localization_helper.dart';

/// The pages that need a JellyBot. The admin ones are under [JellybotAdministrationRoute].
const jellybotRoutes = {
  JellybotRoute.name,
  JellybotAdministrationRoute.name,
  JellybotNotificationsRoute.name,
  JellybotLiveTvChannelsRoute.name,
  JellybotAddRoute.name,
};

/// Without a JellyBot for the account, a link or an address of the browser to one of its pages leads to the Accueil.
class JellybotGuard extends AutoRouteGuard {
  final WidgetRef ref;
  const JellybotGuard({required this.ref});

  @override
  Future<void> onNavigation(NavigationResolver resolver, StackRouter router) async {
    if (!jellybotRoutes.contains(resolver.routeName)) return resolver.next(true);
    if (!ref.read(hasJellybotProvider)) {
      // Right after the first sign-in, the answer of the server is on its way.
      await ref
          .read(currentJellybotProvider.notifier)
          .settled
          .timeout(ref.read(clientSettingsProvider).serverAnswerTimeout, onTimeout: () {});
    }
    if (ref.read(hasJellybotProvider)) return resolver.next(true);
    resolver.next(false);
    if (router.stack.isEmpty) {
      router.replaceAll([const DashboardRoute()]);
    }
    sayNotOnThisServer(ref);
  }
}

void sayNotOnThisServer(WidgetRef ref) {
  if (ref.read(localizationContextProvider)?.localized.pageNotOnThisServer case final message?) {
    FladderSnack.show(message);
  }
}
