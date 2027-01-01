import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/util/system_bars.dart';
import 'package:fladder/widgets/shared/fladder_slider.dart';

final _book = BookModel(
  parentName: null,
  path: '/books/S/S T01.cbz',
  name: 'S T01',
  id: '1',
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: 0,
  primaryRatio: null,
  userData: const UserData(),
  canDownload: true,
  canDelete: false,
);

class _Page extends BookPage {
  const _Page() : super(width: 100, height: 150);

  @override
  bool get isStrip => false;
  @override
  double get tileHeight => height;
  @override
  ImageProvider image(Size view) => throw UnimplementedError();
  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) => throw UnimplementedError();
}

class _Viewer extends BookViewerNotifier {
  _Viewer(super.ref, BookDownload? download, {bool isLoaded = false}) {
    state = isLoaded
        ? BookViewerModel(book: _book, pages: const [_Page(), _Page(), _Page()], currentPage: 1)
        : BookViewerModel(book: _book, loading: true, download: download);
  }
}

void main() {
  late BookViewController controller;

  Future<void> pump(
    WidgetTester tester, {
    BookDownload? download,
    bool open = true,
    bool isLoaded = false,
    BookReadingMode mode = BookReadingMode.vertical,
    Widget behind = const SizedBox.expand(),
    bool tapSides = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    controller = BookViewController();
    await tester.pumpWidget(
      ProviderScope(
        key: ValueKey((download, tapSides)),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          bookViewerProvider.overrideWith((ref) => _Viewer(ref, download, isLoaded: isLoaded)),
          currentBookReadingModeProvider.overrideWithValue(mode),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => AdaptiveLayout(
            data: const AdaptiveLayoutModel(
              viewSize: ViewSize.phone,
              layoutMode: LayoutMode.single,
              inputDevice: InputDevice.touch,
              platform: TargetPlatform.android,
              isDesktop: false,
              posterDefaults: PosterDefaults(size: 300, ratio: 0.55),
              controller: {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            child: child!,
          ),
          home: open
              ? Stack(
                  children: [
                    // The page behind, still drawn: dark icons, for a light theme.
                    AnnotatedRegion(value: barStyle(Brightness.dark), child: behind),
                    Material(
                      type: MaterialType.transparency,
                      child: BookViewerControls(
                        provider: bookDetailsProvider('S'),
                        viewController: controller,
                        onOpenBook: (_) {},
                      ),
                    ),
                  ],
                )
              : const SizedBox(),
        ),
      ),
    );
    await tester.pump();
    if (open && tapSides) {
      final container = ProviderScope.containerOf(tester.element(find.byType(BookViewerControls)));
      container.read(bookViewerSettingsProvider.notifier).update((state) => state.copyWith(tapSides: true));
      // Saved a moment later.
      await tester.pump(const Duration(seconds: 2));
    }
  }

  testWidgets('light status bar icons on the black reader, the icons of the app once it closes', (tester) async {
    for (final (theme, icons) in [(Brightness.light, Brightness.dark), (Brightness.dark, Brightness.light)]) {
      tester.platformDispatcher.platformBrightnessTestValue = theme;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await pump(tester);
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
      await pump(tester, open: false);
      expect(SystemChrome.latestStyle?.statusBarIconBrightness, icons, reason: '$theme');
    }
  });

  testWidgets('a big book: size and percentage; only the size when the total is unknown', (tester) async {
    await pump(tester, download: (received: 84 << 20, total: 285 << 20));
    // The space before the sign is one that doesn't break.
    expect(find.textContaining(RegExp(r'^84 Mo sur 285 Mo · 29\s%$')), findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(find.byType(CircularProgressIndicator)).value, closeTo(0.29, 0.01));
    await pump(tester, download: (received: 84 << 20, total: null));
    expect(find.text('84 Mo'), findsOneWidget);
    await pump(tester);
    expect(find.textContaining('Mo'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('the title: series and tome, not the name of the file', (tester) async {
    await pump(tester, isLoaded: true);
    expect(find.text('S · Tome 1'), findsOneWidget);
    expect(find.text('S T01'), findsNothing);
  });

  testWidgets('a finger on the bars: up and down go to the strip, sideways to the slider', (tester) async {
    for (final mode in [BookReadingMode.vertical, BookReadingMode.leftToRight]) {
      await pump(tester, isLoaded: true, mode: mode);
      final moves = <double?>[];
      final flings = <double>[];
      final pages = <int>[];
      controller.attach(
        controller,
        jumpToPage: pages.add,
        turn: (_) {},
        drag: mode == BookReadingMode.vertical ? moves.add : null,
        fling: mode == BookReadingMode.vertical ? flings.add : null,
      );
      final slider = find.byType(FladderSlider);
      await tester.fling(slider, const Offset(0, -200), 1500);
      await tester.pumpAndSettle();
      if (mode == BookReadingMode.vertical) {
        expect(moves.first, isNull);
        expect(moves.nonNulls.reduce((a, b) => a + b), lessThan(-100));
        expect(flings.single, lessThan(-500));
        expect(pages, isEmpty);
      } else {
        expect(moves, isEmpty);
      }
      pages.clear();
      moves.clear();
      await tester.drag(slider, const Offset(200, 0));
      await tester.pumpAndSettle();
      expect(moves, isEmpty);
      expect(pages, isNotEmpty);
      await pump(tester, open: false);
    }
  });

  testWidgets('phone, option on: the bars leave the strip its taps, and the button of the next chapter they cover', (
    tester,
  ) async {
    for (final (mode, on) in [
      (BookReadingMode.vertical, true),
      (BookReadingMode.vertical, false),
      (BookReadingMode.leftToRight, true),
    ]) {
      final taps = <Offset>[];
      var opened = 0;
      await pump(
        tester,
        isLoaded: true,
        mode: mode,
        tapSides: on,
        behind: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => taps.add(details.globalPosition),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 130),
              child: FilledButton(onPressed: () => opened++, child: const Text('Chapitre 2')),
            ),
          ),
        ),
      );
      final goesThrough = on && mode == BookReadingMode.vertical;
      final row = tester.getRect(find.byType(FladderSlider));
      final button = tester.getRect(find.text('Chapitre 2'));
      expect(button.bottom, lessThan(row.top));
      final title = tester.getCenter(find.text('S · Tome 1'));
      final below = Offset(row.center.dx, tester.getRect(find.byIcon(Icons.first_page_rounded)).bottom + 18);
      await tester.tapAt(title);
      await tester.tapAt(below);
      await tester.tapAt(button.center);
      await tester.pumpAndSettle();
      expect(taps, goesThrough ? [title, below] : isEmpty);
      expect(opened, goesThrough ? 1 : 0);
      taps.clear();
      // No chapter before nor after: both are greyed.
      await tester.tap(find.byIcon(IconsaxPlusLinear.forward));
      await tester.tap(find.byIcon(IconsaxPlusLinear.backward));
      await tester.tap(find.byIcon(Icons.first_page_rounded));
      await tester.tapAt(Offset(4, row.center.dy));
      await tester.pumpAndSettle();
      expect(taps, isEmpty);
      await pump(tester, open: false);
    }
  });

  testWidgets('computer: a click on the bars does nothing to the strip', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    var taps = 0;
    await pump(
      tester,
      isLoaded: true,
      tapSides: true,
      behind: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => taps++),
    );
    await tester.tapAt(tester.getCenter(find.text('S · Tome 1')));
    debugDefaultTargetPlatformOverride = null;
    expect(taps, 0);
  });
}
