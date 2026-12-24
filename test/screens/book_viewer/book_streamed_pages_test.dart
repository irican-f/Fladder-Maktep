import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/screens/book_viewer/book_vertical_reader.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';
import 'package:fladder/screens/book_viewer/book_viewer_keys.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

late ui.Image _pixel;

class _Loaded extends ImageProvider<_Loaded> {
  const _Loaded();

  @override
  Future<_Loaded> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Loaded key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _pixel.clone())));
}

/// Comes when the test says so.
class _Page extends BookPage with ChangeNotifier {
  _Page() : super(width: 800, height: 0);

  double? _height;
  PageArrival _arrival = PageArrival.awaited;
  int retries = 0;

  void arrive(double height) {
    _height = height;
    _arrival = PageArrival.there;
    notifyListeners();
  }

  void fail() {
    _arrival = PageArrival.failed;
    notifyListeners();
  }

  @override
  double get height => _height ?? 1200;

  @override
  bool get isSized => _height != null;

  @override
  PageArrival get arrival => _arrival;

  @override
  Listenable get changes => this;

  @override
  void retry() {
    retries++;
    _arrival = PageArrival.awaited;
    notifyListeners();
  }

  @override
  bool get isStrip => height > 4096;

  @override
  double get tileHeight => isStrip ? 2048 : height;

  @override
  ImageProvider image(Size view) => const _Loaded();

  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) => const _Loaded();
}

void main() {
  setUpAll(() async => _pixel = await createTestImage(width: 1, height: 1));

  const width = 1080 / 2.625;
  late List<_Page> pages;
  late BookViewController controller;
  BookSpot? last;
  late List<int> seen;
  late List<bool> ends;

  Future<void> open(WidgetTester tester, {int page = 1, double fraction = 0, int count = 60, FocusNode? other}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    pages = [for (var i = 0; i < count; i++) _Page()];
    controller = BookViewController();
    addTearDown(controller.dispose);
    last = null;
    seen = [];
    ends = [];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: FladderLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AdaptiveLayout(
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
          child: BookViewerKeys(
            viewController: controller,
            mode: BookReadingMode.vertical,
            child: BookVerticalReader(
              pages: pages,
              initialPage: page,
              initialFraction: fraction,
              onScrolled: (spot) => last = spot,
              viewController: controller,
              onPageChanged: seen.add,
              onZoomChanged: (_) {},
              onEndVisible: ends.add,
              endPage: const Text('end'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  ScrollPosition position(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable)).position;

  /// Where the top of a page is on screen.
  double topOf(WidgetTester tester, int page) => StripLayout(pages).offsetOf(page, width) - position(tester).pixels;

  /// Spinners never settle.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('opens at the saved place, and stays there whatever comes before the user moves', (tester) async {
    await open(tester, page: 30, fraction: 0.6);
    for (final (page, height) in [(29, 9000.0), (31, 700.0), (30, 15000.0), (2, 300.0), (45, 12000.0)]) {
      pages[page - 1].arrive(height);
      await settle(tester);
      final here = pages[29].height;
      expect(topOf(tester, 30), closeTo(-0.6 * here / 800 * width, 0.5), reason: 'after $page');
    }
    // Nothing was said: nothing would be saved.
    expect((last, seen.length), (null, 0));
  });

  testWidgets('opened on a last page that fits, or whose size is a guess: nothing is reported', (tester) async {
    // Opened on it: the other pages come, then it, and the user does nothing.
    await open(tester, page: 3, count: 3);
    for (final page in [2, 1, 3]) {
      pages[page - 1].arrive(300);
      await settle(tester);
    }
    expect((seen.length, ends.length), (0, 0));
    pages[2].fail();
    await settle(tester);
    expect((seen.length, ends.length), (0, 0));
  });

  testWidgets('the slider, or a scroll, to a last page that is not there does not reach the end', (tester) async {
    await open(tester, count: 5);
    pages[0].arrive(1200);
    controller.jumpToPage!(5);
    await settle(tester);
    pages[2].arrive(700);
    await settle(tester);
    expect((seen.contains(6), ends.contains(true)), (false, false));
    for (var i = 0; i < 4; i++) {
      controller.turn!(1);
      await settle(tester);
    }
    expect((seen.contains(6), ends.contains(true)), (false, false));
    controller.jumpToPage!(5);
    await settle(tester);
    pages[4].arrive(9000);
    await settle(tester);
    expect((seen.last, ends.contains(true)), (5, false));
    for (var i = 0; i < 8; i++) {
      controller.turn!(1);
      await settle(tester);
    }
    expect((seen.last, ends.last), (6, true));
  });

  testWidgets('OK on a remote asks for any page that failed on screen', (tester) async {
    await open(tester, page: 4, count: 5);
    pages[3].arrive(300);
    pages[4].fail();
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(pages[4].retries, 1);
  });

  testWidgets('while reading, the page there does not move, whatever comes above and below it', (tester) async {
    await open(tester, page: 30);
    pages[29].arrive(1600);
    await settle(tester);
    controller.drag!(-100);
    await settle(tester);
    final top = topOf(tester, 30);
    for (final (page, height) in [(31, 9000.0), (29, 14000.0), (28, 200.0), (1, 5000.0), (33, 100.0)]) {
      pages[page - 1].arrive(height);
      await settle(tester);
      // Less than a pixel of the screen.
      expect(topOf(tester, 30), closeTo(top, 1 / 2.625), reason: 'after $page');
    }

    // Going back: page 29 is a guess no more, and page 27 above it comes while page 28 shows.
    controller.drag!(1.0 * 14000 / 800 * width + 150);
    await settle(tester);
    expect(last!.page, inInclusiveRange(27, 28));
    final below = topOf(tester, 29);
    pages[26].arrive(8000);
    await settle(tester);
    expect(topOf(tester, 29), closeTo(below, 1 / 2.625));
  });

  testWidgets('zoomed, the page there does not move either', (tester) async {
    await open(tester, page: 30);
    pages[29].arrive(3000);
    await settle(tester);
    controller.zoom!(1.5);
    await settle(tester);
    double shown() => tester.getTopLeft(find.byType(Image).first).dy;
    final before = shown();
    pages[10].arrive(15000);
    pages[28].arrive(9000);
    await settle(tester);
    expect(shown(), closeTo(before, 0.5));
  });

  testWidgets('a fling goes on through what comes', (tester) async {
    await open(tester, page: 30);
    for (final page in pages.sublist(29, 40)) {
      page.arrive(1200);
    }
    await settle(tester);
    controller.fling!(-3000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final before = topOf(tester, 33);
    pages[3].arrive(15000);
    await tester.pump();
    expect(topOf(tester, 33), closeTo(before, 40));
    await tester.pump(const Duration(milliseconds: 100));
    // Still moving the same way.
    expect(topOf(tester, 33), lessThan(before - 50));
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a key press under way ends where it should', (tester) async {
    await open(tester, page: 30);
    pages[29].arrive(1200);
    pages[30].arrive(1200);
    await settle(tester);
    controller.turn!(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    pages[5].arrive(15000);
    await settle(tester);
    expect(topOf(tester, 30), closeTo(-0.9 * 2400 / 2.625, 1));
  });

  testWidgets('a jump lands on the page, and stays on it when it comes; the end stays the end', (tester) async {
    await open(tester);
    controller.jumpToPage!(50);
    await settle(tester);
    pages[48].arrive(9000);
    pages[49].arrive(12000);
    await settle(tester);
    expect(topOf(tester, 50), closeTo(0, 0.5));
    expect(seen.last, 50);
    pages[59].arrive(1200);
    controller.jumpToPage!(61);
    await settle(tester);
    pages[58].arrive(20000);
    await settle(tester);
    expect(find.text('end').hitTestable(), findsOneWidget);
    expect(seen.last, 61);
  });

  testWidgets('a page that failed says it alone, and the focus stays with the reader', (tester) async {
    await open(tester, page: 30);
    pages[30].arrive(1200);
    final focus = FocusManager.instance.primaryFocus;
    pages[29].fail();
    await settle(tester);
    expect(find.text("La page 30 n'a pas pu être chargée"), findsOneWidget);
    expect(find.byType(BookPageError), findsOneWidget);
    expect(FocusManager.instance.primaryFocus, focus);
    await tester.tap(find.text('Réessayer'));
    await settle(tester);
    expect(pages[29].retries, 1);
    expect(find.byType(BookPageError), findsNothing);

    pages[29].fail();
    await settle(tester);
    // OK on a remote.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(pages[29].retries, 2);
    pages[29].arrive(1300);
    await settle(tester);
    expect(FocusManager.instance.primaryFocus, focus);
    expect(find.byType(Image), findsWidgets);
  });
}
