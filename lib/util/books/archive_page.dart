import 'package:flutter/painting.dart';

import 'package:fladder/models/books/book_page.dart';

/// A page that is an image file. [source] is where its bytes are: a temporary file, or memory on web.
abstract class ArchivePage extends BookPage {
  const ArchivePage({required super.width, required super.height, super.damage});

  ImageProvider get source;

  ImageProvider strip(int tile);

  static const stripRows = 2048;

  @override
  bool get isStrip => height > BookPage.maxSide && aspect > 3;

  @override
  double get tileHeight => isStrip ? stripRows.toDouble() : height;

  ImageProvider _within(int width, int height) =>
      ResizeImage(source, width: width, height: height, policy: ResizeImagePolicy.fit);

  // ponytail: page by page shows a strip in one piece, so shrunk to 8192 tall. Strips open in vertical mode by default.
  @override
  ImageProvider image(Size view) => _within(BookPage.maxSide, isStrip ? BookPage.maxSide * 2 : BookPage.maxSide);

  /// Twice the screen width leaves room to zoom without holding a full scan.
  @override
  ImageProvider tileImage(int tile, {required double viewWidth, double zoom = 1}) =>
      isStrip ? strip(tile) : _within((viewWidth * 2).ceil().clamp(1, BookPage.maxSide), BookPage.maxSide);
}
