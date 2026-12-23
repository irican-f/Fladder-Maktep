import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/books/book_page.dart';

class _Page extends BookPage {
  const _Page(double width, double height, {this.isStrip = false}) : super(width: width, height: height);

  @override
  final bool isStrip;

  @override
  double get tileHeight => isStrip ? 2048 : height;

  @override
  ImageProvider image(Size view) => throw UnimplementedError();

  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) => throw UnimplementedError();
}

void main() {
  test('pages follow the natural order, folder by folder', () {
    final names = ['ch 10/1.jpg', '10.jpg', 'ch 2/02.jpg', '2.jpg', 'ch 2/1.jpg', '1.jpg', 'ch 2/10.jpg']
      ..sort(comparePageNames);
    expect(names, ['1.jpg', '2.jpg', '10.jpg', 'ch 2/1.jpg', 'ch 2/02.jpg', 'ch 2/10.jpg', 'ch 10/1.jpg']);
  });

  test('only visible images are pages', () {
    for (final name in ['1.jpg', 'a/2.PNG', r'a\3.webp', './4.jpg']) {
      expect(isPageFile(name), isTrue, reason: name);
    }
    for (final name in ['__MACOSX/1.jpg', '__MACOSX/a/._1.jpg', '.hidden.jpg', 'a/._1.jpg', 'ComicInfo.xml', 'jpg']) {
      expect(isPageFile(name), isFalse, reason: name);
    }
  });

  test('vertical when most pages are more than twice as tall as wide', () {
    const tall = _Page(800, 5000);
    const flat = _Page(800, 1200);
    expect(looksVertical([tall, tall, flat]), isTrue);
    expect(looksVertical([tall, flat]), isFalse);
    expect(looksVertical([const _Page(800, 1600)]), isFalse);
    expect(looksVertical([]), isFalse);
  });

  group('strip layout', () {
    final layout = StripLayout([
      const _Page(800, 1200),
      const _Page(800, 15000, isStrip: true),
      const _Page(690, 1000),
      const _Page(1000, 1001),
    ]);

    test('cuts tall pages', () {
      expect(layout.tiles.map((e) => e.page), [0, ...List.filled(8, 1), 2, 3]);
    });

    test('the offset of a page leads back to it, at any width', () {
      for (final width in [360.0, 411.4, 1080.0, 1919.7]) {
        for (var page = 1; page <= 4; page++) {
          final offset = layout.offsetOf(page, width);
          expect(layout.pageAt(offset, width), page);
          if (page > 1) {
            expect(layout.pageAt(offset - 2, width), page - 1);
          }
        }
      }
    });

    test('pieces add up to the strip without drifting', () {
      for (final ratio in [1.0, 2.625, 3.0]) {
        var top = 0.0;
        for (var i = 0; i < layout.tiles.length; i++) {
          expect(top, closeTo(layout.tiles[i].top * 411.4, 0.51 / ratio));
          top += layout.extentOf(i, 411.4, ratio);
        }
        expect(top, closeTo(layout.height * 411.4, 0.51 / ratio));
      }
    });
  });
}
