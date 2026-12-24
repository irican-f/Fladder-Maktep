import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/zip_index.dart';

import 'support/range_server.dart';

List<ZipEntry>? _index(Uint8List file) {
  final end = findZipEnd(file, file.length);
  return end == null ? null : readZipIndex(Uint8List.sublistView(file, end.offset, end.offset + end.length), end);
}

void main() {
  final pages = [for (var i = 1; i <= 12; i++) pageImage(i, bytes: 2000 + i * 100)];
  final comic = comicFile(pages);

  test('the same pages in the same order as when the whole file is read, and their exact bytes', () {
    for (final packed in [false, true]) {
      final archive = Archive()
        ..add(ArchiveFile.bytes('Tome é/10.jpg', pages[0]))
        ..add(ArchiveFile.bytes('__MACOSX/1.jpg', pages[1]))
        ..add(ArchiveFile.bytes('ComicInfo.xml', const [60]))
        ..add(ArchiveFile.directory('Tome é/'))
        ..add(ArchiveFile.bytes('../2.jpg', pages[2]))
        ..add(ArchiveFile.bytes('Tome é/9.jpg', pages[3]));
      if (!packed) {
        for (final file in archive.files) {
          file.compression = CompressionType.none;
        }
      }
      final file = ZipEncoder().encodeBytes(archive);
      final entries = _index(file)!;
      final whole = pageEntries(InputMemoryStream(file), BookContainer.zip);
      expect(entries.map((entry) => entry.name), whole.map((entry) => entry.name));
      for (final (rank, entry) in entries.indexed) {
        final sent = Uint8List.sublistView(file, entry.start, entry.end);
        final page = unpackPage(packedBytes(sent, entry)!, entry.method, maxPageBytes);
        expect(page, readEntry(whole[rank], UnpackBudget()));
      }
    }
  });

  test('the end of a file is enough, with a comment or without its size', () {
    final tail = Uint8List.sublistView(comic, comic.length - 1200);
    expect(findZipEnd(tail, comic.length), findZipEnd(comic, comic.length));
    // A browser can hide the size.
    expect(findZipEnd(tail, null)!.fileSize, comic.length);
    final commented = Uint8List.fromList([...comic, 1, 2, 3, 4])..setAll(comic.length - 2, [4, 0]);
    expect(findZipEnd(commented, commented.length)!.entries, 12);
  });

  test('anything unusual is left to the whole file', () {
    expect(findZipEnd(Uint8List(300), 300), isNull);
    expect(findZipEnd(Uint8List(4), 4), isNull);
    expect(findZipEnd(TarEncoder().encodeBytes(Archive()..add(ArchiveFile.bytes('1.jpg', pages[0]))), null), isNull);
    // Something before the zip, or a file that is still being copied.
    expect(findZipEnd(comic, comic.length + 10), isNull);
    // Zip64.
    final zip64 = Uint8List.fromList(comic)..setAll(comic.length - 6, uint32(0xFFFFFFFF));
    expect(findZipEnd(zip64, null), isNull);
    // Encrypted, another method, a link, another disk.
    for (final (at, bytes) in [
      (8, [1, 0]),
      (10, [9, 0]),
      (4, [20, 3, 20, 0]),
      (34, [1, 0]),
    ]) {
      final lying = lieInIndex(comic, 3, at, bytes);
      expect(_index(at == 4 ? lieInIndex(lying, 3, 38, uint32(0xA1FF0000)) : lying), isNull, reason: '$at');
    }
  });

  test('sizes and places that lie are refused', () {
    final size = pages[4].length;
    // Over the next entry, after the end, and a size that doesn't fit a stored file.
    expect(_index(lieInIndex(comic, 4, 20, [...uint32(size + 500), ...uint32(size + 500)])), isNull);
    expect(_index(lieInIndex(comic, 4, 42, uint32(comic.length - 20))), isNull);
    expect(_index(lieInIndex(comic, 4, 42, uint32(0xFFFFFFF0))), isNull);
    expect(_index(lieInIndex(comic, 4, 24, uint32(size - 1))), isNull);
    // Two entries at one place.
    final second = _index(comic)![1];
    expect(_index(lieInIndex(comic, 4, 42, uint32(second.start))), isNull);

    final packed = comicFile(pages, packed: true);
    expect(
      () => _index(lieInIndex(packed, 4, 24, uint32(maxPageBytes + 1))),
      throwsA(isA<BookOpenException>().having((e) => e.failure, 'failure', BookFailure.tooLarge)),
    );
    // A smaller size than the truth stops at the limit.
    final bomb = comicFile([Uint8List(300000)], packed: true);
    final entry = _index(bomb)!.single;
    final bytes = packedBytes(Uint8List.sublistView(bomb, entry.start, entry.end), entry)!;
    expect(() => unpackPage(bytes, entry.method, 200000), throwsA(isA<BookOpenException>()));
  });

  test('bytes of another entry are not a page', () {
    final entries = _index(comic)!;
    final other = Uint8List.sublistView(comic, entries[1].start, entries[1].end);
    expect(packedBytes(other, entries[1]), pages[1]);
    expect(packedBytes(other, entries[2]), isNull);
    expect(packedBytes(Uint8List(12), entries[1]), isNull);
    expect(packedBytes(Uint8List.sublistView(other, 0, other.length - 200), entries[1]), isNull);
  });

  test('no book in it', () {
    BookFailure? failure(Archive archive) {
      try {
        _index(ZipEncoder().encodeBytes(archive));
        return null;
      } on BookOpenException catch (e) {
        return e.failure;
      }
    }

    expect(failure(Archive()..add(ArchiveFile.bytes('a.txt', const [1]))), BookFailure.empty);
    expect(failure(Archive()..add(ArchiveFile.bytes('META-INF/container.xml', const [1]))), BookFailure.unsupported);
  });
}
