import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/book_file_io.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/page_repair.dart';

/// Each row has its own colour, so that what is kept can be told.
img.Image _picture(int width, int height) {
  final image = img.Image(width: width, height: height);
  for (final pixel in image) {
    pixel.setRgb(pixel.y * 255 ~/ height, (pixel.x * 7) % 256, (pixel.x + pixel.y) % 90);
  }
  return image;
}

Uint8List _cut(Uint8List bytes, double share) => Uint8List.sublistView(bytes, 0, (bytes.length * share).round());

void main() {
  final picture = _picture(320, 1600);
  final files = {
    'jpeg': img.encodeJpg(picture),
    'jpeg 4:2:0': img.encodeJpg(picture, chroma: img.JpegChroma.yuv420),
    'grey jpeg': img.encodeJpg(img.grayscale(_picture(320, 1600)).convert(numChannels: 1)),
    'png': img.encodePng(picture),
  };

  files.forEach((name, bytes) {
    test('$name: a whole file is left as it is', () {
      final page = checkPage(bytes);
      expect(page.damage, PageDamage.none);
      expect(page.size, (width: 320, height: 1600));
      expect(identical(page.bytes, bytes), isTrue);
      final withJunk = Uint8List.fromList([...bytes, ...List.filled(600, 0)]);
      expect(checkPage(withJunk).damage, name == 'png' ? isNot(PageDamage.unreadable) : PageDamage.none);
    });

    test('$name: a cut file shows its top, exactly', () {
      final whole = img.decodeImage(bytes)!;
      var previous = 0;
      for (final share in [0.3, 0.6, 0.95]) {
        final (bytes: kept, :size, :damage) = checkPage(_cut(bytes, share));
        expect(damage, PageDamage.incomplete);
        expect(size.width, 320);
        expect(size.height, inExclusiveRange(previous, 1600));
        previous = size.height;
        final shown = img.decodeImage(kept)!;
        expect((shown.width, shown.height), (320, size.height));
        for (final y in [0, size.height ~/ 2, size.height - 20]) {
          for (final x in [3, 160, 317]) {
            expect(shown.getPixel(x, y).r, closeTo(whole.getPixel(x, y).r, 3), reason: '$share $x,$y');
          }
        }
      }
      expect(previous, greaterThan(1300));
    });

    test('$name: almost nothing left can not be read', () {
      final page = checkPage(_cut(bytes, 0.001));
      expect(page.damage, PageDamage.unreadable);
      expect(page.size, unknownPageSize);
    });
  });

  test('empty, text, or noise after an image header', () {
    for (final bytes in [
      Uint8List(0),
      Uint8List.fromList('not an image'.codeUnits),
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 4, 1, 2, 9, 9, 9, 9]),
      Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82]),
    ]) {
      expect(checkPage(bytes).damage, PageDamage.unreadable, reason: '$bytes');
    }
  });

  test('a book with damaged pages opens; a cut strip is cut into pieces like another', () async {
    final folder = Directory.systemTemp.createTempSync('page_repair_test');
    final strip = _cut(img.encodeJpg(_picture(400, 12000)), 0.6);
    final archive = Archive()
      ..add(ArchiveFile.bytes('1.jpg', files['jpeg']!))
      ..add(ArchiveFile.bytes('2.jpg', Uint8List(0)))
      ..add(ArchiveFile.bytes('3.jpg', strip))
      ..add(ArchiveFile.bytes('4.jpg', _cut(files['png']!, 0.5)));
    final file = File('${folder.path}/book')..writeAsBytesSync(ZipEncoder().encodeBytes(archive));
    final source = await openBookFolder(folder, file);
    expect(source.pages.map((page) => page.damage), [
      PageDamage.none,
      PageDamage.unreadable,
      PageDamage.incomplete,
      PageDamage.incomplete,
    ]);
    expect(source.pages[1].aspect, 1.5);
    final cut = source.pages[2] as FilePage;
    expect(cut.isStrip, isTrue);
    expect(cutStrip(cut.path).length, cut.tileCount);
    await source.dispose();
  });
}
