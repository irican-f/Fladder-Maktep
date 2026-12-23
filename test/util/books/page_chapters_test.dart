import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/books/page_chapters.dart';

List<String> pages(String Function(int chapter, int page) name, int from, int to, int count) => [
  for (var chapter = from; chapter <= to; chapter++)
    for (var page = 1; page <= count; page++) name(chapter, page),
];

String solo(int chapter, int page) => 'chap_${chapter}_p_$page.jpg';
String ragnarok(int chapter, int page) => 'Ch${'$chapter'.padLeft(3, '0')}_${'$page'.padLeft(3, '0')}.jpg';

/// T01 of Solo Leveling Ragnarok, as it is.
final realTome = [
  for (final (chapter, count) in [5, 18, 16, 15, 12, 12, 12, 12, 12, 12, 12, 12].indexed)
    ...pages(ragnarok, chapter, chapter, count),
];

void main() {
  Set<int> held(List<String> names, {int? tome}) => {...?chaptersOfPages(names, tome: tome)?.nonNulls};

  test('names of real tomes', () {
    expect(held([...pages(solo, 1, 11, 17), 'chap_1.jpg']), {for (var i = 1; i <= 11; i++) i});
    expect(held(['chap_60_p_24.jpg', ...pages(solo, 61, 75, 24)]).contains(60), isFalse, reason: 'a stray page');
    expect(chaptersOfPages(['bonus-2.jpg', ...pages(solo, 111, 122, 19)])!.first, isNull);
    expect(held(pages(solo, 0, 0, 8)), {0});
    expect(held(realTome), {for (var i = 0; i <= 11; i++) i});
    expect(chaptersOfPages(realTome)!.indexOf(1), 5);
  });

  test('folders name chapters; numbers alone say nothing', () {
    expect(held(pages((c, p) => 'Tome 1/Chapitre $c/$p.jpg', 1, 8, 20)).length, 8);
    expect(chaptersOfPages(pages((_, p) => 'Y. Watase - Arata vol.1/$p.jpeg', 1, 1, 212)), isNull);
    expect(chaptersOfPages(pages((_, p) => '$p.jpg', 1, 1, 164)), isNull);
    expect(chaptersOfPages(pages((_, p) => 'Un autre monde T1 $p.jpg', 1, 1, 59)), isNull);
    expect(chaptersOfPages(pages((_, p) => 'Solo Leveling Chap 0 à 200/$p.jpg', 1, 1, 150)), isNull);
    expect(chaptersOfPages(pages((_, p) => 'Chapitre 5/$p.jpg', 1, 1, 150)), isNull);
    expect(chaptersOfPages([...pages(solo, 1, 2, 10), ...pages((_, p) => '$p.jpg', 1, 1, 30)]), isNull);
    expect(chaptersOfPages(const []), isNull);
  });

  test('folders that are only numbers', () {
    List<String> numbered(int from, int to) => pages((c, p) => '$c/$p.jpg', from, to, 12);
    expect(held(numbered(151, 160), tome: 16).length, 10);
    final spoiler = [...numbered(171, 180), for (var p = 1; p <= 4; p++) '179.5 Un Petit Spoiler/$p.jpg'];
    expect(held(spoiler, tome: 18).length, 10);
    expect(chaptersOfPages(numbered(1, 9), tome: 5), isNull, reason: 'counted from 1 in each tome');
    expect(chaptersOfPages(numbered(7, 7), tome: 1), isNull);
    expect(chaptersOfPages([...numbered(151, 152), ...numbered(190, 191)], tome: 16), isNull);
  });

  test('back into the tome, past the chapters read on their own', () {
    final chapters = chaptersOfPages(realTome);
    // Left on the first page of chapter 1; 1 to 3 were read: chapter 4 starts on page 55.
    expect(pageAfterChapters(6, chapters, {1, 2, 3}), 55);
    expect(pageAfterChapters(6, chapters, {1}), 24);
    expect(pageAfterChapters(6, chapters, {2, 3}), 6);
    expect(pageAfterChapters(6, chapters, {}), 6);
    expect(pageAfterChapters(6, null, {1}), 6);
    expect(pageAfterChapters(140, chapters, {11}), 140, reason: 'nothing after it');
  });
}
