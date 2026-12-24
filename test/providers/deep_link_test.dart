import 'dart:async';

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
import 'package:fladder/screens/login/lock_screen.dart';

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
    CustomRoute<void>(
      page: PageInfo(DetailsRoute.name, builder: (data) => Text('page ${data.queryParams.getString('id')}')),
      path: '/details',
      duration: Duration.zero,
      reverseDuration: Duration.zero,
    ),
  ];
}

/// The app on its home page, without a server: links then open without asking it.
Future<(_Router, DeepLinkNotifier)> _openApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final router = _Router();
  late WidgetRef widgetRef;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        userProvider.overrideWith(_User.new),
        offlineStateProvider.overrideWithValue(true),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          widgetRef = ref;
          return MaterialApp.router(routerConfig: router.config());
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  router.replace(PageRouteInfo<void>(_home.name));
  await tester.pumpAndSettle();
  return (router, widgetRef.read(deepLinkProvider.notifier)..attach(router, widgetRef));
}

/// Opens like the readers and the player: over every page.
Future<void> _cover(_Router router, Widget child) => showDialog<void>(
  context: router.navigatorKey.currentContext!,
  useSafeArea: false,
  builder: (_) => Dialog.fullscreen(child: child),
);

/// Leaves like the player: Back stops it first, then it closes.
class _Player extends StatelessWidget {
  const _Player({required this.onStop});

  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (!didPop) {
        onStop();
        await WidgetsBinding.instance.endOfFrame;
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      }
    },
    child: const Text('player'),
  );
}

void main() {
  testWidgets('a link opens its page over the page another link opened', (tester) async {
    final (router, links) = await _openApp(tester);
    links.handleLink('fladder://details?id=film');
    await tester.pumpAndSettle();
    expect(find.text('page film'), findsOneWidget);

    links.handleLink('fladder://details?id=serie');
    await tester.pumpAndSettle();
    expect(find.text('page serie'), findsOneWidget);

    // The same link again changes nothing, and doesn't hold the next one back.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    links.handleLink('fladder://details?id=serie');
    await tester.pumpAndSettle();
    links.handleLink('fladder://details?id=film');
    await tester.pumpAndSettle();
    expect(find.text('page film'), findsOneWidget);
    expect(router.stack.length, greaterThanOrEqualTo(4));
  });

  testWidgets('a link leaves the reader as Back does: closed, and its place saved', (tester) async {
    final (router, links) = await _openApp(tester);
    var saved = false;
    unawaited(_cover(router, const Text('reader')).then((_) => saved = true));
    await tester.pumpAndSettle();
    links.handleLink('fladder://details?id=film');
    await tester.pumpAndSettle();
    expect(saved, isTrue);
    expect(find.text('reader'), findsNothing);
    expect(find.text('page film'), findsOneWidget);
  });

  testWidgets('a link leaves the player as Back does, with a sheet open on it', (tester) async {
    final (router, links) = await _openApp(tester);
    var stops = 0;
    unawaited(_cover(router, _Player(onStop: () => stops++)));
    await tester.pumpAndSettle();
    unawaited(_cover(router, const Text('sheet')));
    await tester.pumpAndSettle();
    links.handleLink('fladder://details?id=film');
    await tester.pumpAndSettle();
    expect(stops, 1);
    expect(find.text('player'), findsNothing);
    expect(find.text('page film'), findsOneWidget);
  });

  testWidgets('a link closes a reader whose first Back only hides its bar', (tester) async {
    final (router, links) = await _openApp(tester);
    final bar = ValueNotifier(true);
    var closed = false;
    unawaited(
      _cover(
        router,
        ValueListenableBuilder(
          valueListenable: bar,
          builder: (_, isShown, _) => PopScope(
            canPop: !isShown,
            onPopInvokedWithResult: (didPop, _) => bar.value = false,
            child: const Text('reader'),
          ),
        ),
      ).then((_) => closed = true),
    );
    await tester.pumpAndSettle();
    links.handleLink('fladder://details?id=film');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(find.text('page film'), findsOneWidget);
  });

  testWidgets('the lock comes while a link closes a reader: the code stays, the page waits for it', (tester) async {
    final (router, links) = await _openApp(tester);
    final lock = ProviderScope.containerOf(router.navigatorKey.currentContext!).read(lockScreenActiveProvider.notifier);
    unawaited(
      _cover(router, const Text('reader')).then((_) {
        lock.state = true;
        unawaited(_cover(router, const Text('code')));
      }),
    );
    await tester.pumpAndSettle();
    links.handleLink('fladder://details?id=film');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('code'), findsOneWidget);
    expect(find.text('page film'), findsNothing);
    expect(router.current.name, isNot(DetailsRoute.name));

    Navigator.of(router.navigatorKey.currentContext!).popUntil((route) => route.settings is Page);
    await tester.pumpAndSettle();
    lock.state = false;
    await tester.pumpAndSettle();
    expect(find.text('page film'), findsOneWidget);
  });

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
