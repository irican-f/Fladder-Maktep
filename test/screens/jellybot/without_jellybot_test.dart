import 'package:flutter/services.dart';
import 'package:background_downloader/background_downloader.dart' show FileDownloader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/background_download_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/routes/jellybot_guard.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/util/themes_data.dart';
import 'package:fladder/widgets/navigation_scaffold/navigation_scaffold.dart';

import '../../regressions/support/fake_jellyfin_server.dart';
import '../../regressions/support/harness.dart';

class _NothingSynced extends NoSync {
  @override
  String? get savePath => null;
}

class _NoDownloads extends BackgroundDownloader {
  @override
  FileDownloader? build() => null;
}

/// The app with its real pages and routes, signed in on [server].
class _App {
  _App(this.tester, this.server, this._restoreErrors);

  final WidgetTester tester;
  final FakeJellyfinServer server;
  final void Function() _restoreErrors;
  late AutoRouter router;
  late ProviderContainer container;

  static Future<void> run(
    WidgetTester tester,
    Future<void> Function(_App app) body, {
    InputDevice inputDevice = InputDevice.pointer,
  }) async {
    final app = await open(tester, inputDevice: inputDevice);
    try {
      await body(app);
      await app.close();
    } finally {
      app._restoreErrors();
    }
  }

  static Future<_App> open(WidgetTester tester, {InputDevice inputDevice = InputDevice.pointer}) async {
    tester.view.physicalSize = const Size(1600, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = (await tester.runAsync(FakeJellyfinServer.start))!;
    addTearDown(server.stop);
    // The images of the fake server are none.
    final report = FlutterError.onError;
    FlutterError.onError = (details) =>
        '${details.exception}'.contains('Invalid image data') ? null : report?.call(details);
    final app = _App(tester, server, () => FlutterError.onError = report);
    await tester.runAsync(() async => server.setAnswer('/JellyMaktep/JellyBot', {'Configured': false}));
    final preferences = await SharedPreferences.getInstance();
    final container = app.container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        syncProvider.overrideWith((ref) => _NothingSynced()),
        backgroundDownloaderProvider.overrideWith(_NoDownloads.new),
      ],
    );
    final account = benchAccount(server.url);
    await container.read(sharedUtilityProvider).saveAccounts([account]);
    container.read(userProvider.notifier).loginUser(account);
    container
        .read(clientSettingsProvider.notifier)
        .update((settings) => settings.copyWith(deriveColorsFromItem: false, dynamicPosterColors: false));
    RouterConfig<Object>? router;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            router ??= (app.router = AutoRouter(ref: ref)).config();
            return AdaptiveLayout(
              data: AdaptiveLayoutModel(
                viewSize: ViewSize.desktop,
                layoutMode: LayoutMode.dual,
                inputDevice: inputDevice,
                platform: TargetPlatform.windows,
                isDesktop: true,
                posterDefaults: const PosterDefaults(size: 350, ratio: 0.55),
                controller: const {},
                sideBarWidth: 0,
                topBarHeight: 0,
                statusBarHeight: 0,
              ),
              child: MaterialApp.router(
                locale: const Locale('fr'),
                localizationsDelegates: FladderLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                routerConfig: router,
                builder: (context, child) => LocalizationContextWrapper(
                  currentLocale: const Locale('fr'),
                  child: ThemesData(
                    light: ThemeData.light(),
                    dark: ThemeData.dark(),
                    child: Material(child: child),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    await app.settle();
    return app;
  }

  /// Until the page asks for nothing more, however busy the machine is.
  Future<void> settle() async {
    for (var (step, quiet) = (0, 0); quiet < 5; step++) {
      expect(step, lessThan(200), reason: 'the page never stops asking');
      final requests = await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 12));
        return server.takeRequestCount();
      });
      await tester.pump(const Duration(milliseconds: 100));
      quiet = requests == 0 ? quiet + 1 : 0;
    }
  }

  Future<void> show(String path) async {
    router.navigatePath(path).ignore();
    await settle();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 65));
  }

  /// JellyBot's words and icons on the screen.
  List<String> traces() => [
    for (final text in tester.widgetList<RichText>(find.byType(RichText)))
      if (RegExp(
        r'jellybot|^Ajouter$|^Ajouter «|mes ajouts|^Populaire sur',
        caseSensitive: false,
      ).hasMatch(text.text.toPlainText()))
        text.text.toPlainText(),
    for (final icon in tester.widgetList<Icon>(find.byType(Icon)))
      if (icon.icon == IconsaxPlusLinear.import_3 || icon.icon == IconsaxPlusBold.import_3) 'its icon',
    for (final scaffold in tester.widgetList<NavigationScaffold>(find.byType(NavigationScaffold)))
      for (final destination in scaffold.destinations)
        if (jellybotRoutes.contains(destination.route?.routeName)) 'menu ${destination.label}',
  ];
}

const _pages = {
  'Accueil': '/dashboard',
  'une série': '/details?id=Series1',
  'un film': '/details?id=Movie1',
  'la recherche': '/library',
  'les bibliothèques': '/libraries',
  'les notifications': '/notifications',
  'le profil': '/settings/security',
  'le lecteur': '/settings/player',
  'à propos': '/settings/about',
};

void main() {
  setUpBench();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FladderConfig.fromJson({});
    for (final channel in ['window_manager', 'dev.fluttercommunity.plus/package_info']) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
  });

  testWidgets(
    'without a JellyBot no page says a word about it',
    (tester) => _App.run(tester, (app) async {
      for (final MapEntry(key: name, value: path) in _pages.entries) {
        await app.show(path);
        expect(app.traces(), isEmpty, reason: name);
      }
      // The one line left, to type an address by hand.
      await app.show('/settings/client');
      expect(app.traces(), ['Jellybot']);
      expect(find.text('Non configuré'), findsOneWidget);
    }),
  );

  testWidgets(
    'the same pages with one do: this test sees them',
    (tester) => _App.run(tester, (app) async {
      await tester.runAsync(
        () async => app.server.setAnswer('/JellyMaktep/JellyBot', {'Configured': true, 'Url': 'http://127.0.0.1:1'}),
      );
      app.container.read(currentJellybotProvider.notifier).ask().ignore();
      await app.settle();
      expect(app.traces(), isNotEmpty);
      await app.show('/settings/client');
      expect(find.textContaining('Fournie par le serveur'), findsOneWidget);
    }),
  );

  for (final path in [
    '/jellybot',
    '/jellybot-admin',
    '/jellybot-notifications',
    '/jellybot-live-tv',
    '/jellybot-add',
  ]) {
    testWidgets(
      '$path without a JellyBot leads home, with a word',
      (tester) => _App.run(tester, (app) async {
        await app.show(path);
        expect(app.router.topRoute.name, DashboardRoute.name);
        expect(app.traces(), isEmpty);
        expect(find.text("Cette page n'est pas disponible sur ce serveur."), findsOneWidget);
      }),
    );
  }

  testWidgets(
    'taken away while its page is open: home, no crash',
    (tester) => _App.run(tester, inputDevice: InputDevice.dPad, (app) async {
      await tester.runAsync(
        () async => app.server.setAnswer('/JellyMaktep/JellyBot', {'Configured': true, 'Url': 'http://127.0.0.1:1'}),
      );
      app.container.read(currentJellybotProvider.notifier).ask().ignore();
      await app.settle();
      await app.show('/jellybot');
      expect(app.router.topRoute.name, JellybotRoute.name);

      await tester.runAsync(() async => app.server.setAnswer('/JellyMaktep/JellyBot', {'Configured': false}));
      app.container.read(currentJellybotProvider.notifier).ask().ignore();
      await app.settle();
      expect(app.router.topRoute.name, DashboardRoute.name);
      expect(app.traces(), isEmpty);
      expect(FocusManager.instance.primaryFocus?.context, isNotNull);
    }),
  );
}
