import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' show UserItemDataDto;
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/util/books/book_downloads.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/free_space.dart';

BookModel book(String unit, {String? chapters, bool read = false, int position = 0, bool canDownload = true}) =>
    BookModel(
      name: unit,
      id: unit,
      path: '/data/books/One Piece/One Piece $unit.${unit == 'T99' ? 'cbr' : 'cbz'}',
      parentName: null,
      overview: OverviewModel(
        tags: [
          if (chapters != null)
            for (final range in chapters.split(',')) 'chapters:$range',
        ],
      ),
      parentId: null,
      playlistId: null,
      images: null,
      childCount: null,
      primaryRatio: null,
      userData: UserData(
        played: read,
        playbackPositionTicks: position * 10000,
        lastPlayed: read || position > 0 ? DateTime.utc(2026) : null,
      ),
      canDownload: canDownload,
      canDelete: false,
    );

void main() {
  List<String> next(List<BookModel> books, int count) =>
      chooseBooks(BookChoice.next, ReadingProgress(books), count: count).map((e) => e.id).toList();

  group('the N next', () {
    test('from the one in progress, or the first', () {
      expect(next([book('T01', read: true), book('T02', position: 5), book('T03'), book('T04')], 2), ['T02', 'T03']);
      expect(next([book('T01'), book('T02'), book('T03')], 2), ['T01', 'T02']);
      expect(next([book('T01', read: true), book('T02')], 5), ['T02']);
      expect(next([book('T01', read: true)], 3), isEmpty);
    });

    test('tomes with ranges, then the chapters after them', () {
      final books = [
        book('T01', chapters: '1-8', read: true),
        book('T02', chapters: '9-17'),
        book('Ch 0012'),
        book('Ch 0018'),
        book('Ch 0019'),
      ];
      expect(next(books, 3), ['T02', 'Ch 0018', 'Ch 0019']);
    });

    test('a hole in a tome', () {
      final books = [book('T05', chapters: '51-59,61-62', position: 3), book('Ch 0060'), book('Ch 0063')];
      expect(next(books, 3), ['T05', 'Ch 0060', 'Ch 0063']);
    });

    test('two editions that overlap: nothing twice', () {
      const ranges = ['144-156', '157-168', '169-179', '151-160', '161-170', '171-180', '181-190'];
      final books = [
        for (final (index, range) in ranges.indexed) book('T${index + 13}', chapters: range, read: index < 2),
      ];
      expect(next(books, 4), ['T15', 'T18', 'T19']);
    });
  });

  test('a tome goes with its repaired chapters, which do not count', () {
    final books = [
      book('T01', chapters: '0-0,4-11'),
      book('T02', chapters: '12-23'),
      book('T03', chapters: '26-35'),
      for (final number in [1, 2, 3, 24, 25]) book('Ch ${'$number'.padLeft(4, '0')}'),
    ];
    expect(next(books, 1), ['T01', 'Ch 0001', 'Ch 0002', 'Ch 0003']);
    expect(next(books, 3), ['T01', 'Ch 0001', 'Ch 0002', 'Ch 0003', 'T02', 'T03', 'Ch 0024', 'Ch 0025']);
    expect(chooseBooks(BookChoice.all, ReadingProgress(books)).length, 8);
  });

  test('unread and everything: no chapter a tome holds, nothing that can not be read', () {
    final progress = ReadingProgress([
      book('T01', chapters: '1-8', read: true),
      book('T02', chapters: '9-17'),
      book('Ch 0010'),
      book('Ch 0018'),
      book('T99'),
      book('T03', canDownload: false),
    ]);
    expect(chooseBooks(BookChoice.all, progress).map((e) => e.id), ['T01', 'T02', 'Ch 0018']);
    expect(chooseBooks(BookChoice.unread, progress).map((e) => e.id), ['T02', 'Ch 0018']);
  });

  test('two repaired chapters read: they are not among the unread, and the text says who comes along', () async {
    final progress = ReadingProgress([
      book('T01', chapters: '0-0,4-11', position: 44),
      book('T02', chapters: '12-23'),
      book('T03', chapters: '24-35'),
      book('Ch 0001', read: true),
      book('Ch 0002', read: true),
      book('Ch 0003'),
    ]);
    List<BookModel> of(BookChoice choice) => chooseBooks(choice, progress, count: 3);
    expect(of(BookChoice.unread).map((e) => e.id), ['T01', 'Ch 0003', 'T02', 'T03']);
    expect(of(BookChoice.all), hasLength(6));
    final l10n = await AppLocalizations.delegate.load(const Locale('fr'));
    expect(booksCountText(l10n, of(BookChoice.next), progress), '3 livres, avec 3 chapitres réparés');
    expect(booksCountText(l10n, of(BookChoice.unread), progress), '3 livres, avec 1 chapitre réparé');
    expect(booksCountText(l10n, [progress.repairedOf(progress.tomes.first).first], progress), '1 livre');
  });

  test('size and date from the answer to a one-byte request', () {
    RemoteFile? read(int status, Map<String, String> headers) =>
        remoteFileOf(status, headers, (date) => date.isEmpty ? null : HttpDate.parse(date));
    expect(read(206, {'content-range': 'bytes 0-0/93965', 'last-modified': 'Wed, 23 Dec 2026 18:08:40 GMT'}), (
      size: 93965,
      modified: DateTime.utc(2026, 12, 23, 18, 8, 40),
    ));
    expect(read(200, {'content-length': '12'})?.size, 12);
    expect(read(403, {'content-length': '12'}), isNull);
    expect(read(206, {'content-range': 'bytes 0-0/*'}), isNull);
  });

  test('a changed file: another size, or a later date', () {
    final downloaded = DateTime.utc(2026, 12, 10);
    bool changed(int size, DateTime? modified) =>
        isFileChanged(length: 100, downloaded: downloaded, remote: (size: size, modified: modified));
    expect(changed(100, DateTime.utc(2026, 12, 1)), isFalse);
    expect(changed(100, null), isFalse);
    expect(changed(101, null), isTrue);
    expect(changed(100, DateTime.utc(2026, 12, 11)), isTrue);
  });

  test('states', () {
    final folder = Directory.systemTemp.createTempSync('book_downloads_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final item = SyncedItem(id: '1', userId: 'me', path: folder.path, videoFileName: '1.cbz', syncing: true);
    DownloadStream stream(TaskStatus status) => DownloadStream(id: '1', status: status);
    expect(bookDownloadState(null, DownloadStream.empty()), BookDownloadState.none);
    expect(bookDownloadState(item, DownloadStream.empty()), BookDownloadState.waiting);
    expect(bookDownloadState(item, stream(TaskStatus.enqueued)), BookDownloadState.waiting);
    expect(bookDownloadState(item, stream(TaskStatus.running)), BookDownloadState.running);
    expect(bookDownloadState(item, stream(TaskStatus.failed)), BookDownloadState.failed);
    expect(bookDownloadState(item, stream(TaskStatus.notFound)), BookDownloadState.failed);
    item.videoFile.createSync();
    expect(bookDownloadState(item, stream(TaskStatus.running)), BookDownloadState.ready);
  });

  test('a mark made offline: whole when it is the latest, the favourite alone otherwise', () {
    final local = UserData(played: true, isFavourite: true, lastPlayed: DateTime.utc(2026, 12, 20));
    final newer = bookMarkToSend('1', local, UserItemDataDto(lastPlayedDate: DateTime.utc(2026, 12, 19)));
    expect((newer.played, newer.isFavorite), (true, true));
    for (final date in [20, 21]) {
      final older = bookMarkToSend('1', local, UserItemDataDto(lastPlayedDate: DateTime.utc(2026, 12, date)));
      expect((older.played, older.playbackPositionTicks, older.isFavorite), (null, null, true));
    }
    expect(bookMarkToSend('1', local, null).played, isTrue);
  });

  test('free space', () async {
    expect(await freeSpace(Directory.systemTemp.path), greaterThan(1 << 20));
    expect(await freeSpace('${Directory.systemTemp.path}/no/such/folder'), isNull);
  });
}
