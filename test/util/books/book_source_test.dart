import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_file_io.dart';
import 'package:fladder/util/books/book_source.dart';

Matcher _fails(BookFailure failure, [String? format]) => throwsA(
  isA<BookOpenException>().having((e) => e.failure, 'failure', failure).having((e) => e.format, 'format', format),
);

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('book_source_test'));
  tearDown(() => folder.deleteSync(recursive: true));

  Future<BookSource> open(List<int> bytes) =>
      openBookFolder(folder, File('${folder.path}/book')..writeAsBytesSync(bytes));

  final small = img.encodePng(img.Image(width: 40, height: 60));
  final wide = img.encodeJpg(img.Image(width: 90, height: 30));

  Archive comic() => Archive()
    ..add(ArchiveFile.bytes('10.png', small))
    ..add(ArchiveFile.bytes('__MACOSX/1.png', small))
    ..add(ArchiveFile.bytes('ComicInfo.xml', const [60]))
    ..add(ArchiveFile.bytes('../2.jpg', wide))
    ..add(ArchiveFile.bytes('11.jpg', const [1, 2, 3]));

  for (final (name, encode) in [
    ('zip', (Archive a) => ZipEncoder().encodeBytes(a)),
    ('tar', (Archive a) => TarEncoder().encodeBytes(a)),
  ]) {
    test('$name: ordered pages with their size, written inside the folder', () async {
      final source = await open(encode(comic()));
      final sizes = source.pages.map((page) => (page.width, page.height)).toList();
      final unknown = (unknownPageSize.width.toDouble(), unknownPageSize.height.toDouble());
      expect(sizes, unorderedEquals([(90.0, 30.0), (40.0, 60.0), unknown]));
      expect(sizes.indexOf((40.0, 60.0)), lessThan(sizes.indexOf(unknown)));
      for (final page in source.pages.cast<FilePage>()) {
        expect(File(page.path).existsSync(), isTrue);
        expect(page.path, startsWith(folder.path));
        expect(page.path, isNot(contains('..')));
      }
      folder.createSync();
    });
  }

  test('says why a file is not opened', () async {
    await expectLater(open(ascii('Rar!\x1a\x07')), _fails(BookFailure.unsupported, 'RAR'));
    await expectLater(open([0x37, 0x7a, 0xbc, 0xaf, 0x27]), _fails(BookFailure.unsupported, '7Z'));
    await expectLater(open(ascii('<html>')), _fails(BookFailure.unreadable));
    await expectLater(open(const []), _fails(BookFailure.unreadable));
    await expectLater(open(ZipEncoder().encodeBytes(Archive())), _fails(BookFailure.empty));
    final noImage = Archive()..add(ArchiveFile.bytes('ComicInfo.xml', const [60]));
    await expectLater(open(ZipEncoder().encodeBytes(noImage)), _fails(BookFailure.empty));
    final epub = Archive()..add(ArchiveFile.bytes('META-INF/container.xml', const [60]));
    await expectLater(open(ZipEncoder().encodeBytes(epub)), _fails(BookFailure.unsupported, 'EPUB'));
    final whole = ZipEncoder().encodeBytes(comic());
    await expectLater(open(whole.sublist(0, whole.length ~/ 2)), _fails(BookFailure.unreadable));
  });

  test('unpacking stops at the limits, whatever the archive says', () async {
    ArchiveFile zipped(int size) => ZipDecoder()
        .decodeBytes(ZipEncoder().encodeBytes(Archive()..add(ArchiveFile.bytes('1.jpg', Uint8List(size)))))
        .files
        .single;
    expect(readEntry(zipped(1000), UnpackBudget(page: 1000)).length, 1000);
    expect(() => readEntry(zipped(200001), UnpackBudget(page: 200000)), _fails(BookFailure.tooLarge));

    final budget = UnpackBudget(book: 1500);
    readEntry(zipped(1000), budget);
    expect(budget.book, 500);
    expect(() => readEntry(zipped(1000), budget), _fails(BookFailure.tooLarge));

    final many = Archive();
    for (var i = 0; i <= maxBookEntries; i++) {
      many.add(ArchiveFile.bytes('$i.txt', const [1]));
    }
    await expectLater(open(ZipEncoder().encodeBytes(many)), _fails(BookFailure.tooLarge));
  });

  test('a bomb is refused without being written', () async {
    final bomb = Archive()..add(ArchiveFile.bytes('1.jpg', Uint8List(maxPageBytes + 1)));
    await expectLater(open(ZipEncoder().encodeBytes(bomb)), _fails(BookFailure.tooLarge));
    expect(folder.listSync().map((e) => e.uri.pathSegments.last), ['book']);
  });

  test('a folder in use is deleted a little later', () async {
    final source = await open(ZipEncoder().encodeBytes(comic()));
    final busy = File((source.pages.first as FilePage).path).openSync();
    final disposing = source.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    busy.closeSync();
    await disposing;
    expect(folder.existsSync(), isFalse);
    folder.createSync();
  });

  test('a webtoon strip is cut into pieces the GPU can hold', () async {
    final strip = img.Image(width: 800, height: 15000);
    img.fillRect(strip, x1: 0, y1: 14500, x2: 799, y2: 14999, color: img.ColorRgb8(255, 0, 0));
    final path = '${folder.path}/strip';
    File(path).writeAsBytesSync(img.encodeJpg(strip));

    final page = FilePage(path, (width: 800, height: 15000));
    expect(page.isStrip, isTrue);

    final watch = Stopwatch()..start();
    final tiles = cutStrip(path);
    // ignore: avoid_print
    print('cut in ${watch.elapsedMilliseconds} ms');
    expect(tiles.length, page.tileCount);
    final sizes = [for (final tile in tiles) readImageSize(File(tile).readAsBytesSync())!];
    expect(sizes.every((size) => size.width == 800 && size.height <= ArchivePage.stripRows), isTrue);
    expect(sizes.fold(0, (sum, size) => sum + size.height), 15000);
    final last = img.decodeJpg(File(tiles.last).readAsBytesSync())!;
    expect(last.getPixel(400, last.height - 10).r, greaterThan(200));
    expect(BookPage.maxSide, greaterThanOrEqualTo(ArchivePage.stripRows));
  });
}

Uint8List ascii(String text) => Uint8List.fromList(text.codeUnits);
