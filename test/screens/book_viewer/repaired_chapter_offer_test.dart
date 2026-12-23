import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/repaired_chapters_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_screen.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/util/themes_data.dart';

BookModel _book(String unit, [List<String> ranges = const []]) => BookModel(
  parentName: null,
  path: '/books/R/R $unit.cbz',
  name: 'R $unit',
  id: unit,
  overview: OverviewModel(tags: [for (final range in ranges) 'chapters:$range']),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: 0,
  primaryRatio: null,
  userData: const UserData(),
  canDownload: true,
  canDelete: false,
);

class _Loading extends ImageProvider<_Loading> {
  const _Loading();

  @override
  Future<_Loading> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Loading key, ImageDecoderCallback decode) => _Never();
}

class _Never extends ImageStreamCompleter {}

class _Page extends BookPage {
  const _Page({super.damage}) : super(width: 100, height: 150);

  @override
  bool get isStrip => false;

  @override
  double get tileHeight => height;

  @override
  ImageProvider image(Size view) => const _Loading();

  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) => const _Loading();
}

/// T01: two pages of chapter 0, then two of each chapter up to 4; or pages without a chapter, the fourth damaged.
class _Viewer extends BookViewerNotifier {
  _Viewer(super.ref, {required bool named}) {
    state = BookViewerModel(
      book: _book('T01', ['0-0', '4-11']),
      pages: [for (var i = 0; i < 10; i++) _Page(damage: !named && i == 3 ? PageDamage.unreadable : PageDamage.none)],
      currentPage: 2,
      pageChapters: named ? [for (var i = 0; i < 10; i++) i ~/ 2] : null,
    );
  }

  final opened = <String>[];

  @override
  Future<void> fetchBook(
    BookModel? book, {
    int? startPage,
    Iterable<BookModel> series = const [],
    Set<int> readChapters = const {},
  }) async => opened.add('${book?.id} after $readChapters');

  @override
  Future<void> stopPlayback() async {}
}

class _Series extends BookDetailsProviderNotifier {
  _Series(super.ref) {
    state = state.copyWith(
      chapters: [
        _book('T01', ['0-0', '4-11']),
        _book('T02', ['12-23']),
        for (final number in [1, 2, 3]) _book('Ch 000$number'),
      ],
    );
  }

  @override
  Future<Never> fetchDetails(BookModel book) async => throw Exception('not needed');
}

void main() {
  late _Viewer viewer;
  late ProviderContainer container;

  Future<void> open(WidgetTester tester, {bool named = true, InputDevice input = InputDevice.dPad}) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    for (final channel in ['dev.fluttercommunity.plus/wakelock', 'github.com/aaassseee/screen_brightness']) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          bookViewerProvider.overrideWith((ref) => viewer = _Viewer(ref, named: named)),
          bookDetailsProvider.overrideWith((ref, id) => _Series(ref)),
        ],
        child: ThemesData(
          light: ThemeData.light(),
          dark: ThemeData.dark(),
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: FladderLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => AdaptiveLayout(
              data: AdaptiveLayoutModel(
                viewSize: ViewSize.television,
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
              // The test font is twice as wide as a real one: the buttons would not fit side by side.
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.5)),
                child: child!,
              ),
            ),
            home: BookViewerScreen(provider: bookDetailsProvider('S')),
          ),
        ),
      ),
    );
    container = ProviderScope.containerOf(tester.element(find.byType(BookViewerScreen)));
    await _settle(tester);
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await _settle(tester);
  }

  Set<String> left() => container.read(repairedChaptersLeftProvider);

  testWidgets('remote: offered on its first page, OK opens it', (tester) async {
    await open(tester);
    expect(find.textContaining('version complète'), findsNothing);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(container.read(bookViewerProvider).currentPage, 3);
    expect(find.text('Le chapitre 1 existe en version complète.'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.select);
    expect(viewer.opened, ['Ch 0001 after {}']);
    expect(left(), isEmpty);
  });

  testWidgets('remote: staying is respected, for that chapter only; Back stays too', (tester) async {
    await open(tester);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.textContaining('version complète'), findsNothing);
    expect(left(), {'Ch 0001'});
    expect(viewer.opened, isEmpty);
    // The keys read again; no offer on the second page of the chapter, one on the next chapter.
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(container.read(bookViewerProvider).currentPage, 4);
    expect(find.textContaining('version complète'), findsNothing);
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(find.text('Le chapitre 2 existe en version complète.'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.textContaining('version complète'), findsNothing);
    expect(find.byType(BookViewerScreen), findsOneWidget);
    expect(left(), {'Ch 0001', 'Ch 0002'});
  });

  testWidgets('turning the page without an answer is staying, not when pages go by', (tester) async {
    await open(tester, input: InputDevice.pointer);
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(find.textContaining('version complète'), findsOneWidget);
    // Too fast: still offered on the next page of the chapter.
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(find.text('Le chapitre 1 existe en version complète.'), findsOneWidget);
    expect(left(), isEmpty);
    await press(tester, LogicalKeyboardKey.pageUp);
    await tester.pump(const Duration(seconds: 2));
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(find.textContaining('version complète'), findsNothing);
    expect(left(), {'Ch 0001'});
  });

  testWidgets('pages without a chapter: on a damaged page only', (tester) async {
    await open(tester, named: false, input: InputDevice.pointer);
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(find.textContaining('version complète'), findsNothing);
    await press(tester, LogicalKeyboardKey.pageDown);
    expect(find.text('Le chapitre 1 existe en version complète.'), findsOneWidget);
    await tester.tap(find.text('Rester dans le tome'));
    await _settle(tester);
    expect(find.textContaining('version complète'), findsNothing);
  });
}

/// The spinners of the pages never settle.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}
