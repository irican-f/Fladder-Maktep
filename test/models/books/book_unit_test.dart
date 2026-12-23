import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/books/epub_position.dart';

void main() {
  // Same names as JellyBot's BookUnitTests: both sides must read them the same way.
  const names = {
    'Goze Hotaru T05.cbz': BookUnit.tome(5),
    'Tower Dungeon - Tome 04.cbz': BookUnit.tome(4),
    'One Piece T108.cbz': BookUnit.tome(108),
    'À tes côtés.epub': BookUnit.unnumbered,
    'Baki Part 2.cbz': BookUnit.unnumbered,
    'T01.cbz': BookUnit.unnumbered,
    'Goze Hotaru Ch 0043.cbz': BookUnit.chapter(43),
    'Goze Hotaru Ch 0043.5.cbz': BookUnit.chapter(43, 5),
    'Solo Leveling - Chapitre 43,5.cbz': BookUnit.chapter(43, 5),
    'One Piece Chap. 1096.cbz': BookUnit.chapter(1096),
    '/data/books/Goze Hotaru/Goze Hotaru T01.cbz': BookUnit.tome(1),
    r'D:\Books\Goze Hotaru\Goze Hotaru T01.cbz': BookUnit.tome(1),
    'Last quarter T01 à T03.cbz': BookUnit.unnumbered,
    'Solo Leveling Chapitre 1 à 10.cbz': BookUnit.unnumbered,
    'Doppelgänger INTEGRALE.cbz': BookUnit.unnumbered,
  };

  names.forEach((path, unit) {
    test('unit of $path', () => expect(BookUnit.fromPath(path), unit));
  });

  test('tomes sort before chapters, each by number', () {
    final units = [
      const BookUnit.chapter(43, 5),
      const BookUnit.chapter(43),
      const BookUnit.tome(10),
      const BookUnit.tome(2),
    ]..sort();
    expect(units.map((e) => e.toString()), ['tome 2', 'tome 10', 'chapter 43', 'chapter 43.5']);
  });

  test('chapter range tag', () {
    const range = ChapterRange(36, 44);
    expect(ChapterRange.fromTags(['Seinen', 'chapters:36-44']), range);
    expect(ChapterRange.fromTags(['Chapters:7-7']), const ChapterRange(7, 7));
    expect(ChapterRange.fromTags(['chapters:44-36', 'chapters:abc', 'Seinen']), isNull);
    expect(range.contains(const BookUnit.chapter(44, 5)), isTrue);
    expect(range.contains(const BookUnit.chapter(45)), isFalse);
    expect(range.contains(const BookUnit.tome(40)), isFalse);
  });

  test('format from the path', () {
    expect(BookFormat.fromPath('/b/A T01.CBZ'), BookFormat.cbz);
    expect(BookFormat.fromPath('/b/A.epub'), BookFormat.epub);
    expect(BookFormat.fromPath('/b/A.cbr'), BookFormat.unsupported);
    expect(BookFormat.fromPath(null), isNull);
  });

  test('epub position round trip', () {
    for (final fraction in [0.0, 0.12345, 0.5, 1.0]) {
      expect(EpubPosition.fromTicks(EpubPosition.toTicks(fraction)), closeTo(fraction, 0.00001));
    }
    expect(EpubPosition.fromTicks(EpubPosition.toTicks(1.7)), 1.0);
  });
}
