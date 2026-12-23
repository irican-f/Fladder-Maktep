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
    final range = ChapterRanges(const [ChapterRange(36, 44)]);
    expect(ChapterRanges.fromTags(['Seinen', 'chapters:36-44']), range);
    expect(ChapterRanges.fromTags(['Chapters:7-7']).toString(), '7-7');
    expect(ChapterRanges.fromTags(['chapters:44-36', 'chapters:abc', 'Seinen']), isNull);
    expect(ChapterRanges.fromTags(['chapters:0-6'])!.contains(const BookUnit.chapter(0)), isTrue);
    expect(range.contains(const BookUnit.chapter(44, 5)), isTrue);
    expect(range.contains(const BookUnit.chapter(45)), isFalse);
    expect(range.contains(const BookUnit.tome(40)), isFalse);
  });

  test('several chapter range tags', () {
    final ranges = ChapterRanges.fromTags(['chapters:61-62', 'BD', 'chapters:51-59', 'chapters:x'])!;
    expect(ranges.toString(), '51-59,61-62');
    expect([ranges.first, ranges.last], [51, 62]);
    expect(ranges.missing, [60]);
    expect(ranges.contains(const BookUnit.chapter(60)), isFalse);
    expect(ranges.contains(const BookUnit.chapter(60, 5)), isFalse);
    expect(ranges.contains(const BookUnit.chapter(61)), isTrue);
    expect(ranges.lacks(const BookUnit.chapter(60)), isTrue);
    expect(ranges.lacks(const BookUnit.chapter(63)), isFalse);
    expect([ranges.firstFrom(1), ranges.firstFrom(60), ranges.firstFrom(62), ranges.firstFrom(63)], [51, 61, 62, null]);
    expect([ranges.lastUpTo(50), ranges.lastUpTo(60), ranges.lastUpTo(61), ranges.lastUpTo(99)], [null, 59, 61, 62]);
    // Tags that touch or overlap make one range.
    expect(ChapterRanges.fromTags(['chapters:5-9', 'chapters:1-4', 'chapters:8-12']).toString(), '1-12');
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
