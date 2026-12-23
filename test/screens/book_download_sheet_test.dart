import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' show UserPolicy;
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';
import 'package:fladder/screens/book_viewer/repaired_chapter_offer.dart';
import 'package:fladder/screens/details_screens/components/book_series_list.dart';
import 'package:fladder/screens/syncing/book_downloads.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/poster_defaults.dart';

BookModel _book(int number, {bool read = false}) => BookModel(
  parentName: null,
  path: '/books/One Piece/One Piece T0$number.cbz',
  name: 'One Piece T0$number',
  id: '$number',
  overview: const OverviewModel(),
  parentId: 'series',
  playlistId: null,
  images: null,
  childCount: 0,
  primaryRatio: null,
  userData: UserData(played: read, lastPlayed: read ? DateTime.utc(2026, 12, number) : null),
  canDownload: true,
  canDelete: false,
);

class _User extends User {
  @override
  AccountModel? build() => AccountModel(
    name: 'me',
    id: 'me',
    avatar: '',
    lastUsed: DateTime(2026),
    credentials: CredentialsModel.createNewCredentials(),
    policy: const UserPolicy(authenticationProviderId: '', passwordResetProviderId: '', enableContentDownloading: true),
  );
}

void main() {
  /// A folder to write what the screens look like, for a report.
  final shots = Platform.environment['BOOK_SHOTS'];
  final key = GlobalKey();
  late Directory disk;

  setUpAll(() async {
    if (shots != null) {
      for (final (family, path) in [
        ('Rubik', 'assets/fonts/rubik/Rubik-VariableFont_wght.ttf'),
        (
          'MaterialIcons',
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
      ]) {
        if (File(path).existsSync()) {
          final bytes = File(path).readAsBytesSync();
          await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
      }
    }
  });

  setUp(() => disk = Directory.systemTemp.createTempSync('book_sheet_test'));
  tearDown(() => disk.deleteSync(recursive: true));

  SyncedItem item(int number, {bool ready = true}) {
    final folder = Directory('${disk.path}/$number')..createSync();
    final item = SyncedItem(
      id: '$number',
      userId: 'me',
      path: folder.path,
      videoFileName: '$number.cbz',
      syncing: !ready,
    );
    if (ready) {
      item.videoFile.writeAsBytesSync(Uint8List(3 << 20));
    }
    return item;
  }

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    List<SyncedItem> items = const [],
    Map<String, DownloadStream> streams = const {},
    bool offline = false,
    String ids = '1,2,3,4,5',
    InputDevice input = InputDevice.touch,
    Size size = const Size(420, 860),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          userProvider.overrideWith(_User.new),
          offlineStateProvider.overrideWithValue(offline),
          downloadedBooksProvider(
            folderId: null,
            bookIds: ids,
          ).overrideWith((ref) => Stream.value({for (final item in items) item.id: item})),
          for (final MapEntry(:key, :value) in streams.entries) downloadTasksProvider(key).overrideWith((ref) => value),
        ],
        child: MaterialApp(
          theme: ThemeData(brightness: Brightness.dark, fontFamily: shots == null ? null : 'Rubik'),
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
            data: AdaptiveLayoutModel(
              viewSize: size.width > 600 ? ViewSize.television : ViewSize.phone,
              layoutMode: LayoutMode.single,
              inputDevice: input,
              platform: TargetPlatform.android,
              isDesktop: false,
              posterDefaults: const PosterDefaults(size: 300, ratio: 0.55),
              controller: const {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            child: child!,
          ),
          home: RepaintBoundary(
            key: key,
            child: Scaffold(body: child),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    if (shots != null) {
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$shots/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
  }

  final details = BookProviderModel(
    chapters: [_book(1, read: true), _book(2, read: true), _book(3), _book(4), _book(5)],
  );
  final streams = {
    '4': DownloadStream(id: '4', status: TaskStatus.running, progress: 0.42),
    '5': DownloadStream(id: '5', status: TaskStatus.failed),
  };

  testWidgets('choices with what is left to download, the number is remembered', (tester) async {
    await pump(tester, BookDownloadSheet(details: details), items: [item(1), item(3)]);
    await shoot(tester, 'sheet_choices');
    expect(find.text('2 livres sur cet appareil · 6 Mo'), findsOneWidget);
    expect(find.text('Les 3 prochains'), findsOneWidget);
    // T03 is there already: T04 and T05 are left; everything: T02 too.
    expect(find.text('2 livres'), findsNWidgets(2));
    expect(find.text('3 livres'), findsOneWidget);
    expect(find.textContaining('ne s\'ajoutent pas toutes seules'), findsOneWidget);
    await tester.tap(find.byTooltip('Moins'));
    await tester.pump();
    await tester.tap(find.byTooltip('Moins'));
    await tester.pump();
    expect(find.text('Le prochain'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(BookDownloadSheet)));
    expect(container.read(bookViewerSettingsProvider).downloadNext, 1);
    expect(BookViewerSettingsModel.fromJson(container.read(bookViewerSettingsProvider).toJson()).downloadNext, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('states: there, on its way, failed with a retry; the read ones go together', (tester) async {
    await pump(
      tester,
      BookDownloadSheet(details: details),
      items: [item(1), item(2), item(3), item(4, ready: false), item(5, ready: false)],
      streams: streams,
    );
    await shoot(tester, 'sheet_phone');
    expect(find.text('Disponible hors connexion · 3 Mo'), findsNWidgets(3));
    expect(find.text('Téléchargement 42 %'), findsOneWidget);
    expect(find.text('Échec du téléchargement'), findsOneWidget);
    expect(find.byTooltip('Réessayer'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Supprimer les 2 livres lus'), 200);
    await tester.tap(find.text('Supprimer les 2 livres lus'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Supprimer 2 livres de cet appareil'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('offline: nothing to download, still something to delete; the remote has a place', (tester) async {
    await pump(
      tester,
      BookDownloadSheet(details: details),
      items: [item(3)],
      offline: true,
      input: InputDevice.dPad,
      size: const Size(960, 540),
    );
    await shoot(tester, 'sheet_tv_offline');
    expect(
      tester.widgetList<ListTile>(find.byType(ListTile)).where((tile) => tile.onTap != null && tile.enabled),
      isEmpty,
    );
    expect(find.byTooltip("Supprimer de l'appareil"), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, isNot(isA<FocusScopeNode>()));
  });

  testWidgets('series offline: what can be opened stands out', (tester) async {
    await pump(
      tester,
      SingleChildScrollView(
        child: BookSeriesList(
          progress: details.progress,
          onOpen: (_, _) {},
          downloads: {
            for (final book in [item(3), item(4, ready: false), item(5, ready: false)]) book.id: book,
          },
          canOpen: (book) => book.id == '3',
        ),
      ),
      streams: streams,
      offline: true,
    );
    await shoot(tester, 'series_offline');
    final faded = tester
        .widgetList<Opacity>(find.descendant(of: find.byType(BookRow), matching: find.byType(Opacity)))
        .where((opacity) => opacity.opacity < 1);
    expect(faded.length, 4);
    expect(find.byType(BookDownloadIcon), findsNWidgets(3));
  });

  testWidgets('end of a tome: the next one is not here, the one after is', (tester) async {
    await pump(
      tester,
      BookViewerEdgePage(atEnd: true, book: _book(2), neighbour: _book(4), missing: _book(3), onOpen: (_) {}),
    );
    await shoot(tester, 'end_offline');
    expect(find.text("Tome 3 n'est pas sur cet appareil."), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Tome 4'), findsOneWidget);
    await pump(
      tester,
      BookViewerEdgePage(atEnd: true, book: _book(2), neighbour: null, missing: _book(3), onOpen: (_) {}),
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text("Tome 3 n'est pas sur cet appareil."), findsOneWidget);
  });

  testWidgets('repaired chapters stand under their tome', (tester) async {
    BookModel unit(String name, [List<String> ranges = const []]) => _book(1).copyWith(
      id: name,
      name: name,
      path: '/books/R/R $name.cbz',
      overview: OverviewModel(tags: [for (final range in ranges) 'chapters:$range']),
      userData: const UserData(),
    );
    final progress = ReadingProgress([
      unit('T01', ['0-0', '4-11']),
      unit('T02', ['12-23']),
      for (final number in [1, 2, 3, 24]) unit('Ch ${'$number'.padLeft(4, '0')}'),
    ]);
    await pump(
      tester,
      SingleChildScrollView(
        child: BookSeriesList(progress: progress, onOpen: (_, _) {}),
      ),
    );
    await shoot(tester, 'series_repaired');
    expect(find.text('Chapitre réparé'), findsNWidgets(3));
    final tops = [
      for (final text in ['Tome 1', 'Chapitre 1', 'Chapitre 3', 'Tome 2', 'Chapitres', 'Chapitre 24'])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('offer of a repaired chapter', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await pump(
      tester,
      RepairedChapterOffer(chapter: _book(1), onRead: () {}, onStay: () {}, focusNode: focus),
      input: InputDevice.dPad,
      size: const Size(960, 540),
    );
    await shoot(tester, 'offer_tv');
    expect(find.text('Lire le chapitre 1'), findsOneWidget);
  });

  testWidgets('books the server no longer has can be deleted too', (tester) async {
    final gone = item(3).copyWith(itemModel: _book(3));
    final left = BookProviderModel(chapters: [_book(1), _book(2), _book(4), _book(5)]);
    await pump(
      tester,
      BookDownloadSheet(details: left),
      items: [item(1), gone],
      ids: '1,2,4,5',
    );
    expect(find.text('Tome 3'), findsOneWidget);
    expect(find.text('2 livres sur cet appareil · 6 Mo'), findsOneWidget);
    expect(find.text("Tout supprimer de l'appareil"), findsOneWidget);
  });
}
