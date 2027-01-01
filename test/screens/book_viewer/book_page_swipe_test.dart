import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:extended_image/extended_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_page_gesture.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_reader.dart';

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

void main() {
  setUpAll(() async => _picture = await createTestImage(width: 400, height: 600));

  const size = Size(411, 914);
  late ExtendedPageController pages;

  Future<void> open(WidgetTester tester, ReadDirection direction) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    // Android's.
    tester.view.gestureSettings = const ui.GestureSettings(physicalTouchSlop: 8);
    addTearDown(tester.view.reset);
    pages = ExtendedPageController(initialPage: 5);
    final controls = BookViewController();
    addTearDown(controls.dispose);
    addTearDown(pages.dispose);
    final book = [for (var i = 1; i <= 10; i++) _Page(i)];
    final settings = BookViewerSettingsModel(readDirection: direction);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ExtendedImageGesturePageView.builder(
            itemCount: book.length,
            controller: pages,
            reverse: direction == ReadDirection.rightToLeft,
            itemBuilder: (context, index) => BookViewerReader(
              index: index + 1,
              pages: book,
              bookViewSettings: settings,
              previousPage: () {},
              nextPage: () {},
              viewController: controls,
              lastScale: 1,
              newScale: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// A finger as a screen reports it: 120 positions a second.
  Future<void> swipe(WidgetTester tester, Offset along, double share, int milliseconds) async {
    final travel = along * (size.width * share);
    final from = size.center(Offset.zero) - travel / 2;
    final gesture = await tester.startGesture(from);
    const step = Duration(microseconds: 8333);
    var time = Duration.zero;
    while (time.inMicroseconds < milliseconds * 1000) {
      time += step;
      await gesture.moveTo(
        from + travel * (time.inMicroseconds / milliseconds / 1000).clamp(0.0, 1.0),
        timeStamp: time,
      );
      await tester.pump(step);
    }
    await gesture.up(timeStamp: time);
    await tester.pumpAndSettle();
  }

  for (final (direction, next) in [
    (ReadDirection.leftToRight, const Offset(-1, 0)),
    (ReadDirection.rightToLeft, const Offset(1, 0)),
  ]) {
    testWidgets('${direction.name}: a swipe turns one page, however fast', (tester) async {
      await open(tester, direction);
      final wrong = <String>[];
      for (final (share, milliseconds) in [(0.25, 90), (0.6, 300), (0.6, 160), (0.6, 120), (0.6, 60), (0.9, 50)]) {
        for (final (along, turned) in [(next, 1), (-next, -1)]) {
          final before = pages.page!;
          await swipe(tester, along, share, milliseconds);
          if (pages.page != before + turned) {
            wrong.add('$share of the screen in $milliseconds ms: ${pages.page! - before} for $turned');
            pages.jumpToPage((before + turned).round());
            await tester.pumpAndSettle();
          }
        }
      }
      expect(wrong, isEmpty);
    });
  }

  testWidgets('two fingers still zoom, and one then moves the image, not the page', (tester) async {
    await open(tester, ReadDirection.leftToRight);
    ExtendedImageGestureState image() => tester.state(find.byType(BookPageGesture).first);
    final center = size.center(Offset.zero);
    final first = await tester.startGesture(center - const Offset(30, 0));
    final second = await tester.startGesture(center + const Offset(30, 0), pointer: 7);
    for (var i = 0; i < 6; i++) {
      await first.moveBy(const Offset(-15, 0));
      await second.moveBy(const Offset(15, 0));
      await tester.pump();
    }
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(image().gestureDetails!.totalScale, greaterThan(1.5));
    final offset = image().gestureDetails!.offset!;
    await swipe(tester, const Offset(-1, 0), 0.25, 300);
    expect(image().gestureDetails!.offset!.dx, lessThan(offset.dx));
    expect(pages.page, 5);
  });
}
