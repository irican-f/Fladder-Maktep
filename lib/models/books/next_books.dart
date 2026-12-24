import 'package:collection/collection.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/books/series_folder.dart';

/// "À lire ensuite": the next unread book of each series the user has finished a book of, the last read series first.
/// The rule is that of the series page, on the same files.
///
/// [files] are all those of the library, without a limit. A book whose parent is [rootId], the library's own folder, is
/// no part of a series. [leftAside] are the repaired chapters not to offer again, [except] the books shown elsewhere.
List<BookModel> nextBooks(
  List<BookModel> files, {
  String? rootId,
  Set<String> leftAside = const {},
  Set<String> except = const {},
  int limit = 16,
}) {
  final byFolder = <String, List<BookModel>>{};
  for (final file in files) {
    if (file.path case final path?) {
      byFolder.putIfAbsent(folderOfPath(path), () => []).add(file);
    }
  }
  bool isRead(BookModel book) => book.userData.played;
  // A folder before its sub-folders, whose books are then part of its series.
  final started = [
    for (final MapEntry(key: folder, value: books) in byFolder.entries)
      if (books.any((e) => isRead(e) && (rootId == null || e.parentId != rootId))) folder,
  ].sortedBy<num>((folder) => folder.length);

  final seen = <String>{};
  final found = <({BookModel book, DateTime readAt})>[];
  for (final folder in started) {
    final all = [
      for (final MapEntry(:key, :value) in byFolder.entries)
        if (key.startsWith(folder)) ...value,
    ];
    final whole = seriesOfFolder(folder, all);
    for (final opened in byFolder[folder]!.where(isRead)) {
      if (seen.contains(opened.id)) {
        continue;
      }
      final series = whole ?? seriesOnShelf(opened, all);
      seen.addAll(series.map((e) => e.id));
      final target = ReadingProgress(series, leftAside: leftAside).resume;
      if (target.book case final book? when target.kind == ResumeKind.next && !except.contains(book.id)) {
        final readAt = series.where(isRead).map((e) => e.userData.lastPlayed ?? DateTime(0)).max;
        found.add((book: book, readAt: readAt));
      }
    }
  }
  mergeSort(found, compare: (a, b) => b.readAt.compareTo(a.readAt));
  return found.take(limit).map((e) => e.book).toList();
}
