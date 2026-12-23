import 'dart:developer';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/painting.dart';

import 'package:archive/archive.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:web/web.dart' as web;

import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/loaded_image.dart';
import 'package:fladder/util/books/page_repair.dart';
import 'package:fladder/util/books/pdf_pages.dart';

/// Nothing is written on web.
Future<BookSource> openLocalBook(Object file) => throw UnsupportedError('No local books on web');

Future<void> deleteBookLeftovers() async {}

/// Downloads a book to memory and opens it. Pages are unzipped here once, so turning a page costs nothing.
Future<BookSource> openBookFile(Stream<List<int>> download, {required bool Function() isCancelled}) async {
  final builder = BytesBuilder(copy: false);
  try {
    await download.forEach(builder.add);
  } catch (e) {
    log('Unable to download book: $e');
    throw const BookOpenException(BookFailure.download);
  }
  final bytes = builder.takeBytes();
  final container = sniffBook(Uint8List.sublistView(bytes, 0, math.min(bytes.length, bookHeadLength)));
  if (container == BookContainer.pdf) {
    return openPdf(() => PdfDocument.openData(bytes));
  }

  final pages = <MemoryPage>[];
  final names = <String>[];
  final budget = UnpackBudget();
  final sinceFrame = Stopwatch()..start();
  for (final entry in pageEntries(InputMemoryStream(bytes), container)) {
    if (isCancelled()) {
      break;
    }
    final page = checkPage(readEntry(entry, budget));
    names.add(entry.name);
    pages.add(MemoryPage(page.bytes, page.size, damage: page.damage));
    // No isolate on web: let the loading animation run, but not after each page, since every pause can cost a frame.
    if (sinceFrame.elapsedMilliseconds > 30) {
      await Future<void>.delayed(Duration.zero);
      sinceFrame.reset();
    }
  }
  return BookSource(pages: pages, names: names, dispose: () async {});
}

class MemoryPage extends ArchivePage {
  MemoryPage(this.bytes, PixelSize size, {super.damage})
    : super(width: size.width.toDouble(), height: size.height.toDouble());

  final Uint8List bytes;

  @override
  ImageProvider get source => MemoryImage(bytes);

  /// The browser decodes the rows it is asked for.
  @override
  ImageProvider strip(int tile) => LoadedImage((this, tile), () async {
    final top = tile * ArchivePage.stripRows;
    final rows = math.min(ArchivePage.stripRows, height.toInt() - top);
    final blob = web.Blob([bytes.toJS].toJS);
    final bitmap = await web.window.createImageBitmap(blob, 0.toJS, top, width.toInt(), rows).toDart;
    return ui_web.createImageFromImageBitmap(bitmap);
  });
}
