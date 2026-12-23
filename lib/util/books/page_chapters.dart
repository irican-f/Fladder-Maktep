import 'package:collection/collection.dart';

/// "chap_4_p_14", "Ch000_001", "Chapitre 12", "Chap 179.5". The same reading as JellyBot's.
final _chapter = RegExp(
  r'(?:^|[^a-z])(?:chapitres?|chapters?|chap|ch)[\s._#-]*(\d{1,4})(?:[.,](\d))?(?!\d)',
  caseSensitive: false,
);

/// "Chap 0 à 200" is the name of a pack.
final _range = RegExp(r'\d\s*(?:à|a|-|to)\s*\d', caseSensitive: false);

/// "151", "179.5 Un petit spoiler".
final _numberedFolder = RegExp(r'^\s*(\d{1,4})([.,]\d)?(?:\s|$)');

/// A chapter that has a page or two among longer ones is a cover, or a left-over of the tome before.
const _strayPages = 2;
const _pagesOfARealChapter = 6;

/// The chapter each page belongs to, from the names in the archive; null for a page that doesn't say, for a half chapter
/// and for a stray page. Null altogether unless most pages say it: page numbers alone tell nothing.
/// [tome] is the number of the book when it is one.
List<int?>? chaptersOfPages(List<String> names, {int? tome}) {
  if (names.isEmpty) {
    return null;
  }
  final paths = [for (final name in names) name.split(RegExp(r'[/\\]'))];
  final numbered = _hasNumberedFolders(paths, tome);
  var inFolders = false;
  var said = 0;
  final chapters = <int?>[];
  for (final path in paths) {
    var match = _chapter.firstMatch(path.last);
    if (match == null) {
      match = numbered
          ? _numberedFolder.firstMatch(path[path.length - 2])
          : path.reversed
                .skip(1)
                .where((folder) => !_range.hasMatch(folder))
                .map(_chapter.firstMatch)
                .nonNulls
                .firstOrNull;
      inFolders = inFolders || match != null;
    }
    if (match != null) {
      said++;
    }
    chapters.add(match == null || match.group(2) != null ? null : int.parse(match.group(1)!));
  }
  final counts = chapters.nonNulls.groupFoldBy<int, int>((chapter) => chapter, (count, _) => (count ?? 0) + 1);
  // One folder around everything can be the name of the pack.
  if (said * 2 <= names.length || counts.isEmpty || inFolders && counts.length == 1) {
    return null;
  }
  final usual = (counts.values.toList()..sort())[counts.length ~/ 2];
  return [
    for (final chapter in chapters)
      chapter != null && usual >= _pagesOfARealChapter && counts[chapter]! <= _strayPages ? null : chapter,
  ];
}

/// Every page in a folder that starts with a number, and the numbers follow each other. They could also count from 1 in
/// each tome: a chapter never has a smaller number than its tome.
bool _hasNumberedFolders(List<List<String>> paths, int? tome) {
  final numbers = <int>{};
  for (final path in paths) {
    final match = path.length < 2 ? null : _numberedFolder.firstMatch(path[path.length - 2]);
    if (match == null) {
      return false;
    }
    if (match.group(2) == null) {
      numbers.add(int.parse(match.group(1)!));
    }
  }
  return numbers.length > 1 &&
      numbers.max - numbers.min + 1 <= numbers.length + 1 &&
      (tome == null || numbers.min >= tome);
}

/// Where to open a tome: [page], from 1, or further when that page belongs to one of [read], the chapters already read in
/// their repaired version.
int pageAfterChapters(int page, List<int?>? chapters, Set<int> read) {
  if (chapters == null || page < 1 || page > chapters.length || !read.contains(chapters[page - 1])) {
    return page;
  }
  final next = chapters.indexWhere((chapter) => chapter != null && !read.contains(chapter), page);
  return next == -1 ? page : next + 1;
}
