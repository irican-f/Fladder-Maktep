import 'dart:async';

import 'package:background_downloader/background_downloader.dart' show FileDownloader;
import 'package:auto_route/auto_route.dart' show StackRouter;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/jellyfin_websocket_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/background_download_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/shared/media/poster_row.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/util/themes_data.dart';
import 'package:fladder/widgets/navigation_scaffold/navigation_scaffold.dart';

import '../regressions/support/fake_jellyfin_server.dart';
import '../regressions/support/harness.dart';

class _NothingSynced extends NoSync {
  @override
  String? get savePath => null;
}

class _NoDownloads extends BackgroundDownloader {
  @override
  FileDownloader? build() => null;
}

Map<String, Object?> _book(int tome, {bool read = false, int page = 0}) => {
  'Id': 'piece-$tome',
  'Name': 'One Piece T$tome',
  'Type': 'Book',
  'ParentId': 'piece',
  'DateCreated': '2026-12-20T10:00:00.000Z',
  'Path': '/books/One Piece/One Piece T$tome.cbz',
  'Tags': [
    const ['Manga', 'Webtoon', 'BD', 'Comics', 'Light novel', 'Roman'][tome - 1],
  ],
  'UserData': {
    'Played': read,
    'PlaybackPositionTicks': page * 10000,
    if (read) 'LastPlayedDate': '2026-12-20T10:00:00.000Z',
    'Key': 'piece-$tome',
    'ItemId': 'piece-$tome',
  },
};

/// The app with its real pages and routes, signed in on a fake server.
class _App {
  _App(this.tester, this.server);

  final WidgetTester tester;
  final FakeJellyfinServer server;
  late AutoRouter router;
  late ProviderContainer container;
  final events = StreamController<JellyfinWebSocketEvent>.broadcast();

  /// Times JellyBot was asked whether it knows books.
  int askedJellybot = 0;

  static Future<void> run(
    WidgetTester tester,
    Future<void> Function(_App app) body, {
    InputDevice inputDevice = InputDevice.pointer,
    HomeSettingsModel? settings,
    bool lastPageIsBooks = false,
    bool books = true,
    bool isLost = false,
    bool phone = false,
  }) async {
    tester.view.physicalSize = const Size(1600, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = (await tester.runAsync(FakeJellyfinServer.start))!;
    addTearDown(server.stop);
    // The images of the fake server are none.
    final report = FlutterError.onError;
    FlutterError.onError = (details) =>
        '${details.exception}'.contains('Invalid image data') ? null : report?.call(details);
    final app = _App(tester, server);
    try {
      await tester.runAsync(() async => app._answer(books: books, isLost: isLost));
      await app._open(inputDevice, settings ?? HomeSettingsModel(booksPage: true), lastPageIsBooks, phone);
      await body(app);
      await tester.pumpWidget(const SizedBox());
      // What is read again half a second after a setting is written.
      await tester.pump(const Duration(seconds: 1));
      app.container.dispose();
      await tester.pump(const Duration(seconds: 65));
    } finally {
      FlutterError.onError = report;
    }
  }

  void _answer({required bool books, required bool isLost}) {
    server
      ..setAnswer('/JellyMaktep/JellyBot', {'Configured': false})
      ..setAnswer('/UserViews', {
        'Items': [
          for (final (id, type) in [('films', 'movies'), if (books) ('livres', 'books')])
            {'Id': id, 'Name': id, 'Type': 'CollectionFolder', 'CollectionType': type, 'PlayAccess': 'Full'},
        ],
        'TotalRecordCount': 2,
      })
      ..setAnswer('/Items', {
        'Items': [
          {'Id': 'piece', 'Name': 'One Piece', 'Type': 'Folder', 'ParentId': 'root'},
          for (var tome = 1; tome <= 6; tome++) _book(tome, read: tome <= 2),
        ],
        'TotalRecordCount': 7,
      })
      ..setAnswer('/UserItems/Resume', {
        'Items': [
          {..._book(1, page: 4), 'Id': 'akira-1', 'Name': 'Akira T1', 'Path': '/books/Akira/Akira T1.cbz'},
        ],
        'TotalRecordCount': 1,
      });
    if (isLost) {
      server.setFailing(['/']);
    }
  }

  Future<void> _open(InputDevice inputDevice, HomeSettingsModel settings, bool lastPageIsBooks, bool phone) async {
    final preferences = await SharedPreferences.getInstance();
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        syncProvider.overrideWith((ref) => _NothingSynced()),
        backgroundDownloaderProvider.overrideWith(_NoDownloads.new),
        jellyfinWebSocketProvider.overrideWith((ref) => events.stream),
        jellybotKnowsBooksProvider.overrideWith((ref) {
          askedJellybot++;
          return true;
        }),
      ],
    );
    final account = benchAccount(server.url);
    await container.read(sharedUtilityProvider).saveAccounts([account]);
    container.read(userProvider.notifier).loginUser(account);
    container
        .read(clientSettingsProvider.notifier)
        .update((settings) => settings.copyWith(deriveColorsFromItem: false, dynamicPosterColors: false));
    container.read(homeSettingsProvider.notifier).update((_) => settings);
    container.read(lastPageIsBooksProvider.notifier).remember(lastPageIsBooks);
    RouterConfig<Object>? config;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            config ??= (router = AutoRouter(ref: ref)).config();
            return AdaptiveLayout(
              data: AdaptiveLayoutModel(
                viewSize: phone ? ViewSize.phone : ViewSize.desktop,
                layoutMode: phone ? LayoutMode.single : LayoutMode.dual,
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
                routerConfig: config,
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
    await settle();
  }

  Future<void> settle() async {
    for (var step = 0; step < 25; step++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  NavigationScaffold get _scaffold => tester.widget(find.byType(NavigationScaffold));

  List<String> get menu => [for (final destination in _scaffold.destinations) destination.label];

  Future<void> choose(String label) async {
    _scaffold.destinations.firstWhere((destination) => destination.label == label).action!();
    await settle();
  }

  String get page => router.topRoute.name;

  List<String> get stack => [
    for (final page in router.innerRouterOf<StackRouter>(HomeRoute.name)!.stack) page.name ?? '',
  ];

  List<String> get rows => [for (final row in tester.widgetList<PosterRow>(find.byType(PosterRow))) row.label];
}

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

  final reopens = HomeSettingsModel(booksPage: true, reopenLastPage: true);
  final noBanner = HomeSettingsModel(booksPage: true, homeBanner: HomeBanner.hide);

  testWidgets(
    'off: no Livres in the menu, and the settings offer the first option only',
    (tester) => _App.run(tester, settings: HomeSettingsModel(), (app) async {
      expect(app.menu.take(2), ['Accueil', 'Regarder ensemble']);
      app.router.navigatePath('/settings/client').ignore();
      await app.settle();
      expect(find.text('Livres sur une page à part'), findsOneWidget);
      expect(find.text('Rouvrir sur la dernière page utilisée'), findsNothing);
      await tester.tap(find.text('Livres sur une page à part'));
      await app.settle();
      expect(find.text('Rouvrir sur la dernière page utilisée'), findsOneWidget);
      expect(app.menu.take(3), ['Accueil', 'Livres', 'Regarder ensemble']);
    }),
  );

  testWidgets(
    'the page: its rows in order, the types and the collection; Back goes to the Accueil',
    (tester) => _App.run(tester, settings: noBanner, (app) async {
      expect(app.rows, isNot(contains(contains('livres'))));
      await app.choose('Livres');
      expect(app.page, BooksHomeRoute.name);
      expect(app.rows, ['Reprendre la lecture', 'À lire ensuite', 'Ajoutés récemment']);
      expect(find.text('Manga'), findsOneWidget);
      expect(find.text('Toute la collection'), findsOneWidget);
      expect(find.text('Ajouter un livre'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await app.settle();
      expect(app.page, DashboardRoute.name);
    }),
  );

  testWidgets(
    'a type opens the library on it',
    (tester) => _App.run(tester, settings: noBanner, (app) async {
      await app.choose('Livres');
      await tester.ensureVisible(find.text('Manga'));
      await tester.tap(find.text('Manga'));
      await app.settle();
      expect(app.page, LibrarySearchRoute.name);
      expect(app.router.topRoute.queryParams.rawMap.toString(), contains('Manga'));
    }),
  );

  testWidgets(
    'with a remote: the focus starts on Reprendre and reaches the collection',
    (tester) => _App.run(tester, settings: noBanner, inputDevice: InputDevice.dPad, (app) async {
      await app.choose('Livres');
      String? row() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<PosterRow>()?.label;
      final seen = <String?>[row()];
      for (var press = 0; press < 5; press++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await app.settle();
        seen.add(row());
      }
      expect(seen.take(3), ['Reprendre la lecture', 'À lire ensuite', 'Ajoutés récemment']);
      expect(seen.last, isNull);
      expect(FocusManager.instance.primaryFocus?.context, isNotNull);
    }),
  );

  testWidgets(
    'with a remote: back from a series, the focus is on its tile again',
    (tester) =>
        _App.run(tester, settings: HomeSettingsModel(booksPage: true), inputDevice: InputDevice.dPad, (app) async {
          // A TV: the page scrolls.
          tester.view.physicalSize = const Size(1280, 720);
          await app.choose('Livres');
          for (var press = 0; press < 2; press++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await app.settle();
          }
          final tile = FocusManager.instance.primaryFocus;
          expect(tile?.context?.findAncestorWidgetOfExactType<PosterRow>()?.label, 'Ajoutés récemment');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await app.settle();
          expect(app.page, isNot(BooksHomeRoute.name));
          await tester.binding.handlePopRoute();
          // The page slides back in, and is refreshed meanwhile.
          for (var step = 0; step < 40; step++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(app.page, BooksHomeRoute.name);
          expect(FocusManager.instance.primaryFocus, tile);
        }),
  );

  testWidgets(
    'reopens on Livres; the Accueil is then the first page, and is remembered',
    (tester) => _App.run(tester, settings: reopens, lastPageIsBooks: true, (app) async {
      expect(app.page, BooksHomeRoute.name);
      expect(app.stack, [BooksHomeRoute.name]);
      await app.choose('Favoris');
      expect(app.page, FavouritesRoute.name);
      await app.choose('Accueil');
      expect(app.stack, [DashboardRoute.name]);
      expect(app.container.read(lastPageIsBooksProvider), isFalse);
      await app.choose('Livres');
      expect(app.container.read(lastPageIsBooksProvider), isTrue);
    }),
  );

  testWidgets(
    'an account without books is on the Accueil, and changes nothing for the others',
    (tester) => _App.run(tester, settings: reopens, lastPageIsBooks: true, books: false, (app) async {
      expect(app.stack, [DashboardRoute.name]);
      expect(app.menu, isNot(contains('Livres')));
      expect(app.container.read(lastPageIsBooksProvider), isTrue);
    }),
  );

  testWidgets(
    'the option turned off from Livres: Back leads to the Accueil',
    (tester) => _App.run(tester, settings: reopens, lastPageIsBooks: true, (app) async {
      app.router.navigatePath('/settings/client').ignore();
      await app.settle();
      app.container.read(homeSettingsProvider.notifier).update((value) => value.copyWith(booksPage: false));
      await app.settle();
      expect(app.menu, isNot(contains('Livres')));
      await app.choose('Accueil');
      expect(app.stack, [DashboardRoute.name]);
    }),
  );

  testWidgets(
    'a reader over the page: nothing is loaded behind it, then once when it closes',
    (tester) => _App.run(tester, (app) async {
      await app.choose('Livres');
      Future<int> loads() async => (await tester.runAsync(
        app.server.takeRequests,
      ))!.where((request) => request.startsWith('/UserItems/Resume') && request.contains('mediaTypes=Book')).length;
      final context = tester.element(find.byType(PosterRow).first);
      showDialog<void>(
        context: context,
        useRootNavigator: true,
        builder: (_) => const Dialog.fullscreen(child: Text('page 3')),
      ).ignore();
      await app.settle();
      await loads();
      // The place is saved at each page, and the app goes to the background and back.
      for (var page = 0; page < 3; page++) {
        app.events.add(JellyfinUserDataChanged(userId: 'user', items: const []));
        await app.settle();
      }
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await app.settle();
      expect(await loads(), 0);

      Navigator.of(context, rootNavigator: true).pop();
      await tester.pump();
      // The last place, saved as the reader closes.
      app.events.add(JellyfinUserDataChanged(userId: 'user', items: const []));
      await app.settle();
      expect(await loads(), 1);

      app.events.add(JellyfinUserDataChanged(userId: 'user', items: const []));
      await app.settle();
      expect(await loads(), 1);
    }),
  );

  testWidgets(
    'on a phone JellyBot is asked about books on Livres only',
    (tester) => _App.run(tester, phone: true, (app) async {
      expect(app.page, DashboardRoute.name);
      await app.choose('Favoris');
      expect(app.askedJellybot, 0);
      await app.choose('Livres');
      expect(app.askedJellybot, 1);
      expect(find.byKey(const Key('AddBook')), findsOneWidget);
    }),
  );

  testWidgets(
    'a page opened by a link does not stay under the tab chosen next',
    (tester) => _App.run(tester, (app) async {
      app.router.innerRouterOf<StackRouter>(HomeRoute.name)!.replaceAll([DetailsRoute(id: 'Series1')]).ignore();
      await app.settle();
      expect(app.stack, [DetailsRoute.name]);
      await app.choose('Favoris');
      expect(app.stack, [FavouritesRoute.name]);
    }),
  );

  testWidgets(
    'the Back key closes the open menu, and the page stays',
    (tester) => _App.run(tester, (app) async {
      await app.choose('Livres');
      final scaffold = tester
          .stateList<ScaffoldState>(find.byType(Scaffold))
          .firstWhere((scaffold) => scaffold.hasDrawer);
      scaffold.openDrawer();
      await app.settle();
      expect(scaffold.isDrawerOpen, isTrue);
      await tester.binding.handlePopRoute();
      await app.settle();
      expect(scaffold.isDrawerOpen, isFalse);
      expect(app.page, BooksHomeRoute.name);
    }),
  );

  testWidgets(
    'a server that does not answer: a word and a button, then the page',
    (tester) => _App.run(tester, settings: reopens, lastPageIsBooks: true, isLost: true, (app) async {
      expect(app.page, BooksHomeRoute.name);
      expect(find.text('Réessayer'), findsWidgets);
      await tester.runAsync(() async => app.server.setFailing(const []));
      await tester.tap(find.text('Réessayer').last);
      // The addresses first, then the libraries, then the rows.
      await app.settle();
      await app.settle();
      expect(app.rows, contains('À lire ensuite'));
    }),
  );
}
