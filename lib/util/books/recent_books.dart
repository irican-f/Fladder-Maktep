import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';

/// What arrived lately in a series and was not read yet.
class NewBooks {
  final int tomes;
  final int chapters;
  final int others;

  /// The series itself just arrived: every tome of it is new, which is no news about each.
  final bool wholeSeries;
  const NewBooks({this.tomes = 0, this.chapters = 0, this.others = 0, this.wholeSeries = false});

  factory NewBooks.of(Iterable<BookModel> books, {bool wholeSeries = false}) {
    int count(BookUnitKind kind) => books.where((e) => e.unit.kind == kind).length;
    return NewBooks(
      tomes: count(BookUnitKind.tome),
      chapters: count(BookUnitKind.chapter),
      others: count(BookUnitKind.unnumbered),
      wholeSeries: wholeSeries,
    );
  }

  int get total => tomes + chapters + others;

  /// "Nouvelle série · 72 tomes", "2 nouveaux tomes", "1 nouveau chapitre", "5 nouveautés" for a mix; null when nothing is
  /// new.
  String? text(AppLocalizations l10n) => switch (total) {
    0 => null,
    _ when wholeSeries => [
      l10n.bookNewSeries,
      if (tomes > 0) l10n.bookTomeCount(tomes) else if (chapters > 0) l10n.bookChapterCount(chapters),
    ].join(' · '),
    final total when total == tomes => l10n.bookNewTomes(tomes),
    final total when total == chapters => l10n.bookNewChapters(chapters),
    final total => l10n.bookNewItems(total),
  };

  @override
  bool operator ==(Object other) =>
      other is NewBooks &&
      other.tomes == tomes &&
      other.chapters == chapters &&
      other.others == others &&
      other.wholeSeries == wholeSeries;

  @override
  int get hashCode => Object.hash(tomes, chapters, others, wholeSeries);

  @override
  String toString() => 'NewBooks($tomes, $chapters, $others${wholeSeries ? ', whole series' : ''})';
}

/// One tile of "Ajoutés récemment": a series, or a lone book when [folderId] is null.
/// [files] are those of the series among the files given.
typedef RecentSeries = ({String? folderId, BookModel newest, List<BookModel> files, NewBooks news});

/// How long a file counts as new.
const _newFor = Duration(days: 14);

/// The files of a books library, newest first, as one entry per series in the order of their newest file. A book whose
/// parent is [rootId], the library's own folder, stands alone.
List<RecentSeries> groupRecentBooks(Iterable<BookModel> newestFirst, {required String? rootId, required DateTime now}) {
  final groups = <String, List<BookModel>>{};
  for (final book in newestFirst) {
    final folder = book.parentId;
    groups.putIfAbsent(folder == null || folder == rootId ? book.id : folder, () => []).add(book);
  }
  return [
    for (final MapEntry(:key, value: books) in groups.entries)
      (
        folderId: key == books.first.id ? null : key,
        newest: books.first,
        files: books,
        news: NewBooks.of(books.where((e) => !e.userData.played && _isNew(e, now))),
      ),
  ];
}

bool _isNew(BookModel book, DateTime now) => book.overview.dateAdded?.isAfter(now.subtract(_newFor)) ?? false;

/// What is new in a series whose folder holds [childCount] items: the whole series when all of them are new. The files
/// at hand can leave out older ones, hence the count.
NewBooks newsOf(RecentSeries series, {required int? childCount, required DateTime now}) {
  final whole = series.files.length == childCount && series.files.every((e) => _isNew(e, now));
  return whole && series.news.total > 0 ? NewBooks.of(series.files, wholeSeries: true) : series.news;
}
