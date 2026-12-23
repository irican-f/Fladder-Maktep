import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';

extension BookLabels on BookModel {
  static final _marker = RegExp(
    r'(?:\s*-\s*|\s+)(?:T|Tome|Ch|Chap|Chapitre|Chapter)\.?\s*\d{1,4}(?:[.,]\d)?\s*$',
    caseSensitive: false,
  );

  /// "Tome 5", "Chapitre 46"; the item name without a marker.
  String unitTitle(AppLocalizations l10n) => switch (unit.kind) {
    BookUnitKind.tome => l10n.bookTome(unit.numberLabel),
    BookUnitKind.chapter => l10n.bookChapter(unit.numberLabel),
    BookUnitKind.unnumbered => name,
  };

  /// "Goze Hotaru · Tome 5"; the item name when the path is unknown or has no marker.
  String seriesUnitTitle(AppLocalizations l10n) {
    final path = this.path;
    if (path == null || unit.kind == BookUnitKind.unnumbered) {
      return name;
    }
    final fileName = path.substring(path.lastIndexOf(RegExp(r'[/\\]')) + 1);
    final series = fileName.substring(0, fileName.lastIndexOf('.')).replaceFirst(_marker, '').trim();
    return '$series · ${unitTitle(l10n)}';
  }

  /// "ch. 36 à 44"; null when the chapters of the tome are unknown.
  String? rangeLabel(AppLocalizations l10n) => switch (chapterRange) {
    null => null,
    final range when range.first == range.last => l10n.bookChapterSingle(range.first),
    final range => l10n.bookChapterRange(range.first, range.last),
  };

  /// "42 %" in an EPUB, "Page 12" elsewhere.
  String positionLabel(AppLocalizations l10n) =>
      format == BookFormat.epub ? l10n.bookPercent((epubFraction * 100).floor()) : l10n.page(currentPage);

  /// "Format CBR non pris en charge"; null when the app opens the file.
  String? unsupportedLabel(AppLocalizations l10n) => format == BookFormat.unsupported
      ? l10n.bookUnsupportedFormat(path!.substring(path!.lastIndexOf('.') + 1).toUpperCase())
      : null;
}
