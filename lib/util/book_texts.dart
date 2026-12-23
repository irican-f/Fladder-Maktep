import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/util/books/book_labels.dart';

/// "12 tomes et 3 chapitres"; null when there is nothing to count: a book without a number is not "0 tome".
String? bookCountsText(AppLocalizations l10n, {int? tomes, int? chapters}) {
  final parts = [
    if ((tomes ?? 0) > 0) l10n.bookTomeCount(tomes!),
    if ((chapters ?? 0) > 0) l10n.bookChapterCount(chapters!),
  ];
  return parts.isEmpty ? null : _joinAnd(parts, l10n);
}

/// What the sites list: "12 tomes et 3 chapitres", "au moins 12 tomes". Null when a pack doesn't say what it holds: the
/// count leaves it out, so it would be wrong.
String? bookListedText(AppLocalizations l10n, AddBookDto book) {
  if (book.unknownContent == true) {
    return null;
  }
  final counts = bookCountsText(l10n, tomes: book.tomes, chapters: book.chapters);
  return counts != null && book.atLeast == true ? l10n.bookAtLeast(counts) : counts;
}

/// "3 tomes sur le serveur", null when none is.
String? bookOnServerText(AppLocalizations l10n, AddBookDto book) =>
    switch (bookCountsText(l10n, tomes: book.tomesOnServer, chapters: book.chaptersOnServer)) {
      final counts? => l10n.bookOnServer(counts),
      null => null,
    };

/// How many units a notification names; it gives counts beyond.
const _namedUnits = 3;

/// The second line of a `NewBooks` notification, from JellyBot's labels (`T04`, `Ch 1096`, empty = no number):
/// "Tome 4 disponible", "Chapitres 1096 et 1097 disponibles", "5 tomes et 2 chapitres disponibles". [count] is how
/// many arrived when the labels may not cover them all (JellyMaktep).
String bookUnitsLine(Iterable<String> labels, AppLocalizations l10n, {int? count}) {
  final units =
      labels
          .toSet()
          // The label is the end of the file name JellyBot writes: one parser for both.
          .map((label) => BookUnit.fromPath('_ $label.cbz'))
          .where((unit) => unit.kind != BookUnitKind.unnumbered)
          .toList()
        ..sort();
  final total = count ?? labels.length;
  if (units.isEmpty || units.length < total) {
    return total > 1 ? l10n.bookNewCount(total) : l10n.bookStatusReady;
  }
  final tomes = units.where((unit) => unit.kind == BookUnitKind.tome).map((unit) => unit.numberText(l10n)).toList();
  final chapters = units
      .where((unit) => unit.kind == BookUnitKind.chapter)
      .map((unit) => unit.numberText(l10n))
      .toList();
  final what = units.length > _namedUnits
      ? bookCountsText(l10n, tomes: tomes.length, chapters: chapters.length)!
      : _joinAnd([
          if (tomes.isNotEmpty) l10n.bookTomeNumbers(tomes.length, _joinAnd(tomes, l10n)),
          if (chapters.isNotEmpty) l10n.bookChapterNumbers(chapters.length, _joinAnd(chapters, l10n)),
        ], l10n);
  return upperFirst(l10n.bookUnitsAvailable(units.length, what));
}

/// "a", "a et b", "a, b et c".
String _joinAnd(List<String> parts, AppLocalizations l10n) =>
    parts.length < 2 ? parts.join() : l10n.bookListAnd(parts.take(parts.length - 1).join(', '), parts.last);

String upperFirst(String text) => text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
