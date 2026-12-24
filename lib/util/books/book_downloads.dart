import 'package:background_downloader/background_downloader.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/util/books/reading_progress.dart';

/// What to download of a series.
enum BookChoice { next, unread, all }

/// The books of [choice], in reading order. The chapters a tome holds are left out, as in the list of the series.
/// [count] is for [BookChoice.next]: the books "Reprendre" then "Suivant" would open, one after the other.
List<BookModel> chooseBooks(BookChoice choice, ReadingProgress progress, {int count = 0}) {
  final chosen = switch (choice) {
    BookChoice.all => [...progress.unnumbered, ...progress.tomes, ...progress.chapters],
    BookChoice.unread => [
      ...progress.unnumbered,
      ...progress.tomes,
      ...progress.chapters,
    ].where((book) => !progress.isRead(book)).toList(),
    BookChoice.next => _next(progress, count),
  };
  final books = withRepaired(chosen, progress);
  // A tome started brings its repaired chapters, not those read already.
  return choice == BookChoice.unread ? books.where((book) => !progress.isRead(book)).toList() : books;
}

/// "3 livres", or "3 livres, avec 2 chapitres réparés": those come with their tome, and were not chosen.
String booksCountText(AppLocalizations l10n, List<BookModel> books, ReadingProgress progress) {
  final repaired = books.where((book) => progress.tomeOf(book) != null).length;
  final chosen = books.length - repaired;
  return repaired == 0 || chosen == 0
      ? l10n.bookCount(books.length)
      : l10n.bookCountRepaired(l10n.bookCount(chosen), repaired);
}

/// A tome goes with its repaired chapters.
List<BookModel> withRepaired(List<BookModel> books, ReadingProgress progress) => {
  for (final book in books) ...[book, ...progress.repairedOf(book)],
}.where((book) => book.playAble && book.format != BookFormat.unsupported).toList();

List<BookModel> _next(ReadingProgress progress, int count) {
  final chosen = <BookModel>[];
  final leftAside = {...progress.leftAside};
  var current = progress;
  while (chosen.length < count) {
    final resume = current.resume;
    final resumed = resume.kind == ResumeKind.upToDate
        ? null
        : resume.book ?? [...current.tomes, ...current.chapters].where((book) => !current.isRead(book)).firstOrNull;
    if (resumed == null) {
      break;
    }
    // A repaired chapter comes with its tome, and doesn't count.
    final tome = current.tomeOf(resumed);
    final next = tome == null || current.isRead(tome) ? resumed : tome;
    if (chosen.any((book) => book.id == next.id)) {
      break;
    }
    chosen.add(next);
    leftAside.addAll(current.repairedOf(next).map((chapter) => chapter.id));
    // As if it had just been read: a tome of another edition holding the same chapters is then not chosen too.
    final readAt = DateTime.now().toUtc().add(Duration(seconds: chosen.length));
    current = ReadingProgress(
      [
        for (final book in current.books)
          book.id == next.id
              ? book.copyWith(
                  userData: book.userData.copyWith(
                    played: true,
                    playbackPositionTicks: 0,
                    progress: 0,
                    lastPlayed: readAt,
                  ),
                )
              : book,
      ],
      leftAside: {...leftAside},
    );
  }
  return chosen;
}

/// Where the file of a book is, on this device.
enum BookDownloadState { none, waiting, running, failed, ready }

BookDownloadState bookDownloadState(SyncedItem? item, DownloadStream download) {
  if (item == null) {
    return BookDownloadState.none;
  }
  // A file being replaced can still be read.
  if (item.videoFile.existsSync()) {
    return BookDownloadState.ready;
  }
  return switch (download.status) {
    TaskStatus.running => BookDownloadState.running,
    TaskStatus.failed => BookDownloadState.failed,
    // The state of a book without any download, too: only that one has no id.
    TaskStatus.notFound when download.id.isNotEmpty => BookDownloadState.failed,
    _ => BookDownloadState.waiting,
  };
}

/// What the server says of a file, without sending it.
typedef RemoteFile = ({int size, DateTime? modified});

/// Reads the headers of a one-byte answer: `Content-Range: bytes 0-0/93965`.
RemoteFile? remoteFileOf(int statusCode, Map<String, String> headers, DateTime? Function(String) parseDate) {
  final size = switch (statusCode) {
    206 => int.tryParse(headers['content-range']?.split('/').last ?? ''),
    200 => int.tryParse(headers['content-length'] ?? ''),
    _ => null,
  };
  return size == null ? null : (size: size, modified: parseDate(headers['last-modified'] ?? ''));
}

/// The server replaced the file since it was downloaded: JellyBot repairs pages in place, under the same id.
bool isFileChanged({required int length, required DateTime downloaded, required RemoteFile remote}) =>
    length != remote.size || (remote.modified?.isAfter(downloaded) ?? false);

/// What the server doesn't know yet of a mark made offline: all of it, or only the favourite when the book was read
/// later elsewhere.
UpdateUserItemDataDto bookMarkToSend(String bookId, UserData local, UserItemDataDto? server) {
  final localDate = local.lastPlayed;
  final serverDate = server?.lastPlayedDate;
  final isNewer = localDate != null && (serverDate == null || localDate.isAfter(serverDate));
  return isNewer
      ? UpdateUserItemDataDto(
          itemId: bookId,
          isFavorite: local.isFavourite,
          played: local.played,
          playbackPositionTicks: local.playbackPositionTicks,
          lastPlayedDate: localDate,
        )
      : UpdateUserItemDataDto(itemId: bookId, isFavorite: local.isFavourite);
}
