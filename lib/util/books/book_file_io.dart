import 'dart:async';
import 'dart:developer';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'package:archive/archive_io.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/loaded_image.dart';
import 'package:fladder/util/books/page_repair.dart';
import 'package:fladder/util/books/page_stream.dart';
import 'package:fladder/util/books/pdf_pages.dart';
import 'package:fladder/util/books/zip_index.dart';

const _folderPrefix = 'fladder_book_';

/// Held while a book is open. The system lets go of it when the app is killed.
const _lockName = 'lock';

/// The locks of this window, by the path of their file as [_hold] wrote it.
final _locks = <String, RandomAccessFile>{};

/// Downloads a book to a temporary folder and opens it. Unzipping runs in an isolate.
/// [isCancelled] is only needed where there is none.
Future<BookSource> openBookFile(Stream<List<int>> download, {required bool Function() isCancelled}) async {
  final temporary = await getTemporaryDirectory();
  final folder = await temporary.createTemp('$_folderPrefix${pid}_');
  try {
    await _hold(folder);
    final file = File('${folder.path}/book');
    final sink = await file.open(mode: FileMode.write);
    try {
      var at = 0;
      await for (final chunk in download) {
        await withRoom(() async {
          // From the same place when only a part of it could be written.
          await sink.setPosition(at);
          await sink.writeFrom(chunk);
        });
        at += chunk.length;
      }
    } catch (e) {
      log('Unable to download book: $e');
      throw BookOpenException(isDiskFull(e) ? BookFailure.noSpace : BookFailure.download);
    } finally {
      await sink.close();
    }
    return await openBookFolder(folder, file);
  } catch (_) {
    await _delete(folder);
    rethrow;
  }
}

/// Gives the path of the lock, for [_letGo].
Future<String> _hold(Directory folder, [String name = _lockName]) async {
  final path = '${folder.path}/$name';
  final lock = _locks[path] = await File(path).open(mode: FileMode.write);
  try {
    await lock.lock();
  } on FileSystemException catch (e) {
    log('No file locks here: $e');
  }
  return path;
}

Future<void> _letGo(String lock) async {
  await _locks.remove(lock)?.close();
  await File(lock).delete().then((_) {}, onError: (_) {});
}

/// Writes something big; when the device is full, once more after [makeRoom].
Future<T> withRoom<T>(Future<T> Function() write, {Future<void> Function() makeRoom = _makeRoom}) async {
  try {
    return await write();
  } catch (e) {
    if (!isDiskFull(e)) {
      rethrow;
    }
    await makeRoom();
    return write();
  }
}

/// The pages kept from other books are worth less than the book to read.
Future<void> _makeRoom() => trimPageCache(0);

/// Opens a book downloaded for offline reading, which stays as it is. Pages are unpacked as for any other.
Future<BookSource> openLocalBook(File file) async {
  final head = BytesBuilder();
  await file.openRead(0, bookHeadLength).forEach(head.add);
  if (sniffBook(head.takeBytes()) == BookContainer.pdf) {
    openLocalBooks.add(file.path);
    void release() => openLocalBooks.remove(file.path);
    try {
      return await openPdf(() => PdfDocument.openFile(file.path), onDispose: () async => release());
    } catch (_) {
      release();
      rethrow;
    }
  }
  final folder = await (await getTemporaryDirectory()).createTemp('$_folderPrefix${pid}_');
  try {
    await _hold(folder);
    return await openBookFolder(folder, file, keepFile: true);
  } catch (_) {
    await _delete(folder);
    rethrow;
  }
}

Future<BookSource> openBookFolder(Directory folder, File file, {bool keepFile = false}) async {
  final head = BytesBuilder();
  await file.openRead(0, bookHeadLength).forEach(head.add);
  final container = sniffBook(head.takeBytes());
  if (container == BookContainer.pdf) {
    return openPdf(() => PdfDocument.openFile(file.path), onDispose: () => _delete(folder));
  }

  final (folderPath, filePath) = (folder.path, file.path);
  final List<(String, PixelSize, PageDamage, String)> files;
  try {
    files = await withRoom(() => Isolate.run(() => _extract(filePath, folderPath, container)));
  } on FileSystemException catch (e) {
    throw isDiskFull(e) ? const BookOpenException(BookFailure.noSpace) : e;
  }
  if (!keepFile) {
    await file.delete();
  }
  return BookSource(
    pages: [for (final (path, size, damage, _) in files) FilePage(path, size, damage: damage)],
    names: [for (final (_, _, _, name) in files) name],
    dispose: () => _delete(folder),
  );
}

/// ENOSPC, and what Windows says: ERROR_HANDLE_DISK_FULL, ERROR_DISK_FULL.
bool isDiskFull(Object error) =>
    error is FileSystemException &&
    (Platform.isWindows ? const {39, 112} : const {28}).contains(error.osError?.errorCode);

/// Pages are written under their rank: archive names come from outside and could leave the folder.
List<(String, PixelSize, PageDamage, String)> _extract(String file, String folder, BookContainer container) {
  final input = InputFileStream(file);
  final budget = UnpackBudget();
  try {
    return [
      for (final (index, entry) in pageEntries(input, container).indexed)
        () {
          final (:bytes, :size, :damage) = checkPage(readEntry(entry, budget));
          final path = '$folder/$index';
          File(path).writeAsBytesSync(bytes);
          return (path, size, damage, entry.name);
        }(),
    ];
  } finally {
    input.closeSync();
  }
}

/// Windows refuses while a page is being decoded or an antivirus reads the file: tries again a little later.
Future<void> _delete(Directory folder) async {
  await _locks.remove('${folder.path}/$_lockName')?.close();
  for (var attempt = 1; attempt <= 5; attempt++) {
    try {
      await folder.delete(recursive: true);
      return;
    } on FileSystemException {
      if (!folder.existsSync()) {
        return;
      }
      await Future<void>.delayed(Duration(milliseconds: 100 * attempt));
    }
  }
  // Left to [deleteBookLeftovers].
}

/// Unpacked books of a reader that was killed, for the start of the app. Those another window reads are left alone.
Future<void> deleteBookLeftovers([Directory? temporary, DateTime? now]) async {
  try {
    await for (final entity in (temporary ?? await getTemporaryDirectory()).list()) {
      if (entity is Directory && await _isLeftover(entity, now ?? DateTime.now())) {
        await _delete(entity);
      }
    }
  } catch (e) {
    // Some systems refuse to list the shared temporary folder.
    log('Unable to look for unpacked books: $e');
  }
}

Future<bool> _isLeftover(Directory folder, DateTime now) async {
  final name = folder.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
  if (!name.startsWith(_folderPrefix)) {
    return false;
  }
  final owner = int.tryParse(name.substring(_folderPrefix.length).split('_').first);
  final lock = File('${folder.path}/$_lockName');
  // Windows of one app share a process, whose locks some systems don't refuse to itself. In a sandbox (Flatpak), a killed
  // app can also have had the number of this one.
  if (owner == null || owner == pid || !lock.existsSync()) {
    // Another version of the app, or killed right at the start.
    return (await folder.stat()).modified.isBefore(now.subtract(const Duration(days: 1)));
  }
  return !await _isHeld(lock);
}

/// Whether another process holds [lock].
Future<bool> _isHeld(File lock) async {
  final file = await lock.open(mode: FileMode.append);
  try {
    await file.lock();
    return false;
  } on FileSystemException {
    return true;
  } finally {
    await file.close();
  }
}

class FilePage extends ArchivePage {
  FilePage(this.path, PixelSize size, {super.damage})
    : super(width: size.width.toDouble(), height: size.height.toDouble());

  final String path;

  @override
  ImageProvider get source => FileImage(File(path));

  /// Small enough for the engine, which decodes far faster than the cutting.
  @override
  ImageProvider? get preview => isStrip
      ? ResizeImage(source, width: BookPage.maxSide, height: BookPage.maxSide, policy: ResizeImagePolicy.fit)
      : null;

  /// Cut once, one page at a time: a decoded strip takes tens of megabytes. Each piece is there as soon as it is cut.
  late final List<Completer<String>> _tiles = _startCutting();
  static Future<void> _queue = Future.value();

  List<Completer<String>> _startCutting() {
    final tiles = [for (var i = 0; i < tileCount; i++) Completer<String>()..future.ignore()];
    _queue = _queue.then((_) => _cut(tiles));
    return tiles;
  }

  Future<void> _cut(List<Completer<String>> tiles) async {
    final messages = ReceivePort();
    try {
      final arguments = (path, messages.sendPort);
      await Isolate.spawn(_cutInto, arguments, onError: messages.sendPort, onExit: messages.sendPort);
      // Paths in order, then what went wrong if anything did, then null.
      var done = 0;
      await for (final message in messages) {
        if (message is! String) {
          break;
        }
        tiles[done++].complete(message);
      }
    } catch (e) {
      log('Unable to cut a page: $e');
    } finally {
      messages.close();
      for (final tile in tiles.where((tile) => !tile.isCompleted)) {
        tile.completeError(const FormatException('Unreadable page'));
      }
    }
  }

  static void _cutInto((String, SendPort) arguments) {
    for (final tile in cutStrip(arguments.$1)) {
      arguments.$2.send(tile);
    }
  }

  @override
  void prepare() {
    if (isStrip) {
      _tiles;
    }
  }

  @override
  ImageProvider strip(int tile) => LoadedImage((
    path,
    tile,
  ), () async => decodeWhole(await ui.ImmutableBuffer.fromFilePath(await _tiles[tile].future)));
}

/// Cuts a very tall image into files of [ArchivePage.stripRows] rows, one after the other: the engine can't decode a part
/// of an image.
Iterable<String> cutStrip(String path) sync* {
  final image = img.decodeImage(File(path).readAsBytesSync());
  if (image == null) {
    throw const FormatException('Unreadable page');
  }
  for (var top = 0; top < image.height; top += ArchivePage.stripRows) {
    final tile = '$path.$top';
    final rows = math.min(ArchivePage.stripRows, image.height - top);
    final cut = img.copyCrop(image, x: 0, y: top, width: image.width, height: rows);
    File(tile).writeAsBytesSync(img.encodeJpg(cut, quality: 92));
    yield tile;
  }
}

const _cacheName = 'fladder_pages';

/// Dated each time the book opens.
const _readName = 'read';

/// "12-800x15000-incomplete": the file says all there is to know of its page.
final _keptPage = RegExp(r'^(\d+)-(\d+)x(\d+)-([a-z]+)$');

/// "lock-1234-7": the process, and a number of its own. Each reader has its lock, since two can read one book.
final _readerLock = RegExp('^$_lockName-(\\d+)-');
int _readers = 0;

/// Opening, closing and cleaning never overlap: a book opened again at once keeps its files.
Future<void> _cacheWork = Future.value();

Future<T> _oneAtATime<T>(Future<T> Function() work) {
  final result = _cacheWork.then((_) => work());
  _cacheWork = result.then((_) {}, onError: (_) {});
  return result;
}

String _nameOf(FileSystemEntity entity) => entity.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);

/// Files for the pages of the book [key], those kept from the last time included. With a limit of 0, or when the cache
/// can't be written, a folder that goes with the reader.
Future<PageStore> openPageStore(String key, BookLoadingLimits limits) async {
  if (limits.cacheMb > 0) {
    try {
      return await _oneAtATime(() => _openKept(key, limits.cacheMb));
    } on FileSystemException catch (e) {
      log('Unable to keep the pages of this book: $e');
    }
  }
  final folder = await (await getTemporaryDirectory()).createTemp('$_folderPrefix${pid}_');
  await _hold(folder);
  return _FileStore(folder, const {}, () => _delete(folder));
}

Future<PageStore> _openKept(String key, int megabytes) async {
  // The key holds what the server says: never a path.
  final name = key.replaceAll(RegExp('[^a-zA-Z0-9]'), '_');
  final folder = await Directory('${(await getTemporaryDirectory()).path}/$_cacheName/$name').create(recursive: true);
  final lock = await _hold(folder, '$_lockName-$pid-${DateTime.now().microsecondsSinceEpoch}${_readers++}');
  await File('${folder.path}/$_readName').writeAsString('', flush: true);
  final damages = PageDamage.values.asNameMap();
  final kept = <int, ArchivePage>{};
  await for (final file in folder.list()) {
    final match = _keptPage.firstMatch(_nameOf(file));
    final damage = damages[match?.group(4)];
    if (file is File && match != null && damage != null) {
      final size = (width: int.parse(match.group(2)!), height: int.parse(match.group(3)!));
      if (size.width > 0 && size.height > 0) {
        kept[int.parse(match.group(1)!)] = FilePage(file.path, size, damage: damage);
      }
    }
  }
  return _FileStore(
    folder,
    kept,
    () => _oneAtATime(() async {
      await _letGo(lock);
      await _trim(megabytes);
    }),
  );
}

/// Deletes the pages of the books read the longest ago, down to [megabytes]. Those a reader holds open stay.
Future<void> trimPageCache(int megabytes) => _oneAtATime(() => _trim(megabytes));

Future<void> _trim(int megabytes) async {
  try {
    final cache = Directory('${(await getTemporaryDirectory()).path}/$_cacheName');
    if (!await cache.exists()) {
      return;
    }
    final books = <({Directory folder, int bytes, DateTime read, bool isOpen})>[];
    await for (final folder in cache.list()) {
      if (folder is! Directory) {
        continue;
      }
      // Decided once, before anything is deleted.
      final isOpen = await _isOpen(folder);
      var bytes = 0;
      await for (final file in folder.list()) {
        // Pieces of a strip are cut again each time, and what was half written is of no use.
        if (!isOpen && _nameOf(file).contains('.')) {
          await file.delete().then((_) {}, onError: (_) {});
        } else {
          bytes += (await file.stat()).size;
        }
      }
      final read = (await File('${folder.path}/$_readName').stat()).modified;
      books.add((folder: folder, bytes: bytes, read: read, isOpen: isOpen));
    }
    books.sort((a, b) => b.read.compareTo(a.read));
    var left = megabytes * 1024 * 1024;
    for (final book in books) {
      left -= book.bytes;
      if ((left < 0 || book.bytes == 0) && !book.isOpen) {
        await _delete(book.folder);
      }
    }
  } catch (e) {
    log('Unable to look for kept pages: $e');
  }
}

/// Whether a reader has this book open. The locks of readers that were killed go.
Future<bool> _isOpen(Directory folder) async {
  var isOpen = false;
  await for (final file in folder.list()) {
    final owner = file is File ? _readerLock.firstMatch(_nameOf(file))?.group(1) : null;
    if (file is! File || owner == null) {
      continue;
    }
    if (_locks.keys.any((lock) => _nameOf(File(lock)) == _nameOf(file))) {
      isOpen = true;
      continue;
    }
    bool isAlive;
    try {
      // Windows of one app share a process, whose locks some systems don't refuse to itself: only the date tells. In a
      // sandbox (Flatpak), a killed app can also have had the number of this one.
      isAlive = int.parse(owner) == pid
          ? (await file.stat()).modified.isAfter(DateTime.now().subtract(const Duration(days: 1)))
          : await _isHeld(file);
    } on FileSystemException {
      isAlive = true;
    }
    if (isAlive) {
      isOpen = true;
    } else {
      await file.delete().then((_) {}, onError: (_) {});
    }
  }
  return isOpen;
}

class _FileStore implements PageStore {
  _FileStore(this._folder, this.kept, this._close);

  final Directory _folder;
  final Future<void> Function() _close;

  /// The kept books are only given up once.
  bool _madeRoom = false;

  @override
  final Map<int, ArchivePage> kept;

  @override
  int? get room => null;

  @override
  bool isLost(ArchivePage content) => content is FilePage && !File(content.path).existsSync();

  @override
  Future<({ArchivePage content, int length})> put(int page, Uint8List packed, int method, int limit) async {
    final start = '${_folder.path}/$page';
    Future<(String, PixelSize, PageDamage, int)> write() => Isolate.run(() => _write(start, packed, method, limit));
    try {
      final (path, size, damage, length) = await (_madeRoom ? write() : withRoom(write, makeRoom: _makeRoomOnce));
      return (content: FilePage(path, size, damage: damage), length: length);
    } on FileSystemException catch (e) {
      throw isDiskFull(e) ? const BookOpenException(BookFailure.noSpace) : e;
    }
  }

  Future<void> _makeRoomOnce() {
    _madeRoom = true;
    return _makeRoom();
  }

  static (String, PixelSize, PageDamage, int) _write(String start, Uint8List packed, int method, int limit) {
    final (page: (:bytes, :size, :damage), :length) = unpackAndCheck(packed, method, limit);
    final path = '$start-${size.width}x${size.height}-${damage.name}';
    // The system can empty the cache while the book is open.
    final part = File('$path.part');
    part.parent.createSync(recursive: true);
    // Under its name once whole only: it can be found there by the next reading.
    part
      ..writeAsBytesSync(bytes, flush: true)
      ..renameSync(path);
    return (path, size, damage, length);
  }

  @override
  void drop(int page, ArchivePage content) {
    if (content is! FilePage) {
      return;
    }
    final pieces = [
      if (content.isStrip)
        for (var i = 0; i < content.tileCount; i++) '${content.path}.${i * ArchivePage.stripRows}',
    ];
    for (final path in [content.path, ...pieces]) {
      File(path).delete().then((_) {}, onError: (_) {});
    }
  }

  @override
  Future<void> dispose() => _close();
}
