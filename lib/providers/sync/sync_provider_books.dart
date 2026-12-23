import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:background_downloader/background_downloader.dart';
import 'package:collection/collection.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/sync/background_download_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/books/book_downloads.dart';
import 'package:fladder/util/books/book_source.dart';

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
    final wanted = <SyncedItem>[];
    // Each one writes its data and its cover.
    for (final some in books.slices(4)) {
      wanted.addAll(
        (await Future.wait(
          some.map((book) async {
            final dto = listing.firstWhereOrNull((dto) => dto.id == book.id);
            if (dto == null) {
              return null;
            }
            final item = await createSyncItem(dto, parent: parent);
            return item.videoFile.existsSync() && item.videoFileName?.isNotEmpty == true
                ? null
                : item.copyWith(
                    videoFileName: (item.videoFileName ?? '${book.id}.book').replaceAll(_forbiddenInNames, '_'),
                    fileSize: sizes[book.id] ?? item.fileSize,
                    syncing: true,
                  );
          }),
        )).nonNulls,
      );
    }
    await saveItems(wanted);
    for (final item in wanted) {
      await syncPhotoFile(item);
    }
  }

  Future<List<BaseItemDto>> _listBooks(String? folderId, List<String> bookIds) async => folderId == null
      ? (await Future.wait(
          bookIds.map((id) async => (await api.usersUserIdItemsItemIdGetBaseItem(itemId: id)).body),
        )).nonNulls.toList()
      : (await api.api.itemsGet(
              userId: ref.read(userProvider)?.id,
              parentId: folderId,
              recursive: true,
              includeItemTypes: [BaseItemKind.book],
              fields: _bookFields,
            )).bodyOrThrow.items ??
            const [];

  /// Every book of the series, those left on the server too: without them, what was read and what comes next would be
  /// wrong offline.
  Future<void> _writeListing(SyncedItem folder, List<BaseItemDto> books) =>
      _writeWhole(folder.overlayFile, {'books': books.map((book) => book.toJson()).toList()});

  /// In one go: the database reads these files whenever a row changes, and the app can be killed at any time.
  Future<void> _writeWhole(File file, Map<String, dynamic> content) async {
    final draft = File('${file.path}.new');
    await draft.writeAsString(jsonEncode(content), flush: true);
    await draft.rename(file.path);
  }

  /// The books of a series as last seen online, the downloaded ones with their state on this device.
  Future<({List<BookModel> books, Set<String> onDevice})> offlineSeries(String folderId) async {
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

  Future<void> bookDownloaded(String bookId) async {
    final item = await getSyncedItem(bookId);
    if (item != null && item.itemModel is BookModel && item.videoFile.existsSync()) {
      await saveItems([item.copyWith(syncing: false, fileSize: item.videoFile.lengthSync())]);
    }
  }

  /// After a start or a cut: what was interrupted goes on, what ended meanwhile is noted.
  Future<void> resumeBooks() async {
    final downloader = ref.read(backgroundDownloaderProvider);
    final wanted = (await allItems()).where((item) => item.syncing && item.itemModel is BookModel).toList();
    if (downloader == null || wanted.isEmpty) {
      return;
    }
    // Android goes on downloading without the app.
    final running = {for (final task in await downloader.allTasks()) task.taskId: task};
    for (final item in wanted) {
      final known = ref.read(downloadTasksProvider(item.id));
      final task = running[item.id];
      if (known.isEnqueuedOrDownloading || known.status == TaskStatus.paused) {
        continue;
      } else if (task is DownloadTask) {
        ref.read(activeDownloadTasksProvider.notifier).update((state) => [...state, task]);
        ref.read(downloadTasksProvider(item.id).notifier).state = DownloadStream(
          id: item.id,
          task: task,
          status: TaskStatus.enqueued,
        );
      } else if (item.videoFile.existsSync() &&
          ((item.fileSize ?? 0) == 0 || item.videoFile.lengthSync() == item.fileSize)) {
        await bookDownloaded(item.id);
      } else {
        await syncPhotoFile(item, force: true);
      }
    }
  }

  /// Compares the downloaded books of a series, or a lone one, with the server: reading state, tags, and the file
  /// itself. A file that changed is downloaded again; the old one stays until then.
  Future<void> refreshBooks(SyncedItem root) async {
    final isFolder = root.itemModel is! BookModel;
    final books = isFolder ? await getChildren(root.id) : [root];
    final askedAt = DateTime.now().toUtc();
    final listing = await _listBooks(isFolder ? root.id : null, [root.id]);
    if (isFolder && listing.isNotEmpty) {
      await _writeListing(root, listing);
    }
    for (final item in books.where((item) => item.itemModel is BookModel)) {
      final dto = listing.firstWhereOrNull((dto) => dto.id == item.id);
      if (dto == null) {
        // No longer on the server: what is on the device stays.
        continue;
      }
      RemoteFile? replacement;
      if (dto.etag != item.data?.etag) {
        if (!item.syncing && item.videoFile.existsSync() && !openLocalBooks.contains(item.videoFile.path)) {
          final remote = await remoteFile(item.id);
          if (remote == null) {
            // Asked again next time, since the old mark is kept.
            continue;
          }
          final file = item.videoFile.statSync();
          if (isFileChanged(length: file.size, downloaded: file.modified, remote: remote)) {
            replacement = remote;
          }
        }
        await _writeWhole(item.dataFile, dto.toJson());
      }
      // Read again: the user can have turned pages meanwhile, or deleted the book.
      final current = await getSyncedItem(item.id);
      if (current == null) {
        continue;
      }
      final server = UserData.fromDto(dto.userData);
      // Not sent yet, or sent after this list was asked for: the latest wins. Otherwise the server says, a book marked
      // unread elsewhere included, which has no date.
      final isPending =
          current.unSyncedData ||
          ref.read(bookPositionsProvider).kept(item.id) != null ||
          (current.userData?.lastPlayed?.isAfter(askedAt) ?? false);
      final updated = current.copyWith(
        userData: isPending ? UserData.determineLastUserData([server, current.userData]) : server,
        syncing: current.syncing || replacement != null,
        fileSize: replacement?.size ?? current.fileSize,
      );
      await saveItems([updated]);
      if (replacement != null) {
        await syncPhotoFile(updated, force: true);
      }
    }
  }

  /// At the start and after a cut. A call made meanwhile joins the one that runs, so that nothing starts twice.
  Future<void> lookAfterBooks() => booksCheck ??= _lookAfterBooks().whenComplete(() => booksCheck = null);

  Future<void> _lookAfterBooks() async {
    if (kIsWeb || ref.read(offlineStateProvider)) {
      return;
    }
    try {
      await resumeBooks();
      for (final root in (await allItems()).where((item) => item.parentId == null)) {
        if (root.itemModel is BookModel || (await getChildren(root.id)).firstOrNull?.itemModel is BookModel) {
          await refreshBooks(root);
        }
      }
    } catch (e) {
      log('Unable to compare the downloaded books: $e');
    }
  }

  /// Keeps the state shown offline in step with what [BookPositions] saves and sends.
  Future<void> updateBookPosition(BookPosition position) async {
    final item = await getSyncedItem(position.bookId);
    if (item == null || item.userId != position.userId) {
      return;
    }
    await saveItems([
      item.copyWith(
        userData: (item.userData ?? const UserData()).copyWith(
          playbackPositionTicks: position.finished ? 0 : position.ticks,
          progress: position.finished ? 0 : 1,
          played: position.finished,
          lastPlayed: position.at,
        ),
      ),
    ]);
  }
}
