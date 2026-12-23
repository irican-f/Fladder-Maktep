/// What one book file holds, read from its file name with the same rules as JellyBot (`BookUnit.cs`): a tome, a chapter
/// (43 or 43.5) or an unnumbered book.
enum BookUnitKind { unnumbered, tome, chapter }

class BookUnit implements Comparable<BookUnit> {
  final BookUnitKind kind;

  /// In tenths, so that chapter 43.5 stays exact.
  final int tenths;

  const BookUnit._(this.kind, this.tenths);

  static const unnumbered = BookUnit._(BookUnitKind.unnumbered, 0);
  const BookUnit.tome(int number) : this._(BookUnitKind.tome, number * 10);
  const BookUnit.chapter(int number, [int tenth = 0]) : this._(BookUnitKind.chapter, number * 10 + tenth);

  /// Integer part: chapter 43.5 belongs to the tome holding 43.
  int get number => tenths ~/ 10;

  /// "4", "43.5"; empty when unnumbered.
  String get numberLabel => switch (kind) {
    BookUnitKind.unnumbered => '',
    _ => tenths % 10 == 0 ? '$number' : '$number.${tenths % 10}',
  };

  static final _pack = RegExp(
    r'(?<=\s|^)(?:T\d{1,4}\s*(?:à|a|-)\s*T?\d{1,4}|INT[ÉE]GRALES?|'
    r'(?:Ch|Chap|Chapitres?|Chapters?)\.?\s*\d{1,4}\s*(?:à|a|-)\s*\d{1,4})\s*$',
    caseSensitive: false,
  );
  static final _tome = RegExp(r'\S(?:\s*-\s*|\s+)(?:T|Tome)\s*(\d{1,4})\s*$', caseSensitive: false);
  static final _chapter = RegExp(
    r'\S(?:\s*-\s*|\s+)(?:Ch|Chap|Chapitre|Chapter)\.?\s*(\d{1,4})(?:[.,](\d))?\s*$',
    caseSensitive: false,
  );

  /// The unit of a library file, from its server path or its name.
  factory BookUnit.fromPath(String path) {
    final fileName = path.substring(path.lastIndexOf(RegExp(r'[/\\]')) + 1);
    final dot = fileName.lastIndexOf('.');
    final name = (dot > 0 ? fileName.substring(0, dot) : fileName).trim();
    if (_pack.hasMatch(name)) {
      return unnumbered;
    }
    final tome = _tome.firstMatch(name);
    if (tome != null) {
      return BookUnit.tome(int.parse(tome[1]!));
    }
    final chapter = _chapter.firstMatch(name);
    if (chapter != null) {
      return BookUnit.chapter(int.parse(chapter[1]!), int.parse(chapter[2] ?? '0'));
    }
    return unnumbered;
  }

  /// Unnumbered, then tomes, then chapters, each by number.
  @override
  int compareTo(BookUnit other) =>
      kind == other.kind ? tenths.compareTo(other.tenths) : kind.index.compareTo(other.kind.index);

  @override
  bool operator ==(Object other) => other is BookUnit && other.kind == kind && other.tenths == tenths;

  @override
  int get hashCode => Object.hash(kind, tenths);

  @override
  String toString() => '${kind.name} $numberLabel';
}

/// Chapters held by a tome. JellyBot writes it on the Jellyfin item as the tag `chapters:36-44`.
class ChapterRange {
  static const tagPrefix = 'chapters:';

  final int first;
  final int last;

  const ChapterRange(this.first, this.last);

  bool contains(BookUnit chapter) =>
      chapter.kind == BookUnitKind.chapter && chapter.number >= first && chapter.number <= last;

  /// Technical tag: never shown as a tag.
  static bool isRangeTag(String tag) => tag.toLowerCase().startsWith(tagPrefix);

  static ChapterRange? fromTags(Iterable<String> tags) {
    for (final tag in tags.where(isRangeTag)) {
      final bounds = tag.substring(tagPrefix.length).split('-').map(int.tryParse).toList();
      if (bounds case [final int first, final int last] when first >= 0 && first <= last) {
        return ChapterRange(first, last);
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) => other is ChapterRange && other.first == first && other.last == last;

  @override
  int get hashCode => Object.hash(first, last);

  @override
  String toString() => '$first-$last';
}

/// How a book file is opened, from its extension.
enum BookFormat {
  /// Page reader: zip or tar of images.
  cbz,
  cbt,

  /// Page reader: rendered pages.
  pdf,
  epub,

  /// Known to Jellyfin, not readable here (CBR, CB7, MOBI, AZW…).
  unsupported;

  /// Null when the path is unknown: the item was loaded without it.
  static BookFormat? fromPath(String? path) {
    if (path == null || path.isEmpty) {
      return null;
    }
    return switch (path.substring(path.lastIndexOf('.') + 1).toLowerCase()) {
      'cbz' => cbz,
      'cbt' => cbt,
      'pdf' => pdf,
      'epub' => epub,
      _ => unsupported,
    };
  }
}
