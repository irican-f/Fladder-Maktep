import 'dart:async';
import 'dart:developer';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'package:archive/archive.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:web/web.dart' as web;

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/loaded_image.dart';
import 'package:fladder/util/books/page_repair.dart';
import 'package:fladder/util/books/page_stream.dart';
import 'package:fladder/util/books/pdf_pages.dart';
import 'package:fladder/util/books/zip_index.dart';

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

Future<void> trimPageCache(int megabytes) async {}

/// Memory for the pages near the one on screen.
Future<PageStore> openPageStore(String key, BookLoadingLimits limits) async =>
    _MemoryStore(limits.keepMb * 1024 * 1024);

class _MemoryStore implements PageStore {
  _MemoryStore(this.room);

  @override
  final int room;

  @override
  Map<int, ArchivePage> get kept => const {};

  @override
  Future<({ArchivePage content, int length})> put(int page, Uint8List packed, int method, int limit) async {
    final (page: (:bytes, :size, :damage), :length) = unpackAndCheck(packed, method, limit);
    return (content: MemoryPage(bytes, size, damage: damage), length: length);
  }

  @override
  bool isLost(ArchivePage content) => false;

  @override
  void drop(int page, ArchivePage content) {
    if (content is MemoryPage) {
      content.bytes = Uint8List(0);
    }
  }

  @override
  Future<void> dispose() async {}
}

class MemoryPage extends ArchivePage {
  MemoryPage(this.bytes, PixelSize size, {super.damage})
    : super(width: size.width.toDouble(), height: size.height.toDouble());

  /// Emptied when the page is dropped: the image cache still holds the page itself.
  Uint8List bytes;

  @override
  ImageProvider get source => PageImage(this);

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

/// The whole image of a page in memory. Two of one page are the same; unlike with [MemoryImage], the image cache doesn't
/// hold the bytes.
class PageImage extends ImageProvider<PageImage> {
  const PageImage(this.page);

  final MemoryPage page;

  @override
  Future<PageImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(PageImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(key, decode), scale: 1);

  Future<ui.Codec> _load(PageImage key, ImageDecoderCallback decode) async {
    try {
      return await decode(await ui.ImmutableBuffer.fromUint8List(key.page.bytes));
    } catch (_) {
      // A failure must not stay cached.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is PageImage && identical(other.page, page);

  @override
  int get hashCode => identityHashCode(page);
}
