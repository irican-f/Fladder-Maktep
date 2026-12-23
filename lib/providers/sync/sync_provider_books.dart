import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:background_downloader/background_downloader.dart';
import 'package:collection/collection.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/sync/background_download_provider.dart';
import 'package:fladder/providers/sync/sync_provider_media.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/books/book_downloads.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/string_extensions.dart';

part 'sync_provider_books.g.dart';

/// The file of a book on this device, or null.
@Riverpod(keepAlive: true)
Future<File?> Function(String bookId) localBook(Ref ref) =>
    (bookId) async => kIsWeb ? null : await ref.read(syncProvider.notifier).bookFile(bookId);

/// The books of a series that are on this device or on their way, by id. [bookIds], separated by commas, is for books
/// without a folder of their own.
@riverpod
Stream<Map<String, SyncedItem>> downloadedBooks(Ref ref, {String? folderId, String bookIds = ''}) => kIsWeb
    ? Stream.value(const {})
    : ref
          .watch(syncProvider.notifier)
          .watchItems(parentId: folderId, ids: bookIds.split(','))
          .map((items) => {for (final item in items) item.id: item});

const _bookFields = [
  ItemFields.path,
  ItemFields.parentid,
  ItemFields.tags,
  ItemFields.genres,
  ItemFields.overview,
  ItemFields.sortname,
  ItemFields.datecreated,
  ItemFields.primaryimageaspectratio,
  ItemFields.candownload,
  ItemFields.etag,
];

/// What a file name can't hold on one of the systems the app runs on.
final _forbiddenInNames = RegExp(r'[<>:"/\\|?*\x00-\x1F]');

/// What is under way for the downloaded books, so that nothing is done twice.
class BookWork {
  Future<void>? check;
  Future<void>? marks;

  /// Asked for while others were being sent.
  Set<String> nextMarks = {};
  final comparisons = <String, Future<void>>{};
  Future<void> files = Future.value();

  /// Changes of rows that wait to be saved together.
  final edits = <String, SyncedItem Function(SyncedItem row)>{};
  Future<void>? saving;
}

/// Books are stored as photo albums are: the folder of the series, its books below, one file each. A row whose file is
/// wanted but not there yet, or about to be replaced, has [SyncedItem.syncing] set: that is what a killed app finds at
/// its next start.
extension BookSync on SyncNotifier {
  Future<File?> bookFile(String bookId) async {
    final item = await getSyncedItem(bookId);
    return item != null && item.itemModel is BookModel && item.videoFile.existsSync() ? item.videoFile : null;
  }

  /// Size and date of a file on the server. Jellyfin doesn't say them on the item and refuses a HEAD request.
  Future<RemoteFile?> remoteFile(String bookId) async {
    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(buildServerUrl(ref, pathSegments: ['Items', bookId, 'Download'])))
        ..headers.addAll({...?ref.read(userProvider)?.credentials.header(ref), 'range': 'bytes=0-0'});
      final response = await client.send(request).timeout(const Duration(seconds: 15));
      return remoteFileOf(response.statusCode, response.headers, (date) {
        try {
          return HttpDate.parse(date);
        } catch (_) {
          return null;
        }
      });
    } catch (e) {
      log('Unable to ask the size of a book: $e');
      return null;
    } finally {
      // The body is not read: a server that ignores the range would send the whole file.
      client.close();
    }
  }

  /// Downloads [books], and only them. [folder] is the series, null for books without one.
  Future<void> downloadBooks(List<BookModel> books, {ItemBaseModel? folder, Map<String, int> sizes = const {}}) async {
    if (books.isEmpty) {
      return;
    }
    final listing = await _listBooks(folder?.id, books.map((book) => book.id).toList());
    SyncedItem? parent;
    if (folder != null) {
      parent = await createSyncItem((await api.usersUserIdItemsItemIdGetBaseItem(itemId: folder.id)).bodyOrThrow);
      await _writeListing(parent, listing);
      await saveItems([parent]);
    }
    final onServer = {for (final dto in listing) dto.id: dto};
    final known = {for (final row in await itemsOf(books.map((book) => book.id))) row.id: row};
    final wanted = <SyncedItem>[];
    for (final book in books) {
      final dto = onServer[book.id];
      if (dto == null) {
        continue;
      }
      final row = known[book.id] ?? await _newBook(dto, parent);
      if (row.videoFileName?.isNotEmpty == true && row.videoFile.existsSync()) {
        continue;
      }
      final name = row.videoFileName?.isNotEmpty == true ? row.videoFileName! : dto.path?.universalBasename ?? '';
      wanted.add(
        row.copyWith(
          videoFileName: (name.isEmpty ? '${book.id}.book' : name).replaceAll(_forbiddenInNames, '_'),
          fileSize: sizes[book.id] ?? row.fileSize,
          syncing: true,
        ),
      );
    }
    // Before anything slow: from here on, a killed app goes on with all of them at its next start.
    await saveItems(wanted);
    for (final item in wanted) {
      await syncPhotoFile(item);
    }
    unawaited(_saveCovers(wanted));
  }

  /// A row as [createSyncItem] makes them, without its cover, which takes a request.
  Future<SyncedItem> _newBook(BaseItemDto dto, SyncedItem? parent) async {
    final directory = Directory(path.join((parent?.directory ?? saveDirectory)?.path ?? '', dto.id!));
    await directory.create(recursive: true);
    final item = SyncedItem(
      id: dto.id!,
      parentId: parent?.id,
      sortName: dto.sortName,
      userId: ref.read(userProvider)?.id ?? '',
      path: directory.path,
      userData: UserData.fromDto(dto.userData),
    );
    await _writeData(item, dto);
    return item;
  }

  Future<void> _saveCovers(List<SyncedItem> books) async {
    // Shown as they come, without a write for each.
    for (final some in books.where((book) => book.fImages == null).slices(40)) {
      final covers = <String, ImagesData>{};
      for (final few in some.slices(4)) {
        await Future.wait(
          few.map((book) async {
            try {
              final dto = book.data;
              final cover = dto == null ? null : BookModel.fromBaseDto(dto, ref).images;
              if (cover?.primary != null) {
                covers[book.id] = (await saveImageData(cover, book.directory))!;
              }
            } catch (e) {
              log('Unable to save the cover of a book: $e');
            }
          }),
        );
      }
      if (!mounted) {
        return;
      }
      if (covers.isNotEmpty) {
        await editItems(covers.keys, (row) => row.copyWith(fImages: covers[row.id]));
      }
    }
  }

  /// The whole series in one request; books without a folder by their ids.
  Future<List<BaseItemDto>> _listBooks(String? folderId, List<String> bookIds) async {
    Future<List<BaseItemDto>> ask({List<String>? ids}) async =>
        (await api.api.itemsGet(
          userId: ref.read(userProvider)?.id,
          parentId: folderId,
          ids: ids,
          recursive: true,
          includeItemTypes: [BaseItemKind.book],
          fields: _bookFields,
        )).bodyOrThrow.items ??
        const [];
    // The ids go in the address, whose length is limited.
    return folderId != null ? ask() : [for (final some in bookIds.slices(50)) ...await ask(ids: some)];
  }

  /// Every book of the series, those left on the server too: without them, what was read and what comes next would be
  /// wrong offline.
  Future<void> _writeListing(SyncedItem folder, List<BaseItemDto> books) =>
      _writeWhole(folder.overlayFile, {'books': books.map((book) => book.toJson()).toList()});

  Future<void> _writeData(SyncedItem row, BaseItemDto dto) async {
    await _writeWhole(row.dataFile, dto.toJson());
    // Kept in memory once read.
    SyncedItem.invalidateItemModelCache(row.id);
  }

  /// In one go: the database reads these files whenever a row changes, and the app can be killed at any time.
  Future<void> _writeWhole(File file, Map<String, dynamic> content) =>
      books.files = books.files.catchError((_) {}).then((_) async {
        final text = jsonEncode(content);
        if (file.existsSync() && await file.readAsString() == text) {
          return;
        }
        final draft = File('${file.path}.new');
        await draft.writeAsString(text);
        await draft.rename(file.path);
      });

  /// The books of a series as last seen online, the downloaded ones with their state on this device.
  Future<({List<BookModel> books, Set<String> onDevice})> offlineSeries(String folderId) async {
    await saveBookEdits();
    final folder = await getSyncedItem(folderId);
    final local = {
      for (final item in await getChildren(folderId))
        if (item.itemModel case final BookModel book) book.id: (book: book, isThere: item.videoFile.existsSync()),
    };
    var listed = <BookModel>[];
    try {
      if (folder != null && folder.overlayFile.existsSync()) {
        final overlay = jsonDecode(await folder.overlayFile.readAsString()) as Map<String, dynamic>;
        listed = [
          for (final dto in overlay['books'] as List? ?? const [])
            BookModel.fromBaseDto(BaseItemDto.fromJson(dto as Map<String, dynamic>), ref),
        ];
      }
    } catch (e) {
      log('Unable to read the list of a series: $e');
    }
    return (
      books: [
        for (final book in listed) local[book.id]?.book ?? book,
        for (final MapEntry(:key, :value) in local.entries)
          if (!listed.any((book) => book.id == key)) value.book,
      ],
      onDevice: {
        for (final MapEntry(:key, :value) in local.entries)
          if (value.isThere) key,
      },
    );
  }

  /// Removes books from this device; their series too when nothing of it is left. False when a file couldn't be deleted.
  Future<bool> removeBooks(List<SyncedItem> books) async {
    var done = true;
    for (final book in books) {
      try {
        if (openLocalBooks.contains(book.videoFile.path)) {
          throw FileSystemException('Being read', book.videoFile.path);
        }
        await ref.read(backgroundDownloaderProvider)?.cancelTaskWithId(book.id);
        ref.read(downloadTasksProvider(book.id).notifier).state = DownloadStream.empty();
        if (await book.directory.exists()) {
          await book.directory.delete(recursive: true);
        }
        await deleteItems([book]);
      } catch (e) {
        log('Unable to delete a book: $e');
        done = false;
      }
    }
    for (final folderId in books.map((book) => book.parentId).nonNulls.toSet()) {
      final folder = await getSyncedItem(folderId);
      if (folder != null && (await getChildren(folderId)).isEmpty) {
        if (await folder.directory.exists()) {
          await folder.directory.delete(recursive: true);
        }
        await deleteItems([folder]);
      }
    }
    return done;
  }

  /// Tries again after a failure, or replaces a damaged file.
  Future<void> downloadBookAgain(String bookId) async {
    final item = await getSyncedItem(bookId);
    if (item != null && item.itemModel is BookModel) {
      await saveItems([item.copyWith(syncing: true)]);
      await syncPhotoFile(item, force: true);
    }
  }

  /// Several files can end in a row: noted together.
  Future<void> bookDownloaded(String bookId) async {
    if ((await getSyncedItem(bookId))?.itemModel is BookModel) {
      await _editBook(bookId, _asDownloaded);
    }
  }

  SyncedItem _asDownloaded(SyncedItem row) =>
      row.videoFile.existsSync() ? row.copyWith(syncing: false, fileSize: row.videoFile.lengthSync()) : row;

  /// Saved a little later, with the changes that come until then: see [editItems].
  Future<void> _editBook(String bookId, SyncedItem Function(SyncedItem row) change) {
    final before = books.edits[bookId];
    books.edits[bookId] = before == null ? change : (row) => change(before(row));
    return books.saving ??= Future.delayed(const Duration(seconds: 1), saveBookEdits);
  }

  Future<void> saveBookEdits() async {
    books.saving = null;
    final edits = {...books.edits};
    books.edits.clear();
    if (edits.isEmpty || !mounted) {
      return;
    }
    try {
      await editItems(edits.keys, (row) => edits[row.id]!(row));
    } catch (e) {
      log('Unable to save the state of the books: $e');
    }
  }

  /// Books of this app are being downloaded. Android goes on without the app: a new start doesn't know them yet.
  Future<bool> isDownloadingBooks() async {
    try {
      final tasks = await ref.read(backgroundDownloaderProvider)?.allTasks() ?? const [];
      return tasks.isNotEmpty && (await itemsOf(tasks.map((task) => task.taskId))).any((e) => e.itemModel is BookModel);
    } catch (e) {
      log('Unable to list the downloads: $e');
      return false;
    }
  }

  /// After a start or a cut: what was interrupted goes on, what ended meanwhile is noted.
  Future<void> _resumeBooks(List<SyncedItem> all) async {
    unawaited(_saveCovers(all));
    final downloader = ref.read(backgroundDownloaderProvider);
    final wanted = all.where((item) => item.syncing).toList();
    if (downloader == null || wanted.isEmpty) {
      return;
    }
    final ended = <String>[];
    final started = {for (final task in await downloader.allTasks()) task.taskId: task};
    for (final item in wanted) {
      final known = ref.read(downloadTasksProvider(item.id));
      if (known.isEnqueuedOrDownloading || known.status == TaskStatus.paused) {
        continue;
      }
      final task = started[item.id];
      // The paused ones are among them, and nothing else would wake them.
      final isPaused = task != null && (await downloader.database.recordForId(item.id))?.status == TaskStatus.paused;
      if (task is DownloadTask && (!isPaused || await downloader.resume(task))) {
        ref.read(activeDownloadTasksProvider.notifier).update((state) => [...state, task]);
        ref.read(downloadTasksProvider(item.id).notifier).state = DownloadStream(
          id: item.id,
          task: task,
          status: TaskStatus.enqueued,
        );
      } else if (item.videoFile.existsSync() &&
          ((item.fileSize ?? 0) == 0 || item.videoFile.lengthSync() == item.fileSize)) {
        ended.add(item.id);
      } else {
        await syncPhotoFile(item, force: true);
      }
    }
    await editItems(ended, _asDownloaded);
  }

  /// Compares the downloaded books of a series, or a lone one, with the server: reading state, tags, and the file
  /// itself. A file that changed is downloaded again; the old one stays until then.
  Future<void> refreshBooks(SyncedItem root) async =>
      root.itemModel is BookModel ? _compareOnce(null, [root]) : _compareOnce(root, await getChildren(root.id));

  Future<void> _compareOnce(SyncedItem? folder, List<SyncedItem> rows) {
    final key = folder?.id ?? rows.map((row) => row.id).join(',');
    return books.comparisons[key] ??= _compare(folder, rows).whenComplete(() {
      books.comparisons.remove(key);
    });
  }

  Future<void> _compare(SyncedItem? folder, List<SyncedItem> rows) async {
    final askedAt = DateTime.now().toUtc();
    final listing = await _listBooks(folder?.id, [for (final row in rows) row.id]);
    if (folder != null && listing.isNotEmpty) {
      await _writeListing(folder, listing);
    }
    final onServer = {for (final dto in listing) dto.id: dto};
    final changed = <SyncedItem, BaseItemDto>{};
    final replaced = <String, RemoteFile>{};
    // Those no longer on the server stay on the device.
    for (final row in rows.where((row) => row.itemModel is BookModel && onServer.containsKey(row.id))) {
      final dto = onServer[row.id]!;
      if (dto.etag == row.data?.etag || row.syncing || openLocalBooks.contains(row.videoFile.path)) {
        // Being downloaded or read: the old mark is kept, so it is compared next time.
        continue;
      }
      if (row.videoFile.existsSync()) {
        final remote = await remoteFile(row.id);
        if (remote == null) {
          continue;
        }
        final file = row.videoFile.statSync();
        if (isFileChanged(length: file.size, downloaded: file.modified, remote: remote)) {
          replaced[row.id] = remote;
        }
      }
      changed[row] = dto;
    }
    if (replaced.isNotEmpty) {
      // Before the new mark is written: a killed app must still know it has to download them.
      await editItems(replaced.keys, (row) => row.copyWith(syncing: true, fileSize: replaced[row.id]!.size));
    }
    for (final MapEntry(key: row, value: dto) in changed.entries) {
      await _writeData(row, dto);
    }

    final newData = {for (final row in changed.keys) row.id};
    SyncedItem follow(SyncedItem row) {
      final userData = _latest(row, UserData.fromDto(onServer[row.id]!.userData), askedAt);
      return _isSame(userData, row.userData) && !newData.contains(row.id) ? row : row.copyWith(userData: userData);
    }

    final toSave = [
      for (final row in rows)
        if (onServer.containsKey(row.id) && !identical(follow(row), row)) row.id,
    ];
    if (toSave.isNotEmpty) {
      await saveBookEdits();
      await editItems(toSave, follow);
    }
    for (final row in await itemsOf(replaced.keys)) {
      await syncPhotoFile(row, force: true);
    }
  }

  /// [UserData] has no comparison of its own.
  bool _isSame(UserData? a, UserData? b) => a?.toJson() == b?.toJson();

  /// What was not sent yet, or sent after the server was asked: the latest wins. Otherwise the server says, a book
  /// marked unread elsewhere included, which has no date.
  UserData? _latest(SyncedItem row, UserData server, DateTime askedAt) {
    final here = row.userData;
    final isPending =
        row.unSyncedData ||
        ref.read(bookPositionsProvider).kept(row.id) != null ||
        (here?.lastPlayed?.isAfter(askedAt) ?? false);
    if (!isPending || here == null) {
      return server;
    }
    final latest = UserData.determineLastUserData([server, here]);
    // A favourite has no date: the one that waits to be sent stays.
    return row.unSyncedData ? latest?.copyWith(isFavourite: here.isFavourite) : latest;
  }

  /// At the start and after a cut. A call made meanwhile joins the one that runs, so that nothing starts twice.
  Future<void> lookAfterBooks() => books.check ??= _lookAfterBooks().whenComplete(() => books.check = null);

  Future<void> _lookAfterBooks() async {
    if (kIsWeb || ref.read(offlineStateProvider)) {
      return;
    }
    try {
      await saveBookEdits();
      final all = await allItems();
      final downloaded = all.where((item) => item.itemModel is BookModel).toList();
      if (downloaded.isEmpty) {
        return;
      }
      await _resumeBooks(downloaded);
      for (final MapEntry(key: folderId, value: rows) in groupBy(downloaded, (row) => row.parentId).entries) {
        final folder = all.firstWhereOrNull((item) => item.id == folderId);
        if (folder != null || folderId == null) {
          await _compareOnce(folder, rows);
        }
      }
    } catch (e) {
      log('Unable to compare the downloaded books: $e');
    }
  }

  /// The books of a series marked read or unread in one go. Not [sent], each one is sent on its own later: Jellyfin
  /// would not date them.
  List<SyncedItem> markedBooks(List<SyncedItem> rows, UserData? mark, {required bool sent}) => [
    for (final row in rows)
      row.copyWith(
        userData: row.userData?.copyWith(
          played: mark?.played ?? false,
          playbackPositionTicks: 0,
          progress: 0,
          lastPlayed: mark?.lastPlayed,
        ),
        unSyncedData: row.unSyncedData || !sent,
      ),
  ];

  /// Sends what was marked offline, unless the book was read elsewhere since.
  Future<void> sendBookMarks(List<SyncedItem> rows) async {
    if (rows.isNotEmpty) {
      books.nextMarks.addAll(rows.map((row) => row.id));
      await (books.marks ??= _sendAllMarks().whenComplete(() => books.marks = null));
    }
  }

  /// The network can come back while the tries made without it are still failing: those asked for meanwhile follow.
  Future<void> _sendAllMarks() async {
    while (books.nextMarks.isNotEmpty && mounted) {
      final ids = books.nextMarks;
      books.nextMarks = {};
      await _sendBookMarks([
        for (final row in await itemsOf(ids))
          if (row.unSyncedData && row.userData != null) row,
      ]);
    }
  }

  Future<void> _sendBookMarks(List<SyncedItem> rows) async {
    // The positions first, one after the other: an older one must not land after a mark.
    await ref.read(bookPositionsProvider).flush();
    final sent = <String, UserData?>{};
    try {
      for (final row in rows) {
        final item = await api.api.itemsItemIdGet(userId: row.userId, itemId: row.id);
        if (item.statusCode == 404) {
          // Deleted from the server: nobody is left to tell.
          sent[row.id] = row.userData;
          continue;
        }
        if (!item.isSuccessful) {
          continue;
        }
        final body = bookMarkToSend(row.id, row.userData!, item.body?.userData);
        final answer = await api.api.userItemsItemIdUserDataPost(userId: row.userId, itemId: row.id, body: body);
        if (answer.isSuccessful) {
          sent[row.id] = row.userData;
        }
      }
    } catch (e) {
      log('Unable to send the marks of the books: $e');
    }
    if (sent.isNotEmpty && mounted) {
      // Marked again meanwhile: still to be sent.
      await editItems(
        sent.keys,
        (row) => _isSame(row.userData, sent[row.id]) ? row.copyWith(unSyncedData: false) : row,
      );
    }
  }

  /// Keeps the state shown offline in step with what [BookPositions] saves and sends.
  Future<void> updateBookPosition(BookPosition position) => _editBook(position.bookId, (row) {
    final here = row.userData ?? const UserData();
    return row.userId != position.userId || (here.lastPlayed?.isAfter(position.at) ?? false)
        ? row
        : row.copyWith(
            userData: here.copyWith(
              playbackPositionTicks: position.finished ? 0 : position.ticks,
              progress: position.finished ? 0 : 1,
              played: position.finished,
              lastPlayed: position.at,
            ),
          );
  });

  /// A series, or a lone book, from what is on this device: the server no longer has it, or doesn't answer. Null when
  /// nothing of it is here.
  Future<BookProviderModel?> localBooks(ItemBaseModel item) async {
    await saveBookEdits();
    final rows = item is BookModel ? await itemsOf([item.id]) : await getChildren(item.id);
    final found = [
      for (final row in rows)
        if (row.itemModel case final BookModel book) book,
    ];
    return found.isEmpty
        ? null
        : BookProviderModel(chapters: ReadingProgress(found).books, parentModel: item is BookModel ? null : item);
  }
}
