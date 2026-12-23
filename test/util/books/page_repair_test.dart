import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/book_file_io.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/loaded_image.dart';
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

  test('the pieces of a strip come one after the other, and a page that can not be cut says so', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final folder = Directory.systemTemp.createTempSync('strip_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = '${folder.path}/0';
    File(path).writeAsBytesSync(img.encodeJpg(_picture(400, 9000)));
    final page = FilePage(path, (width: 400, height: 9000))..prepare();
    expect(page.preview, isNotNull);
    Future<int> rowsOf(FilePage page, int tile) async => (await (page.strip(tile) as LoadedImage).load()).height;
    expect([for (var i = 0; i < page.tileCount; i++) await rowsOf(page, i)], [2048, 2048, 2048, 2048, 808]);

    File('${folder.path}/1').writeAsStringSync('not an image');
    final broken = FilePage('${folder.path}/1', (width: 400, height: 9000));
    await expectLater((broken.strip(0) as LoadedImage).load(), throwsFormatException);
    // The next one still works.
    File('${folder.path}/2').writeAsBytesSync(img.encodeJpg(_picture(400, 5000)));
    final next = FilePage('${folder.path}/2', (width: 400, height: 5000));
    // All of it: the folder can't be deleted while a strip is still being cut.
    expect([for (var i = 0; i < next.tileCount; i++) await rowsOf(next, i)], [2048, 2048, 904]);
  });

  group('progressive: each pass covers the whole picture', () {
    final whole = base64Decode(_progressive);
    img.Image decoded(Uint8List bytes) => img.decodeImage(bytes)!;
    double difference(img.Image a, img.Image b) {
      var sum = 0.0;
      for (final pixel in a) {
        sum += (pixel.luminance - b.getPixel(pixel.x, pixel.y).luminance).abs();
      }
      return sum / (a.width * a.height);
    }

    // Where the passes start: colours, shapes, two of colour details, fine details, then precision.
    final passes = [
      for (var i = 0; i + 1 < whole.length; i++)
        if (whole[i] == 0xFF && whole[i + 1] == 0xDA) i,
    ];
    CheckedPage cutAt(int position) => checkPage(Uint8List.sublistView(whole, 0, position));

    test('cut late: whole, without a word', () {
      for (final cut in [passes[4] + 30, (passes[4] + passes[5]) ~/ 2, passes[7] + 12, passes.last + 20]) {
        final page = cutAt(cut);
        expect(page.damage, PageDamage.none, reason: '$cut');
        expect(page.size, (width: 48, height: 64));
        expect(difference(decoded(page.bytes), decoded(whole)), lessThan(30), reason: '$cut');
      }
    });

    test('the pass that is cut is kept as far as it goes', () {
      double off(double share) =>
          difference(decoded(cutAt((passes[4] + (passes[5] - passes[4]) * share).round()).bytes), decoded(whole));
      expect(off(0.6), lessThan(off(0.1)));
      expect(off(0.95), lessThan(off(0.6)));
    });

    test('cut early: shown whole but blurred, and said', () {
      final page = cutAt(passes[1] + 20);
      expect(page.damage, PageDamage.incomplete);
      expect(page.size, (width: 48, height: 64));
      expect(decoded(page.bytes).height, 64);
      expect(cutAt(passes[0] + 20).damage, PageDamage.unreadable);
    });

    test('left as it is when nothing is missing', () {
      expect(identical(checkPage(whole).bytes, whole), isTrue);
    });
  });
}

/// 48x64, saved by Pillow.
const _progressive =
    '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDABIMDRANCxIQDhAUExIVGywdGxgYGzYnKSAsQDlEQz85Pj1HUGZXR0thTT0+WXlaYWltcnNyRVV9hn'
    'xvhWZwcm7/2wBDARMUFBsXGzQdHTRuST5Jbm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm5ubm7/wgARCABA'
    'ADADASIAAhEBAxEB/8QAGAABAQEBAQAAAAAAAAAAAAAAAgMBBAX/xAAYAQADAQEAAAAAAAAAAAAAAAABAwQCBf/aAAwDAQACEAMQAAAB8tJpwW'
    'mKSmxRyPaDkmmvT8ae6ON89FczocKNfdxTaPJptEx5TaUPwtT0/wD/xAAaEAEBAQEBAQEAAAAAAAAAAAAAAREDEBMx/9oACAEBAAEFAokSJEiT'
    'zGMYzzGMYxEiRIkSeYxjGJ01Omp01Omp019fMYzz9RIkSKkf/8QAFhEBAQEAAAAAAAAAAAAAAAAAAgAB/9oACAEDAQE/ATsdio7FRVhUcUSo7F'
    'Q2/8QAGhEAAgMBAQAAAAAAAAAAAAAAAAECERIQA//aAAgBAgEBPwG+UXyhRYoMzStkWRPaenlH/8QAIRAAAgIBBQADAQAAAAAAAAAAACEBgfAS'
    'MVGCwhFSYaL/2gAIAQEABj8CVCoVCoVCoxGIxGIxGIdjsdjsdjsVCoVCoVCoxGIxGIxGIhbkLchbkLchbkLcnV2J1didXYnV2J1didXb8OfRz6'
    'OfRz6Pt8f0c+j/xAAhEAABBAIBBQEAAAAAAAAAAAAAARExQYHxUSFhcZHw0f/aAAgBAQABPyFEbCDYQbCDYQbCDYImAmATAJgEwCYBp2FthbYW'
    '2FthbYIjYQbCDYQbCDYQbBEwEwCYBMAmATAc971ljmvessc171ljmvessc171lhHW16ywz0PSuDqoelcHVQ9K4Oqh6VwKnSF6VwKjoXp6CG8fn'
    'oY8fnoY8fnoY8fnok3w/Bjx+ej/9oADAMBAAIAAwAAABBOBDq8R1tTH5z/xAAdEQEAAgEFAQAAAAAAAAAAAADwAAFRESExkaFB/9oACAEDAQE/'
    'ECeQnkB5CdQHUB1KnwpvKXwpvMApvCcYuA4xc0q1OPMXP//EAB8RAAMAAQQDAQAAAAAAAAAAAAAB8FEhMUGREaGx8f/aAAgBAgEBPxBh6jCldC'
    'q9CldGLVuYtW55u0Eq/Sq2wy1xhjeMX2tGf//EAB8QAAEDBQEBAQAAAAAAAAAAABEAIZEBQXGB8DGxYf/aAAgBAQABPxANwF0igXAXSKBcBdIo'
    'FwF0igXAXSKBcBdIo+fJRs+SjZ8lGz5KNnyUTPkqg3AGQCoFwBkAqBcAZAKgXAGQCoFwBkAqBcAZAINwF0igXAXSKBcBdIoFwF0igXAXSKBcBd'
    'Io+fJRs+SjZ8lGz5KNnyUbPkrwfSGMjNoleL6QxkZtErxfSGMjNoleL6QxkZtErxfSGMjNolUqK7kKhmZh+ErU+LbnelofFtzvS0Pi253paHxb'
    'c70qBWQxbc70qlbZ4lud6XPq/wCy0uHV/wBlpcer/stLh1f9lpUADNnyZaXHq/7LS//Z';
