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

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/loaded_image.dart';
import 'package:fladder/util/books/page_repair.dart';
import 'package:fladder/util/books/pdf_pages.dart';

const _folderPrefix = 'fladder_book_';

/// Held while a book is open. The system lets go of it when the app is killed.
const _lockName = 'lock';
final _locks = <String, RandomAccessFile>{};

/// Downloads a book to a temporary folder and opens it. Unzipping runs in an isolate.
/// [isCancelled] is only needed where there is none.
Future<BookSource> openBookFile(Stream<List<int>> download, {required bool Function() isCancelled}) async {
  final temporary = await getTemporaryDirectory();
  final folder = await temporary.createTemp('$_folderPrefix${pid}_');
  try {
    await _hold(folder);
    final file = File('${folder.path}/book');
    final sink = file.openWrite();
    try {
      await sink.addStream(download);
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

Future<void> _hold(Directory folder) async {
  final lock = _locks[folder.path] = await File('${folder.path}/$_lockName').open(mode: FileMode.write);
  try {
    await lock.lock();
  } on FileSystemException catch (e) {
    log('No file locks here: $e');
  }
}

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
    files = await Isolate.run(() => _extract(filePath, folderPath, container));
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
  await _locks.remove(folder.path)?.close();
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
  final file = await lock.open(mode: FileMode.append);
  try {
    await file.lock();
    return true;
  } on FileSystemException {
    return false;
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
