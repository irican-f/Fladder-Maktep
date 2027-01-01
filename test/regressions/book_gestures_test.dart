import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:extended_image/extended_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_vertical_reader.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_reader.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/poster_defaults.dart';

/// Dragging a zoomed page in every direction, and the double tap that zooms.

late ui.Image _picture;

class _Loaded extends ImageProvider<_Loaded> {
  const _Loaded(this.page);

  final int page;

  @override
  Future<_Loaded> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Loaded key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _picture.clone())));

  @override
  bool operator ==(Object other) => other is _Loaded && other.page == page;

  @override
  int get hashCode => page;
}

class _Page extends BookPage {
  const _Page(this.number) : super(width: 400, height: 600);

  final int number;

  @override
  bool get isStrip => false;

  @override
  double get tileHeight => height;

  @override
  ImageProvider image(Size view) => _Loaded(number);

  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) => _Loaded(number);
}

/// From a server: failed, or taller than its guess once it is there.
class _Streamed extends _Page {
  _Streamed(super.number);

  final ChangeNotifier _changes = ChangeNotifier();
  PageArrival _arrival = PageArrival.awaited;
  int retries = 0;

  void become(PageArrival arrival) {
    _arrival = arrival;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    _changes.notifyListeners();
  }

  @override
  double get height => isSized ? 900 : 600;
  @override
  PageArrival get arrival => _arrival;
  @override
  bool get isSized => _arrival == PageArrival.there;
  @override
  Listenable get changes => _changes;
  @override
  void retry() => retries++;
}

const _computer = Size(1280, 800);
const _phone = Size(411, 914);

void main() {
  setUpAll(() async => _picture = await createTestImage(width: 400, height: 600));

  final book = [for (var i = 1; i <= 10; i++) _Page(i)];
  late BookViewController controls;
  late int toggles;

  void show(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    controls = BookViewController();
    addTearDown(controls.dispose);
    toggles = 0;
    controls.visibilityChanged.addListener(() => toggles++);
  }

  Future<void> doubleTap(WidgetTester tester, Offset at, [PointerDeviceKind kind = PointerDeviceKind.touch]) async {
    await tester.tapAt(at, kind: kind);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(at, kind: kind);
    await tester.pumpAndSettle();
  }

  /// One pixel at a time, as a mouse moves: sideways, down, sideways...
  Future<void> dragInSteps(WidgetTester tester, Offset from, Offset travel) async {
    final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    var x = 0, y = 0;
    while (x < travel.dx.abs() || y < travel.dy.abs()) {
      if (x < travel.dx.abs()) {
        x++;
        await mouse.moveBy(Offset(travel.dx.sign, 0));
      }
      if (y < travel.dy.abs()) {
        y++;
        await mouse.moveBy(Offset(0, travel.dy.sign));
      }
      await tester.pump(const Duration(milliseconds: 4));
    }
    // Held still, so that nothing goes on after it.
    await tester.pump(const Duration(milliseconds: 200));
    await mouse.up();
    await tester.pumpAndSettle();
  }

  Future<void> click(WidgetTester tester, Offset at, [int after = 400]) async {
    await tester.tapAt(at, kind: PointerDeviceKind.mouse);
    for (var time = 0; time < after; time += 10) {
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  group('pages', () {
    late ExtendedPageController pages;
    late StateSetter rebuild;
    late double lastScale;
    late bool hasZoomed;

    /// As the reader's: quick turns add up.
    int? target;
    void turn(int direction) {
      final page = (target ?? pages.page!.round()) + direction;
      target = page;
      pages
          .animateToPage(page, duration: const Duration(milliseconds: 125), curve: Curves.easeInCubic)
          .whenComplete(() => target = target == page ? null : target);
    }

    Future<void> open(
      WidgetTester tester,
      Size size, {
      bool disableScrollOnZoom = false,
      ReadDirection direction = ReadDirection.leftToRight,
      bool doubleTapZoom = true,
      bool tapSides = true,
      bool keepPageZoom = true,
      InitZoomState initZoom = InitZoomState.contained,
    }) async {
      show(tester, size);
      target = null;
      pages = ExtendedPageController(initialPage: 5);
      addTearDown(pages.dispose);
      lastScale = initZoom == InitZoomState.covered ? 1.75 : 1;
      hasZoomed = false;
      final settings = BookViewerSettingsModel(
        disableScrollOnZoom: disableScrollOnZoom,
        readDirection: direction,
        doubleTapZoom: doubleTapZoom,
        tapSides: tapSides,
        keepPageZoom: keepPageZoom,
        initZoomState: initZoom,
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return ExtendedImageGesturePageView.builder(
                  itemCount: book.length,
                  controller: pages,
                  reverse: direction == ReadDirection.rightToLeft,
                  itemBuilder: (context, index) => BookViewerReader(
                    index: index + 1,
                    pages: book,
                    bookViewSettings: settings,
                    previousPage: () => turn(-1),
                    nextPage: () => turn(1),
                    viewController: controls,
                    lastScale: lastScale,
                    hasZoomed: hasZoomed,
                    newScale: (scale) {
                      hasZoomed = true;
                      lastScale = scale;
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    GestureDetails image(WidgetTester tester) => tester
        .state<ExtendedImageGestureState>(find.byWidgetPredicate((widget) => widget is ExtendedImageGesture).first)
        .gestureDetails!;
    Rect rect(WidgetTester tester) => image(tester).destinationRect!;

    Future<void> wheelTo(WidgetTester tester, double scale) async {
      final mouse = TestPointer(9, PointerDeviceKind.mouse)..hover(_computer.center(Offset.zero));
      while (image(tester).totalScale! < scale) {
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, -50)));
        await tester.pumpAndSettle();
      }
    }

    for (final option in [false, true]) {
      testWidgets('computer, double tap ${option ? 'on' : 'off'}: the next pages keep the zoom, or the whole page', (
        tester,
      ) async {
        await open(tester, _computer, doubleTapZoom: option, tapSides: option);
        Future<double> next(int direction) async {
          turn(direction);
          await tester.pumpAndSettle();
          return image(tester).totalScale!;
        }

        expect(await next(1), 1);
        await wheelTo(tester, 1.5);
        final zoomed = image(tester).totalScale!;
        expect(await next(1), zoomed);
        expect(await next(1), zoomed);
        expect(await next(-1), zoomed);

        // Redrawn, it stays where it was moved.
        await dragInSteps(tester, _computer.center(Offset.zero), const Offset(0, -60));
        final moved = rect(tester);
        rebuild(() {});
        await tester.pumpAndSettle();
        expect(rect(tester), moved);

        // Zoomed out past the whole page, which comes back to it: so do the next ones.
        final mouse = TestPointer(9, PointerDeviceKind.mouse)..hover(_computer.center(Offset.zero));
        for (var i = 0; i < 20; i++) {
          await tester.sendEventToBinding(mouse.scroll(const Offset(0, 50)));
          await tester.pump(const Duration(milliseconds: 30));
        }
        turn(1);
        await tester.pumpAndSettle();
        expect(image(tester).totalScale, 1);
        expect(await next(1), 1);
      });
    }

    testWidgets('computer: the zoom is not kept when the setting says no', (tester) async {
      await open(tester, _computer, keepPageZoom: false);
      await wheelTo(tester, 1.5);
      turn(1);
      await tester.pumpAndSettle();
      expect(image(tester).totalScale, 1);
    });

    testWidgets('computer: until something is zoomed, a book still opens with whole pages', (tester) async {
      await open(tester, _computer, initZoom: InitZoomState.covered);
      for (var i = 0; i < 3; i++) {
        expect(image(tester).totalScale, 1);
        turn(1);
        await tester.pumpAndSettle();
      }
      await wheelTo(tester, 1.5);
      final zoomed = image(tester).totalScale;
      turn(1);
      await tester.pumpAndSettle();
      expect(image(tester).totalScale, zoomed);
    });

    testWidgets('phone: the zoom is kept, and the whole page once zoomed out', (tester) async {
      await open(tester, _phone, doubleTapZoom: false, tapSides: false);
      Future<void> pinch(double by) async {
        final a = await tester.startGesture(const Offset(150, 450)),
            b = await tester.startGesture(const Offset(260, 450));
        for (var i = 0; i < 20; i++) {
          await a.moveBy(Offset(-by, 0));
          await b.moveBy(Offset(by, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await a.up();
        await b.up();
        await tester.pumpAndSettle();
      }

      await pinch(4);
      final zoomed = image(tester).totalScale!;
      expect(zoomed, greaterThan(1.3));
      turn(1);
      await tester.pumpAndSettle();
      expect(image(tester).totalScale, closeTo(zoomed, 0.001));
      await pinch(-2.5);
      await pinch(-2.5);
      expect(image(tester).totalScale, 1);
      turn(1);
      await tester.pumpAndSettle();
      expect(image(tester).totalScale, 1);
    });

    testWidgets('mouse: a zoomed page follows it in both directions at once', (tester) async {
      await open(tester, _computer);
      await wheelTo(tester, 3.5);
      final before = rect(tester);
      await dragInSteps(tester, _computer.center(Offset.zero), const Offset(-90, -120));
      final moved = rect(tester).topLeft - before.topLeft;
      expect(moved.dx, closeTo(-90, 3));
      expect(moved.dy, closeTo(-120, 3));
      expect(pages.page, 5);
    });

    testWidgets('mouse: reaching an edge on the way does not stop the other direction', (tester) async {
      await open(tester, _computer);
      await wheelTo(tester, 2.8);
      final before = rect(tester);
      final mouse = await tester.startGesture(_computer.center(Offset.zero), kind: PointerDeviceKind.mouse);
      Future<void> move(Offset step, int times) async {
        for (var i = 0; i < times; i++) {
          await mouse.moveBy(step);
          await tester.pump(const Duration(milliseconds: 4));
        }
      }

      await move(const Offset(0, 1), 30);
      await move(const Offset(-5, 0), 80);
      expect(rect(tester).right, closeTo(_computer.width, 0.5));
      await move(const Offset(0, 1), 100);
      expect(rect(tester).top - before.top, closeTo(130, 3));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(pages.page, 5);
    });

    testWidgets('mouse: a page narrower than the window moves down on a slanted drag', (tester) async {
      await open(tester, _computer);
      await wheelTo(tester, 1.8);
      expect(rect(tester).width, lessThan(_computer.width));
      final before = rect(tester);
      await dragInSteps(tester, _computer.center(Offset.zero), const Offset(-100, -100));
      expect(rect(tester).top - before.top, closeTo(-100, 3));
      expect(pages.page, 5);
    });

    testWidgets('a level drag from the edge of a zoomed page still turns it, unless the setting says no', (
      tester,
    ) async {
      for (final (disabled, page) in [(false, 6), (true, 5)]) {
        await open(tester, _computer, disableScrollOnZoom: disabled);
        await wheelTo(tester, 1.8);
        await dragInSteps(tester, const Offset(1100, 400), const Offset(-800, 0));
        expect(pages.page, page, reason: 'disableScrollOnZoom: $disabled');
        await tester.pumpWidget(const SizedBox());
      }
    });

    for (final (size, kind) in [(_phone, PointerDeviceKind.touch), (_computer, PointerDeviceKind.mouse)]) {
      testWidgets('${kind.name}: a double tap zooms where it is, the next one goes back', (tester) async {
        await open(tester, size);
        final fitted = rect(tester);
        // Near enough the middle for no edge of the page to come inside the window.
        final at = size.center(const Offset(15, 80));
        final under = (at - fitted.topLeft) / fitted.width;
        await doubleTap(tester, at, kind);
        final zoomed = rect(tester);
        expect(zoomed.width, closeTo(fitted.width * 2.5, 0.5));
        final now = (at - zoomed.topLeft) / zoomed.width;
        expect(now.dx, closeTo(under.dx, 0.01));
        expect(now.dy, closeTo(under.dy, 0.01));

        await dragInSteps(tester, at, const Offset(-20, -40));
        expect(rect(tester).topLeft - zoomed.topLeft, isNot(Offset.zero));

        await doubleTap(tester, at, kind);
        expect(image(tester).totalScale, 1.0);
        expect(lastScale, 1.0);
        expect(rect(tester), fitted);
        expect(toggles, 0);
        expect(pages.page, 5);

        await tester.timedDrag(
          find.byType(BookViewerReader),
          Offset(-size.width * 0.7, 0),
          const Duration(milliseconds: 200),
        );
        await tester.pumpAndSettle();
        expect(pages.page, 6);
      });
    }

    for (final (direction, right) in [(ReadDirection.leftToRight, 1), (ReadDirection.rightToLeft, -1)]) {
      testWidgets('${direction.name}: a click on the black turns the page, up to its edge', (tester) async {
        await open(tester, _computer, direction: direction);
        final page = rect(tester);
        await click(tester, Offset(page.right + 5, 400));
        expect(pages.page, 5 + right);
        await click(tester, Offset(page.left - 5, 400));
        expect(pages.page, 5);
        expect(toggles, 0);
        await click(tester, Offset(page.right - 5, 400));
        await click(tester, Offset(page.left + 5, 400));
        expect(pages.page, 5);
        expect(toggles, 2);
      });
    }

    testWidgets('quick clicks on the black each turn a page, and never zoom', (tester) async {
      await open(tester, _computer);
      for (var i = 0; i < 3; i++) {
        await click(tester, const Offset(1200, 400), 160);
      }
      await tester.pumpAndSettle();
      expect(pages.page, 8);
      expect(image(tester).totalScale, 1.0);
    });

    testWidgets('phone: quick taps at the edges of a page each turn one; once zoomed, two of them zoom out', (
      tester,
    ) async {
      await open(tester, _phone);
      for (final (x, page) in [(395.0, 8.0), (16.0, 5.0)]) {
        for (var i = 0; i < 3; i++) {
          await click(tester, Offset(x, 457), 160);
        }
        await tester.pumpAndSettle();
        expect(pages.page, page);
        expect(image(tester).totalScale, 1.0);
      }
      await doubleTap(tester, _phone.center(Offset.zero));
      expect(image(tester).totalScale, 2.5);
      await doubleTap(tester, const Offset(395, 457));
      expect(image(tester).totalScale, 1.0);
      expect(pages.page, 5);
      expect(toggles, 0);
    });

    testWidgets('a tap while the page still slides never goes back nor shows the controls', (tester) async {
      for (final (size, x) in [(_phone, 395.0), (_computer, 1200.0)]) {
        for (final wait in [60, 90, 110]) {
          await open(tester, size);
          await click(tester, Offset(x, 457), wait);
          await click(tester, Offset(x, 457));
          await tester.pumpAndSettle();
          // The finger stops the page halfway: both taps can count for one.
          expect(pages.page, greaterThanOrEqualTo(6), reason: '$x, $wait ms');
          expect(toggles, 0, reason: '$x, $wait ms');
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('a double tap over the border of the edges zooms', (tester) async {
      await open(tester, _phone);
      await tester.tapAt(const Offset(355, 457));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(368, 457));
      await tester.pumpAndSettle();
      expect(image(tester).totalScale, 2.5);
      expect((pages.page, toggles), (5, 0));
    });

    testWidgets('a zoomed page leaves only what is still black, which can be dragged too', (tester) async {
      await open(tester, _computer);
      await wheelTo(tester, 1.8);
      final page = rect(tester);
      await dragInSteps(tester, Offset(page.right + 20, 400), const Offset(0, -100));
      expect(rect(tester).top - page.top, closeTo(-100, 3));
      expect(pages.page, 5);
      await click(tester, Offset(page.right + 20, 400));
      expect(pages.page, 6);
    });

    test('both options are off until they are chosen', () {
      for (final settings in [BookViewerSettingsModel(), BookViewerSettingsModel.fromMap({})]) {
        expect((settings.doubleTapZoom, settings.tapSides), (false, false));
      }
    });

    for (final size in [_phone, _computer]) {
      testWidgets('options off, ${size.width}: the edges of the screen turn the page, the rest shows the controls', (
        tester,
      ) async {
        await open(tester, size, doubleTapZoom: false, tapSides: false);
        for (final (share, page, shown) in [
          (0.9, 6.0, 0),
          (0.2, 5.0, 0),
          // On a computer, still black there.
          (0.24, 5.0, 1),
          (0.5, 5.0, 2),
          (0.86, 5.0, 3),
        ]) {
          await click(tester, Offset(size.width * share, size.height / 2), 600);
          expect((pages.page, toggles), (page, shown), reason: '$share');
        }
      });
    }

    testWidgets('options off: a double tap never zooms in, it puts a pinched page back', (tester) async {
      await open(tester, _phone, doubleTapZoom: false, tapSides: false);
      final middle = _phone.center(Offset.zero);
      await doubleTap(tester, middle);
      expect(image(tester).totalScale, 1.0);
      final left = await tester.startGesture(middle - const Offset(40, 0), pointer: 20);
      final right = await tester.startGesture(middle + const Offset(40, 0), pointer: 21);
      for (var i = 0; i < 10; i++) {
        await left.moveBy(const Offset(-8, 0));
        await right.moveBy(const Offset(8, 0));
      }
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
      expect(image(tester).totalScale, greaterThan(1.5));
      await doubleTap(tester, middle);
      expect(image(tester).totalScale, 1.0);
      expect((pages.page, toggles), (5, 0));
    });

    testWidgets('options off: the mouse still drags a zoomed page in both directions', (tester) async {
      await open(tester, _computer, doubleTapZoom: false, tapSides: false);
      await wheelTo(tester, 4);
      final before = rect(tester);
      await dragInSteps(tester, _computer.center(Offset.zero), const Offset(-80, -80));
      final moved = rect(tester).topLeft - before.topLeft;
      expect(moved.dx, closeTo(-80, 3));
      expect(moved.dy, closeTo(-80, 3));
      expect(pages.page, 5);
    });

    testWidgets('phone: the black above and below still shows the controls', (tester) async {
      await open(tester, _phone);
      await click(tester, const Offset(200, 20));
      expect(toggles, 1);
      expect(pages.page, 5);
    });

    testWidgets('one tap still shows the controls, without moving the zoomed page', (tester) async {
      await open(tester, _phone);
      await doubleTap(tester, _phone.center(const Offset(50, 50)));
      final zoomed = rect(tester);
      await tester.tapAt(_phone.center(Offset.zero));
      await tester.pump(const Duration(milliseconds: 400));
      expect(toggles, 1);
      // What the reader does when the controls show.
      rebuild(() {});
      await tester.pumpAndSettle();
      expect(rect(tester), zoomed);
    });
  });

  group('strip', () {
    late List<double> kept;
    late int pressed;

    Future<void> open(
      WidgetTester tester,
      Size size, {
      int page = 5,
      bool gestures = true,
      List<BookPage>? pages,
    }) async {
      show(tester, size);
      kept = [];
      pressed = 0;
      await tester.pumpWidget(
        MaterialApp(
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
          home: BookVerticalReader(
            pages: pages ?? book,
            initialPage: page,
            doubleTapZoom: gestures,
            tapSides: gestures,
            viewController: controls,
            onPageChanged: (_) {},
            onZoomChanged: kept.add,
            onEndVisible: (_) {},
            endPage: Center(
              child: FilledButton(onPressed: () => pressed++, child: const Text('next')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    double offset(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
    Rect strip(WidgetTester tester) => tester.getRect(find.byType(Image).first);

    for (final (size, kind) in [(_phone, PointerDeviceKind.touch), (_computer, PointerDeviceKind.mouse)]) {
      testWidgets('${kind.name}: a double tap zooms where it is, it then moves both ways, the next one goes back', (
        tester,
      ) async {
        await open(tester, size);
        final before = strip(tester);
        final start = offset(tester);
        final at = size.center(const Offset(40, 60));
        await doubleTap(tester, at, kind);
        final zoomed = strip(tester);
        expect(zoomed.width, closeTo(before.width * 2.5, 0.5));
        expect((at.dx - zoomed.left) / zoomed.width, closeTo((at.dx - before.left) / before.width, 0.01));
        expect(offset(tester) + at.dy, closeTo((start + at.dy) * 2.5, 1));

        final top = offset(tester);
        await dragInSteps(tester, at, const Offset(-20, -90));
        expect(strip(tester).left - zoomed.left, closeTo(-20, 3));
        expect(offset(tester) - top, closeTo(90, 3));

        await doubleTap(tester, at, kind);
        expect(strip(tester).width, closeTo(before.width, 0.01));
        expect(strip(tester).left, closeTo(before.left, 0.01));
        expect(toggles, 0);
        // Not the width the next books open with.
        expect(kept, isEmpty);
      });
    }

    testWidgets('a click on the black goes on or back by a screen', (tester) async {
      await open(tester, _computer);
      final start = offset(tester);
      await click(tester, Offset(strip(tester).right + 5, 400));
      expect(offset(tester), closeTo(start + _computer.height * 0.9, 1));
      await click(tester, Offset(strip(tester).left - 5, 400));
      expect(offset(tester), closeTo(start, 1));
      expect(toggles, 0);
      // The end page is not beside the strip.
      controls.jumpToPage!(11);
      await tester.pumpAndSettle();
      final end = offset(tester);
      await click(tester, const Offset(100, 400));
      expect(offset(tester), end);
      expect(toggles, 1);
    });

    testWidgets('phone: a tap at the bottom goes on by a screen, at the top it goes back', (tester) async {
      await open(tester, _phone);
      final (start, before) = (offset(tester), strip(tester).width);
      final screen = _phone.height * 0.9;
      await tester.tapAt(const Offset(200, 850));
      await tester.pumpAndSettle();
      expect(offset(tester), closeTo(start + screen, 1));
      await tester.tapAt(const Offset(200, 60));
      await tester.pumpAndSettle();
      expect(offset(tester), closeTo(start, 1));
      // Quick ones each count, and never zoom.
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(const Offset(200, 850));
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.pumpAndSettle();
      expect(offset(tester), closeTo(start + screen * 3, 1));
      expect(strip(tester).width, before);
      expect(toggles, 0);
    });

    testWidgets('phone: a finger that stops a fling at the bottom goes no further', (tester) async {
      await open(tester, _phone, page: 2);
      await tester.flingFrom(const Offset(200, 600), const Offset(0, -200), 2000);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      final finger = await tester.startGesture(const Offset(200, 850));
      await tester.pump(const Duration(milliseconds: 50));
      final stopped = offset(tester);
      await finger.up();
      await tester.pumpAndSettle();
      expect(offset(tester), stopped);
      expect(toggles, 0);
      // The next tap counts again.
      await tester.tapAt(const Offset(200, 850));
      await tester.pumpAndSettle();
      expect(offset(tester), closeTo(stopped + _phone.height * 0.9, 1));
    });

    testWidgets('phone, option off: the bottom and the top only show the controls', (tester) async {
      await open(tester, _phone, gestures: false);
      final start = offset(tester);
      await tester.tapAt(const Offset(200, 850));
      await tester.tapAt(const Offset(200, 60));
      await tester.pumpAndSettle();
      expect(offset(tester), start);
      expect(toggles, 2);
    });

    testWidgets('computer: a click at the bottom of the strip only shows the controls', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      await open(tester, _computer);
      final start = offset(tester);
      await click(tester, const Offset(640, 780));
      expect(offset(tester), start);
      expect(toggles, 1);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('options off: a tap shows the controls at once, everywhere, and nothing zooms', (tester) async {
      await open(tester, _computer, gestures: false);
      final (start, before) = (offset(tester), strip(tester));
      for (final x in [20.0, 640.0, 1260.0]) {
        toggles = 0;
        await click(tester, Offset(x, 400), 20);
        expect(toggles, 1, reason: '$x');
        await click(tester, Offset(x, 400));
        expect(toggles, 2, reason: '$x');
      }
      expect((offset(tester), strip(tester)), (start, before));
    });

    testWidgets('after a pinch, it goes back to the width of the screen', (tester) async {
      await open(tester, _phone);
      controls.zoom!(2);
      await tester.pumpAndSettle();
      await doubleTap(tester, _phone.center(Offset.zero));
      expect(strip(tester).width, closeTo(_phone.width, 0.01));
    });

    testWidgets('one tap shows the controls, two far apart show and hide them', (tester) async {
      await open(tester, _phone);
      await tester.tapAt(const Offset(200, 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(toggles, 1);
      await tester.tapAt(const Offset(50, 300));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(350, 600));
      await tester.pump(const Duration(milliseconds: 400));
      expect(toggles, 3);
    });

    testWidgets('a tap then a drag scrolls, and the tap still counts', (tester) async {
      await open(tester, _phone);
      final width = strip(tester).width;
      final start = offset(tester);
      final at = _phone.center(Offset.zero);
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      final finger = await tester.startGesture(at);
      // Long enough for the second tap to be taken for one.
      await tester.pump(const Duration(milliseconds: 150));
      await finger.moveBy(const Offset(0, -40));
      await finger.moveBy(const Offset(0, -40));
      await tester.pump(const Duration(milliseconds: 400));
      await finger.up();
      await tester.pumpAndSettle();
      expect(offset(tester), greaterThan(start + 30));
      expect(strip(tester).width, width);
      expect(toggles, 1);
    });

    testWidgets('a slow double tap still zooms, without showing the controls', (tester) async {
      await open(tester, _phone);
      final width = strip(tester).width;
      await tester.tapAt(const Offset(200, 400));
      await tester.pump(const Duration(milliseconds: 220));
      final finger = await tester.startGesture(const Offset(200, 400));
      await tester.pump(const Duration(milliseconds: 90));
      await finger.up();
      await tester.pumpAndSettle();
      expect(strip(tester).width, closeTo(width * 2.5, 0.5));
      expect(toggles, 0);
    });

    testWidgets('phone: a double tap over the border of the bottom zooms', (tester) async {
      await open(tester, _phone);
      final width = strip(tester).width;
      await tester.tapAt(const Offset(200, 680));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(200, 690));
      await tester.pumpAndSettle();
      expect(strip(tester).width, closeTo(width * 2.5, 0.5));
      expect(toggles, 0);
    });

    testWidgets('phone: the button of a page that failed answers at the bottom too, beside it the strip goes on', (
      tester,
    ) async {
      final failed = _Streamed(6)..become(PageArrival.failed);
      await open(tester, _phone, pages: [...book.take(5), failed, ...book.skip(6)]);
      final button = find.byType(FilledButton).first;
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable)).position;
      scroll.jumpTo(scroll.pixels + tester.getCenter(button).dy - 780);
      await tester.pumpAndSettle();
      final start = offset(tester);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect((failed.retries, offset(tester)), (1, start));
      await tester.tapAt(const Offset(30, 780));
      await tester.pumpAndSettle();
      expect(failed.retries, 1);
      expect(offset(tester), closeTo(start + _phone.height * 0.9, 1));
      expect(toggles, 0);
    });

    testWidgets('a page above that comes while it zooms does not move what is tapped', (tester) async {
      final late = _Streamed(1);
      await open(tester, _phone, pages: [late, ...book.skip(1)]);
      const at = Offset(200, 457);
      // From there to the end of the pages, which what comes above does not change.
      double under() {
        final end = tester.state<ScrollableState>(find.byType(Scrollable)).position.maxScrollExtent;
        return (end - offset(tester) - at.dy) / strip(tester).width;
      }

      final before = under();
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(at);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      late.become(PageArrival.there);
      await tester.pumpAndSettle();
      expect(strip(tester).width, closeTo(_phone.width * 2.5, 0.5));
      expect(under(), closeTo(before, 0.01));
    });

    testWidgets('a width changed while zoomed is not kept once back', (tester) async {
      await open(tester, _computer);
      final at = _computer.center(Offset.zero);
      await doubleTap(tester, at, PointerDeviceKind.mouse);
      controls.zoom!(1 / 1.1);
      await tester.pumpAndSettle();
      expect(kept, hasLength(1));
      await doubleTap(tester, at, PointerDeviceKind.mouse);
      expect(kept.last, 1);
    });

    testWidgets('a button on the strip answers at once', (tester) async {
      await open(tester, _phone, page: 11);
      await tester.tap(find.text('next'));
      await tester.pump();
      expect(pressed, 1);
      expect(toggles, 0);
    });

    testWidgets('closing the reader between two taps, or while it zooms, breaks nothing', (tester) async {
      await open(tester, _phone);
      await tester.tapAt(const Offset(200, 400));
      await tester.pumpWidget(const SizedBox());
      await open(tester, _phone);
      await tester.tapAt(const Offset(200, 400));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tapAt(const Offset(200, 400));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  });
}
