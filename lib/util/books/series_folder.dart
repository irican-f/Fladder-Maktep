import 'package:collection/collection.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/util/books/book_labels.dart';

/// "/data/books/One Piece/" for a file in it, with its last separator.
String folderOfPath(String path) => path.substring(0, path.lastIndexOf(RegExp(r'[/\\]')) + 1);

String _key(String name) => name.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

bool _numbered(BookModel book) => book.unit.kind != BookUnitKind.unnumbered;

bool _inFolder(BookModel book, String folder) => book.path != null && folderOfPath(book.path!) == folder;

/// The series of [folder], from the names of the files lying directly in it; null when they are not one series: a shelf
/// with loose books of several ones, or only sub-folders. [books] are all those below the folder, at any depth; those
/// of another series in a sub-folder are left out.
List<BookModel>? seriesOfFolder(String folder, List<BookModel> books) {
  final direct = books.where((e) => _inFolder(e, folder)).toList();
  final folderName = _key(folder.split(RegExp(r'[/\\]')).lastWhere((e) => e.isNotEmpty, orElse: () => ''));
  // "Solo Leveling (EN)" may hold files named without the mark.
  final bareName = BookLanguage.withoutMark(folderName);
  final names = {for (final book in direct.where(_numbered)) _key(book.seriesName!)};
  if (direct.isEmpty || names.length > 1) {
    return null;
  }
  final series = names.firstOrNull;
  // A book without a number (a guide, a novel) belongs to a folder that is clearly one series. Beside sub-folders, or
  // beside tomes the folder is not named after, it is a loose book, unless its name says otherwise.
  final oneSeries = series == null ? direct.length == books.length : BookLanguage.withoutMark(series) == bareName;
  final loose = direct.whereNot(_numbered);
  if (!oneSeries && !loose.every((e) => _key(e.seriesName!).startsWith(series ?? bareName))) {
    return null;
  }
  names.add(folderName);
  return books.where((e) => _inFolder(e, folder) || !_numbered(e) || names.contains(_key(e.seriesName!))).toList();
}

/// Without the files whose series is in [items] too: a search finds "One Piece" and every tome of it. A file stays when
/// the words match it alone, as "one piece t05" does.
List<ItemBaseModel> seriesRatherThanFiles(List<ItemBaseModel> items) {
  final folders = items.whereType<FolderModel>().map((e) => e.id).toSet();
  return items.where((e) => e is! BookModel || !folders.contains(e.parentId)).toList();
}

/// The tomes and chapters of the same series lying beside [book], on a shelf that is not one series.
List<BookModel> seriesOnShelf(BookModel book, List<BookModel> books) {
  final path = book.path;
  if (path == null || !_numbered(book)) {
    return [book];
  }
  final folder = folderOfPath(path);
  final name = _key(book.seriesName!);
  return books.where((e) => _inFolder(e, folder) && _numbered(e) && _key(e.seriesName!) == name).toList();
}
