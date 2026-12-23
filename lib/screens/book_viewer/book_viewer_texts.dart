import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/util/books/book_source.dart';

/// "CBZ", from the file name; empty when the path is unknown.
String bookFormatLabel(BookModel? book) {
  final path = book?.path ?? '';
  final dot = path.lastIndexOf('.');
  return dot > path.lastIndexOf(RegExp(r'[/\\]')) ? path.substring(dot + 1).toUpperCase() : '';
}

String bookErrorText(AppLocalizations l10n, BookOpenException error, BookModel? book) {
  final format = error.format ?? bookFormatLabel(book);
  final text = switch (error.failure) {
    BookFailure.download => l10n.bookReaderDownloadFailed(format),
    BookFailure.forbidden => l10n.bookEpubForbidden,
    BookFailure.unsupported => l10n.bookUnsupportedFormat(format),
    BookFailure.unreadable => l10n.bookReaderUnreadable(format),
    BookFailure.empty => l10n.bookReaderEmpty(format),
    BookFailure.tooLarge => l10n.bookReaderTooLarge(format),
    BookFailure.offline => l10n.bookOfflineNotOnDevice,
    BookFailure.noSpace => l10n.bookReaderNoSpace,
  };
  // Without a known format the sentence still reads well.
  return text.replaceAll('  ', ' ').trim();
}

/// Null: the page shapes decide.
String bookModeLabel(AppLocalizations l10n, BookReadingMode? mode) => switch (mode) {
  null => l10n.bookReaderModeByPages,
  BookReadingMode.leftToRight => l10n.bookReaderModeLeftToRight,
  BookReadingMode.rightToLeft => l10n.bookReaderModeRightToLeft,
  BookReadingMode.vertical => l10n.bookReaderModeVertical,
};
