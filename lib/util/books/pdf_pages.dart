import 'dart:developer';
import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'package:pdfrx/pdfrx.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/loaded_image.dart';

/// Opens a PDF; [onDispose] runs once the document is closed.
Future<BookSource> openPdf(Future<PdfDocument> Function() open, {Future<void> Function()? onDispose}) async {
  final PdfDocument document;
  try {
    await pdfrxFlutterInitialize();
    document = await open();
  } catch (e) {
    log('Unable to open PDF: $e');
    throw const BookOpenException(BookFailure.unreadable, 'PDF');
  }
  if (document.pages.isEmpty) {
    await document.dispose();
    throw const BookOpenException(BookFailure.empty);
  }
  return BookSource(
    pages: [for (final page in document.pages) PdfBookPage(page)],
    dispose: () async {
      await document.dispose();
      await onDispose?.call();
    },
  );
}

class PdfBookPage extends BookPage {
  PdfBookPage(this.page) : super(width: page.width, height: page.height);

  final PdfPage page;

  @override
  bool get isStrip => aspect > 3;

  @override
  double get tileHeight => isStrip ? width * 2 : height;

  /// Rendered at twice its size on screen, so that zooming shows more detail.
  @override
  ImageProvider image(Size view) => _render(0, height, math.min(view.width, view.height / aspect) * 2);

  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) {
    final top = tile * tileHeight;
    return _render(top, math.min(tileHeight, height - top), viewWidth * math.max(1, zoom));
  }

  /// The rows from [top] over [rows] points, on a page [pixelWidth] wide.
  ImageProvider _render(double top, double rows, double pixelWidth) {
    final limit = BookPage.maxSide / math.max(1, rows / width);
    final scale = math.min(pixelWidth, limit) / width;
    final pixels = (width: (width * scale).round(), height: math.max(1, (rows * scale).round()));
    return LoadedImage((page.document, page.pageNumber, top, pixels), () async {
      final image = await page.renderForDisplay(
        y: (top * scale).round(),
        width: pixels.width,
        height: pixels.height,
        fullWidth: width * scale,
        fullHeight: height * scale,
        backgroundColor: 0xFFFFFFFF,
      );
      return image ?? (throw StateError('PDF page ${page.pageNumber} was not rendered'));
    });
  }
}
