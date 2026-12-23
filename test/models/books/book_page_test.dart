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

  group('webtoon guess', () {
    List<BookPage> pages(List<double> ratios) => [for (final ratio in ratios) _Page(800, 800 * ratio)];

    test('a real chapter: strips, cover, title card, cut panel (Solo Leveling Ragnarok T04)', () {
      const chapter = [
        1.3,
        1.7,
        13.6,
        14.7,
        12.6,
        14.7,
        15.7,
        15.4,
        16.3,
        16.2,
        16.3,
        15.8,
        14.4,
        12.9,
        16.3,
        16.3,
        2.2,
      ];
      expect(looksVertical(pages(chapter)), isTrue);
    });

    test('strips hold the height even when short pages are more numerous', () {
      expect(looksVertical(pages([...List.filled(12, 1.5), 20, 18, 16])), isTrue);
    });

    test('a manga or BD with a few fold-outs stays page by page', () {
      expect(looksVertical(pages([...List.filled(180, 1.45), 4, 4, 5, 3.5])), isFalse);
      expect(looksVertical(pages(List.filled(48, 1.35))), isFalse);
    });

    test('two strips are not enough, nor is no page', () {
      expect(looksVertical(pages([1.4, 20, 20])), isFalse);
      expect(looksVertical([]), isFalse);
    });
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
