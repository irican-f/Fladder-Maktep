import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/screens/book_viewer/book_vertical_reader.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';

late ui.Image _pixel;

/// There at once: files don't load in a widget test, and the spinners shown meanwhile would never settle.
class _Loaded extends ImageProvider<_Loaded> {
  const _Loaded();

  @override
  Future<_Loaded> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Loaded key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _pixel.clone())));
}

class _Loading extends _Loaded {
  @override
  ImageStreamCompleter loadImage(_Loaded key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(Completer<ImageInfo>().future);
}

class _Page extends BookPage {
  const _Page(double width, double height, {super.damage, this.isLoading = false})
    : super(width: width, height: height);

  final bool isLoading;

  @override
  bool get isStrip => height > 4096;

  @override
  double get tileHeight => isStrip ? 2048 : height;

  @override
  ImageProvider image(Size view) => const _Loaded();

  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) =>
      isLoading ? _Loading() : const _Loaded();
}

void main() {
  setUpAll(() async => _pixel = await createTestImage(width: 1, height: 1));

  // 150 pages of very different heights.
  final pages = [for (var i = 0; i < 150; i++) _Page(800, i % 7 == 3 ? 15000 : 900.0 + 137 * (i % 5))];
  late BookViewController controller;
  late List<int> seen;
  late List<bool> ends;
  late List<double> zooms;
  BookSpot? last;

  Future<void> open(WidgetTester tester, {int page = 1, double fraction = 0, Size? size, List<BookPage>? only}) async {
    tester.view.physicalSize = size ?? const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    controller = BookViewController();
    addTearDown(controller.dispose);
    seen = [];
    ends = [];
    zooms = [];
    last = null;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: FladderLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BookVerticalReader(
          pages: only ?? pages,
          initialPage: page,
          initialFraction: fraction,
          onScrolled: (spot) => last = spot,
          viewController: controller,
          onPageChanged: seen.add,
          onZoomChanged: zooms.add,
          onEndVisible: ends.add,
          endPage: const Text('end'),
        ),
      ),
    );
    await tester.pump();
  }

  double offset(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
  final layout = StripLayout(pages);
  const width = 1080 / 2.625;

  testWidgets('resumes at the saved page, building only what is around it', (tester) async {
    await open(tester, page: 120);
    expect(offset(tester), closeTo(layout.offsetOf(120, width), 0.01));
    expect(find.byType(Image).evaluate().length, lessThan(12));
    expect(seen, isEmpty);
    controller.scroll!(1);
    await tester.pumpAndSettle();
    controller.scroll!(-1);
    await tester.pumpAndSettle();
    controller.jumpToPage!(121);
    await tester.pumpAndSettle();
    expect(seen.last, 121);
  });

  testWidgets('remote: with the bar open, no arrow reaches the end page, except at the end', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final gear = FocusNode();
    final next = FocusNode();
    controller = BookViewController();
    addTearDown(gear.dispose);
    addTearDown(next.dispose);
    addTearDown(controller.dispose);
    // Few enough pages for the end to be built from the first one.
    final short = [for (var i = 0; i < 3; i++) const _Page(800, 300)];
    seen = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            BookVerticalReader(
              pages: short,
              initialPage: 1,
              viewController: controller,
              onPageChanged: seen.add,
              onZoomChanged: (_) {},
              onEndVisible: (_) {},
              endPage: Center(
                child: FilledButton(focusNode: next, onPressed: () {}, child: const Text('next')),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: IconButton(focusNode: gear, onPressed: () {}, icon: const Icon(Icons.settings)),
            ),
          ],
        ),
      ),
    );
    gear.requestFocus();
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.tab,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect((offset(tester), gear.hasFocus), (0.0, true), reason: key.keyLabel);
      expect(seen, isEmpty, reason: key.keyLabel);
    }
    controller.jumpToPage!(short.length + 1);
    await tester.pumpAndSettle();
    next.requestFocus();
    await tester.pumpAndSettle();
    expect(next.hasFocus, isTrue);
  });

  testWidgets('a finger on the bars moves the strip, and gives the page back that the slider showed', (tester) async {
    await open(tester, page: 80);
    final start = offset(tester);
    controller.drag!(null);
    expect(seen, [80]);
    controller.drag!(-120);
    await tester.pump();
    expect(offset(tester), closeTo(start + 120, 0.01));
    controller.fling!(-2000);
    await tester.pumpAndSettle();
    expect(offset(tester), greaterThan(start + 300));
  });

  testWidgets('dragging scrolls and reports the page at the top', (tester) async {
    await open(tester);
    await tester.drag(find.byType(BookVerticalReader), Offset(0, -layout.offsetOf(2, width) - 60));
    await tester.pumpAndSettle();
    expect(seen.last, 2);
    await tester.fling(find.byType(BookVerticalReader), const Offset(0, -300), 3000);
    await tester.pumpAndSettle();
    expect(offset(tester), greaterThan(layout.offsetOf(2, width) + 600));
  });

  testWidgets('zooming and turning the device keep the page', (tester) async {
    await open(tester, page: 80);
    final center = tester.getCenter(find.byType(BookVerticalReader));
    final first = await tester.startGesture(center - const Offset(40, 0));
    final second = await tester.startGesture(center + const Offset(40, 0), pointer: 7);
    for (var i = 0; i < 8; i++) {
      await first.moveBy(const Offset(-10, 0));
      await second.moveBy(const Offset(10, 0));
      await tester.pump();
    }
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    // Wider than the screen now, but the next books don't start wider than it.
    expect(zooms.last, 1);
    expect(last!.page, inInclusiveRange(79, 81));

    controller.jumpToPage!(80);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(2400, 1080);
    await tester.pumpAndSettle();
    controller.scroll!(1);
    await tester.pumpAndSettle();
    expect(last!.page, 80);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the end is reached once the last page was seen to its bottom', (tester) async {
    await open(tester, page: 0, only: const [_Page(800, 9000)]);
    controller.turn!(1);
    await tester.pumpAndSettle();
    expect(seen, [1]);
    controller.jumpToPage!(2);
    await tester.pumpAndSettle();
    expect(seen.last, 2);
    expect(ends.last, isTrue);
    expect(find.text('end'), findsOneWidget);
  });

  testWidgets('the wheel scrolls', (tester) async {
    await open(tester);
    final pointer = TestPointer(1, PointerDeviceKind.mouse)..hover(const Offset(100, 100));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, 200)));
    await tester.pumpAndSettle();
    expect(offset(tester), 200);
  });

  testWidgets('a wide screen starts with a strip that leaves room for a panel', (tester) async {
    double stripWidth() => tester.getSize(find.byType(Image).first).width;
    await open(tester, size: const Size(1920, 1080) * 2.625);
    expect(stripWidth(), closeTo(777.6, 0.1));
    controller.zoom!(1.2);
    await tester.pumpAndSettle();
    expect(stripWidth(), closeTo(777.6 * 1.2, 0.1));
    expect(zooms, [1.2]);
    for (var i = 0; i < 12; i++) {
      controller.zoom!(1.2);
    }
    await tester.pumpAndSettle();
    expect(zooms.last, closeTo(1920 / 777.6, 0.001));

    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(stripWidth(), closeTo(width, 0.1));
  });

  testWidgets('resumes inside a tall image, at another size too', (tester) async {
    // Page 4 is 15000 pixels tall.
    await open(tester, page: 4, fraction: 0.6);
    expect(offset(tester), closeTo(layout.offsetOf(4, width) + 0.6 * 15000 / 800 * width, 0.5));
    controller.scroll!(1);
    await tester.pumpAndSettle();
    final (:page, :fraction) = last!;
    expect(page, 4);
    expect(fraction, greaterThan(0.6));

    await tester.pumpWidget(const SizedBox());
    await open(tester, page: page, fraction: fraction, size: const Size(1280, 800) * 2.625);
    controller.scroll!(1);
    await tester.pumpAndSettle();
    expect(last!.page, 4);
    expect(last!.fraction, closeTo(fraction + 800 * 0.3 / (15000 / 800 * 576), 0.001));
  });

  testWidgets('damaged pages keep their place, and reading goes on to the end', (tester) async {
    const pages = [
      _Page(800, 1200),
      _Page(1000, 1500, damage: PageDamage.unreadable),
      _Page(800, 5000, damage: PageDamage.incomplete),
      _Page(1000, 1500, damage: PageDamage.unreadable),
    ];
    await open(tester, page: 2, only: pages);
    expect(offset(tester), closeTo(1.5 * width, 0.01));
    expect(find.text('Page 2 illisible'), findsOneWidget);
    expect(tester.getSize(find.byType(BookPageError).first).height, closeTo(1.5 * width, 1));
    controller.jumpToPage!(3);
    await tester.pumpAndSettle();
    expect(last!.page, 3);
    // Once, at the end of a page in three pieces.
    expect(find.text('Page incomplète', skipOffstage: false), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      controller.turn!(1);
      await tester.pumpAndSettle();
    }
    expect(seen.last, 5);
    expect(ends.last, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a piece that is not ready: a spinner in sight, over the same part of the preview', (tester) async {
    await open(tester, page: 1, only: const [_Page(800, 9000, isLoading: true)], fraction: 0.5);
    expect(find.byType(CircularProgressIndicator).hitTestable(), findsWidgets);
  });
}
