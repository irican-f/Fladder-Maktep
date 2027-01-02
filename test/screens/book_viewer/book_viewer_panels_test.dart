import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_chapters.dart';
import 'package:fladder/screens/book_viewer/book_viewer_settings.dart';
import 'package:fladder/screens/settings/widgets/book_reading_settings.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

BookModel _book(int number) => BookModel(
  parentName: null,
  path: '/books/S/S T$number.cbz',
  name: 'S T$number',
  id: '$number',
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: 0,
  primaryRatio: null,
  userData: UserData(played: number < 30, playbackPositionTicks: number == 31 ? 70000 : 0),
  canDownload: true,
  canDelete: false,
);

class _Viewer extends BookViewerNotifier {
  _Viewer(super.ref) {
    state = BookViewerModel(book: _book(30), series: 'S', type: BookType.manga);
  }
}

class _Series extends BookDetailsProviderNotifier {
  _Series(super.ref) {
    state = BookProviderModel(chapters: [for (var i = 1; i <= 60; i++) _book(i)]);
  }

  @override
  Future<Never> fetchDetails(BookModel book) async => throw Exception('offline');
}

void main() {
  final series = bookDetailsProvider('S');
  late List<String> opened;
  late ProviderContainer container;

  Future<void> open(WidgetTester tester, Future<void> Function(BuildContext context) show) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    opened = [];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          bookViewerProvider.overrideWith(_Viewer.new),
          bookDetailsProvider.overrideWith((ref, id) => _Series(ref)),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
            data: const AdaptiveLayoutModel(
              viewSize: ViewSize.television,
              layoutMode: LayoutMode.single,
              inputDevice: InputDevice.dPad,
              platform: TargetPlatform.android,
              isDesktop: false,
              posterDefaults: PosterDefaults(size: 300, ratio: 0.55),
              controller: {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            // The test font is twice as wide as a real one: the choices would wrap.
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.5)),
              child: child!,
            ),
          ),
          home: Builder(
            builder: (context) => Center(
              child: TextButton(autofocus: true, onPressed: () => show(context), child: const Text('button')),
            ),
          ),
        ),
      ),
    );
    container = ProviderScope.containerOf(tester.element(find.text('button')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// By position: in some rows the control lies over its text instead of around it.
  bool focusIsOn(String text) {
    final focused = FocusManager.instance.primaryFocus!;
    if (focused is FocusScopeNode) {
      return false;
    }
    final texts = find.text(text).evaluate().map((e) => e.renderObject! as RenderBox);
    return texts.any((box) => focused.rect.contains(box.localToGlobal(box.size.center(Offset.zero))));
  }

  testWidgets('list of books: opens on the current one, shows what is read, arrows and OK work', (tester) async {
    await open(tester, (context) => showBookViewerChapters(context, series, onPressed: (book) => opened.add(book.id)));
    expect(focusIsOn('Tome 30'), isTrue);
    expect(find.text('En cours'), findsOneWidget);
    expect(find.text('Lu'), findsWidgets);
    expect(find.text('Page 7'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusIsOn('Tome 31'), isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    expect(opened, ['31']);
    for (var i = 0; i < 12; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(focusIsOn('Tome 43'), isTrue);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text('Tome 43'), findsNothing);
    expect(focusIsOn('button'), isTrue);
  });

  testWidgets('settings: every control is reached with the arrows', (tester) async {
    await open(tester, showBookViewerSettings);
    expect(focusIsOn('De droite à gauche'), isTrue);
    // The mode it has already is not a choice.
    await press(tester, LogicalKeyboardKey.enter);
    expect(container.read(bookReadingModesProvider).series, isEmpty);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focusIsOn('De gauche à droite'), isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    expect(container.read(bookReadingModesProvider).series, {'S': BookReadingMode.leftToRight});
    expect(container.read(bookViewerSettingsProvider).readDirection, ReadDirection.leftToRight);
    expect(focusIsOn('De gauche à droite'), isTrue);

    final reached = <String>{};
    const labels = [
      'Utiliser pour tous les mangas',
      'Revenir au réglage des mangas',
      'Page entière',
      "Remplir l'écran",
      "Zoomer d'un double appui",
      'Zones plus larges pour changer de page',
      'Ne pas changer de page pendant un zoom',
      'Retenir le zoom de chaque page',
      'Garder le zoom à la page suivante',
    ];
    for (var i = 0; i < 10; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
      reached.addAll(labels.where(focusIsOn));
      if (labels.skip(2).take(2).any(focusIsOn)) {
        await press(tester, LogicalKeyboardKey.arrowLeft);
        reached.addAll(labels.where(focusIsOn));
        await press(tester, LogicalKeyboardKey.arrowRight);
        reached.addAll(labels.where(focusIsOn));
      }
      if (labels.skip(4).take(3).any(focusIsOn)) {
        await press(tester, LogicalKeyboardKey.enter);
      }
    }
    expect(reached, labels.toSet());
    final settings = container.read(bookViewerSettingsProvider);
    expect((settings.doubleTapZoom, settings.tapSides, settings.disableScrollOnZoom), (true, true, true));
    final saved = BookViewerSettingsModel.fromJson(settings.toJson());
    expect((saved.doubleTapZoom, saved.tapSides), (true, true));
    // Those saved before the choice existed.
    final older = BookViewerSettingsModel.fromMap({});
    expect((older.doubleTapZoom, older.tapSides), (false, false));
    await press(tester, LogicalKeyboardKey.escape);
    expect(focusIsOn('button'), isTrue);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('settings: back to the type, then one mode for all its series', (tester) async {
    await open(tester, showBookViewerSettings);
    expect(find.text('Revenir au réglage des mangas'), findsNothing);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusIsOn('Revenir au réglage des mangas'), isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    expect(container.read(bookReadingModesProvider).series, isEmpty);
    expect(container.read(currentBookReadingModeProvider), BookReadingMode.rightToLeft);
    // The row is gone: the focus is on the modes.
    expect(focusIsOn('De gauche à droite'), isTrue);

    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusIsOn('Utiliser pour tous les mangas'), isTrue);
    await press(tester, LogicalKeyboardKey.enter);
    final choices = container.read(bookReadingModesProvider);
    expect(choices.types, {BookType.manga: BookReadingMode.leftToRight});
    expect(choices.series, isEmpty);
    expect(container.read(currentBookReadingModeProvider), BookReadingMode.leftToRight);
    expect(focusIsOn('Utiliser pour tous les mangas'), isTrue);
  });

  testWidgets('app settings: a direction for each type, with the remote', (tester) async {
    await open(
      tester,
      (context) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            body: Consumer(builder: (context, ref, _) => ListView(children: buildBookReadingSettings(context, ref))),
          ),
        ),
      ),
    );
    for (final name in ['Mangas', 'Webtoons', 'Manhwas', 'Manhuas', 'BD', 'Comics', 'Light novels', 'Romans']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Selon les pages'), findsOneWidget);

    Future<void> moveTo(String text) async {
      for (var i = 0; i < 14 && !focusIsOn(text); i++) {
        await press(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(focusIsOn(text), isTrue, reason: text);
    }

    await moveTo('BD');
    await press(tester, LogicalKeyboardKey.enter);
    expect(focusIsOn('De gauche à droite'), isTrue);
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.enter);
    expect(container.read(bookReadingModesProvider).types, {BookType.bd: BookReadingMode.rightToLeft});
    expect(focusIsOn('BD'), isTrue);

    await moveTo('Livres sans type');
    await moveTo('Réinitialiser');
    await press(tester, LogicalKeyboardKey.enter);
    expect(container.read(bookReadingModesProvider).types, isEmpty);
    expect(focusIsOn('Réinitialiser'), isTrue);
  });
}
