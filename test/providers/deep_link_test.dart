import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/deep_link_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';

AccountModel _account(String name) => AccountModel(
  name: name,
  id: name,
  avatar: '',
  lastUsed: DateTime(2026),
  credentials: CredentialsModel.createNewCredentials().copyWith(token: name, url: 'http://server', serverId: 'server'),
);

class _User extends User {
  @override
  AccountModel? build() => _account('nina');
}

final _home = PageInfo('HomeForTest', builder: (_) => const Text('home'));

class _Router extends RootStackRouter {
  @override
  List<AutoRoute> get routes => [
    AutoRoute(page: PageInfo(SplashRoute.name, builder: (_) => const Text('splash')), initial: true),
    CustomRoute<void>(page: _home, duration: Duration.zero, reverseDuration: Duration.zero),
  ];
}

void main() {
  testWidgets('the app opened by a notification for another account says so, and offers to switch', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final router = _Router();
    late WidgetRef widgetRef;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          userProvider.overrideWith(_User.new),
          offlineStateProvider.overrideWithValue(false),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            widgetRef = ref;
            return MaterialApp.router(
              locale: const Locale('fr'),
              localizationsDelegates: FladderLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router.config(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final shared = widgetRef.read(sharedUtilityProvider);
    await shared.addAccount(_account('nina'));
    await shared.addAccount(_account('filou'));
    final links = widgetRef.read(deepLinkProvider.notifier)..attach(router, widgetRef);
    links.handleLink('fladder://details?id=tome7&userId=filou&serverId=server');
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    // The start-up page gives way to the home.
    router.replace(PageRouteInfo<void>(_home.name));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('filou'), findsWidgets);
  });
}
