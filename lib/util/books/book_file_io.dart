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

/// Downloads a book to a temporary folder and opens it. Unzipping runs in an isolate.
/// [isCancelled] is only needed where there is none.
Future<BookSource> openBookFile(Stream<List<int>> download, {required bool Function() isCancelled}) async {
  final temporary = await getTemporaryDirectory();
  await _deleteLeftovers(temporary);
  final folder = await temporary.createTemp(_folderPrefix);
  try {
    final file = File('${folder.path}/book');
    final sink = file.openWrite();
    try {
      await sink.addStream(download);
    } catch (e) {
      log('Unable to download book: $e');
      throw const BookOpenException(BookFailure.download);
    } finally {
      await sink.close();
    }
    return await openBookFolder(folder, file);
  } catch (_) {
    await _delete(folder);
    rethrow;
  }
}

Future<BookSource> openBookFolder(Directory folder, File file) async {
  final head = BytesBuilder();
  await file.openRead(0, bookHeadLength).forEach(head.add);
  final container = sniffBook(head.takeBytes());
  if (container == BookContainer.pdf) {
    return openPdf(() => PdfDocument.openFile(file.path), onDispose: () => _delete(folder));
  }

  final (folderPath, filePath) = (folder.path, file.path);
  final files = await Isolate.run(() => _extract(filePath, folderPath, container));
  await file.delete();
  return BookSource(
    pages: [for (final (path, size, damage) in files) FilePage(path, size, damage: damage)],
    dispose: () => _delete(folder),
  );
}

/// Pages are written under their rank: archive names come from outside and could leave the folder.
List<(String, PixelSize, PageDamage)> _extract(String file, String folder, BookContainer container) {
  final input = InputFileStream(file);
  final budget = UnpackBudget();
  try {
    return [
      for (final (index, entry) in pageEntries(input, container).indexed)
        () {
          final (:bytes, :size, :damage) = checkPage(readEntry(entry, budget));
          final path = '$folder/$index';
          File(path).writeAsBytesSync(bytes);
          return (path, size, damage);
        }(),
    ];
  } finally {
    input.closeSync();
  }
}

/// Windows refuses while a page is being decoded or an antivirus reads the file: tries again a little later.
Future<void> _delete(Directory folder) async {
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
  // Left to [_deleteLeftovers].
}

/// Folders of a reader that was killed. Another window can be reading, so only old ones.
Future<void> _deleteLeftovers(Directory temporary) async {
  final limit = DateTime.now().subtract(const Duration(days: 1));
  try {
    await for (final entity in temporary.list()) {
      if (entity is Directory &&
          entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty).startsWith(_folderPrefix) &&
          (await entity.stat()).modified.isBefore(limit)) {
        await _delete(entity);
      }
    }
  } on FileSystemException {
    // Some systems refuse to list the shared temporary folder.
  }
}

class FilePage extends ArchivePage {
  FilePage(this.path, PixelSize size, {super.damage})
    : super(width: size.width.toDouble(), height: size.height.toDouble());

  final String path;

  @override
  ImageProvider get source => FileImage(File(path));

  /// Cut once, one page at a time: a decoded strip takes tens of megabytes.
  late final Future<List<String>> _tiles = _queue = _queue.then((_) => _cut(), onError: (_) => _cut());
  static Future<List<String>> _queue = Future.value(const []);

  Future<List<String>> _cut() {
    final path = this.path;
    return Isolate.run(() => cutStrip(path));
  }

  @override
  void prepare() {
    if (isStrip) {
      _tiles.ignore();
    }
  }

  @override
  ImageProvider strip(int tile) =>
      LoadedImage((path, tile), () async => decodeWhole(await ui.ImmutableBuffer.fromFilePath((await _tiles)[tile])));
}

/// Cuts a very tall image into files of [ArchivePage.stripRows] rows: the engine can't decode a part of an image.
List<String> cutStrip(String path) {
  final image = img.decodeImage(File(path).readAsBytesSync());
  if (image == null) {
    throw const FormatException('Unreadable page');
  }
  return [
    for (var top = 0; top < image.height; top += ArchivePage.stripRows)
      () {
        final tile = '$path.$top';
        final rows = math.min(ArchivePage.stripRows, image.height - top);
        final cut = img.copyCrop(image, x: 0, y: top, width: image.width, height: rows);
        File(tile).writeAsBytesSync(img.encodeJpg(cut, quality: 92));
        return tile;
      }(),
  ];
}
