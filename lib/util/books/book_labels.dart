import 'package:intl/intl.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/screens/book_viewer/book_viewer_texts.dart';

extension BookUnitNumber on BookUnit {
  /// "5", "43,5" in French; empty without a number.
  String numberText(AppLocalizations l10n) {
    if (kind == BookUnitKind.unnumbered) {
      return '';
    }
    final locale = Intl.verifiedLocale(l10n.localeName, NumberFormat.localeExists, onFailure: (_) => 'en');
    return NumberFormat('0.#', locale).format(tenths / 10);
  }
}

extension BookLabels on BookModel {
  static final _marker = RegExp(
    r'(?:\s*-\s*|\s+)(?:T|Tome|Ch|Chap|Chapitre|Chapter)\.?\s*\d{1,4}(?:[.,]\d)?\s*$',
    caseSensitive: false,
  );

  /// "Tome 5", "Chapitre 46"; the item name without a marker.
  String unitTitle(AppLocalizations l10n) => switch (unit.kind) {
    BookUnitKind.tome => l10n.bookTome(unit.numberText(l10n)),
    BookUnitKind.chapter => l10n.bookChapter(unit.numberText(l10n)),
    BookUnitKind.unnumbered => name,
  };

  /// "Goze Hotaru" for `Goze Hotaru T05.cbz`: the file name without its extension and marker. Null without a path.
  String? get seriesName {
    final path = this.path;
    if (path == null) {
      return null;
    }
    final fileName = path.substring(path.lastIndexOf(RegExp(r'[/\\]')) + 1);
    final dot = fileName.lastIndexOf('.');
    final name = dot > 0 ? fileName.substring(0, dot) : fileName;
    return (unit.kind == BookUnitKind.unnumbered ? name : name.replaceFirst(_marker, '')).trim();
  }

  /// "Goze Hotaru · Tome 5"; the item name when the path is unknown or has no marker.
  String seriesUnitTitle(AppLocalizations l10n) {
    final series = seriesName;
    return series == null || unit.kind == BookUnitKind.unnumbered ? name : '$series · ${unitTitle(l10n)}';
  }

  /// "ch. 36 à 44", "ch. 51 à 59, 61 et 62"; null when the chapters of the tome are unknown. [short] is for narrow rows:
  /// "ch. 51 à 62 sauf 60".
  String? rangeLabel(AppLocalizations l10n, {bool short = false}) {
    final ranges = chapterRanges;
    if (ranges == null) {
      return null;
    }
    if (ranges.parts.length > 1) {
      if (short) {
        final missing = ranges.missing;
        return missing.length == 1
            ? l10n.bookChapterRangeExcept(ranges.first, ranges.last, missing.single)
            : l10n.bookChapterRangeIncomplete(ranges.first, ranges.last);
      }
      final items = [
        for (final part in ranges.parts)
          if (part.last - part.first > 1)
            l10n.bookChapterSpan(part.first, part.last)
          else
            for (var number = part.first; number <= part.last; number++) '$number',
      ];
      return l10n.bookChapterList(items.take(items.length - 1).join(', '), items.last);
    }
    return ranges.first == ranges.last
        ? l10n.bookChapterSingle(ranges.first)
        : l10n.bookChapterRange(ranges.first, ranges.last);
  }

  /// "42 %" in an EPUB, "Page 12" elsewhere.
  String positionLabel(AppLocalizations l10n) =>
      format == BookFormat.epub ? l10n.bookPercent((epubFraction * 100).floor()) : l10n.page(currentPage);

  /// "Format CBR non pris en charge"; null when the app opens the file.
  String? unsupportedLabel(AppLocalizations l10n) =>
      format == BookFormat.unsupported ? l10n.bookUnsupportedFormat(bookFormatLabel(this)) : null;
}
