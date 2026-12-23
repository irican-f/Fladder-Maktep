import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;

import 'package:fladder/models/books/book_page.dart';

/// A book opened for the page reader.
class BookSource {
  const BookSource({required this.pages, required this.dispose, this.names = const []});

  final List<BookPage> pages;

  /// Of the pages in the archive; empty for a PDF.
  final List<String> names;

  /// Deletes temporary files and frees the document.
  final Future<void> Function() dispose;
}

enum BookFailure { download, forbidden, unsupported, unreadable, empty, tooLarge, offline, noSpace }

/// Downloaded books that a reader holds open, by path: a PDF is read from its own file. Not to be deleted or replaced.
final openLocalBooks = <String>{};

class BookOpenException implements Exception {
  const BookOpenException(this.failure, [this.format]);

  final BookFailure failure;

  /// Format found in the content ("RAR"), when it differs from what the extension says.
  final String? format;

  @override
  String toString() => 'BookOpenException(${failure.name}, $format)';
}

enum BookContainer { zip, tar, pdf }

/// Bytes needed by [sniffBook].
const bookHeadLength = 512;

/// What the file really is: a .cbz holding a RAR is common.
BookContainer sniffBook(Uint8List head) {
  bool has(String magic, [int at = 0]) =>
      head.length >= at + magic.length &&
      Iterable<int>.generate(magic.length).every((i) => head[at + i] == magic.codeUnitAt(i));

  if (has('PK\x05\x06')) {
    throw const BookOpenException(BookFailure.empty);
  }
  if (has('PK')) {
    return BookContainer.zip;
  }
  if (Iterable<int>.generate(head.length).any((at) => head[at] == 0x25 && has('%PDF-', at))) {
    return BookContainer.pdf;
  }
  if (has('Rar!')) {
    throw const BookOpenException(BookFailure.unsupported, 'RAR');
  }
  if (has('7z\xBC\xAF')) {
    throw const BookOpenException(BookFailure.unsupported, '7Z');
  }
  if (has('ustar', 257)) {
    return BookContainer.tar;
  }
  throw const BookOpenException(BookFailure.unreadable);
}

/// Same limits as JellyBot: files copied to the server by hand are not checked before they get here.
const maxBookEntries = 10000;
const maxBookBytes = 4 * 1024 * 1024 * 1024;

/// Far above any real page, scans in PNG included.
const maxPageBytes = 100 * 1024 * 1024;

/// What a book may still unpack.
class UnpackBudget {
  UnpackBudget({this.book = maxBookBytes, this.page = maxPageBytes});

  int book;
  final int page;
}

/// Stops while unpacking: the size written in the archive can lie.
class _LimitedOutput extends OutputMemoryStream {
  _LimitedOutput(this.limit);

  final int limit;

  void _check(int added) {
    if (length + added > limit) {
      throw const BookOpenException(BookFailure.tooLarge);
    }
  }

  @override
  void reserve(int total) {
    if (total > limit) {
      throw const BookOpenException(BookFailure.tooLarge);
    }
    super.reserve(total);
  }

  @override
  void writeByte(int value) {
    _check(1);
    super.writeByte(value);
  }

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    _check(length ?? bytes.length);
    super.writeBytes(bytes, length: length);
  }

  @override
  void writeStream(InputStream stream) {
    _check(stream.length);
    super.writeStream(stream);
  }

  @override
  void writeBackReference(int distance, int count) {
    _check(count);
    super.writeBackReference(distance, count);
  }
}

/// The images of an archive in reading order; their content is read by [readEntry].
List<ArchiveFile> pageEntries(InputStream input, BookContainer container) {
  final archive = container == BookContainer.tar ? TarDecoder().decodeStream(input) : ZipDecoder().decodeStream(input);
  if (archive.files.isEmpty) {
    throw const BookOpenException(BookFailure.unreadable);
  }
  if (archive.files.length > maxBookEntries) {
    throw const BookOpenException(BookFailure.tooLarge);
  }
  if (archive.files.any((file) => file.name == 'META-INF/container.xml')) {
    throw const BookOpenException(BookFailure.unsupported, 'EPUB');
  }
  final entries = archive.files.where((file) => file.isFile && isPageFile(file.name)).toList()
    ..sort((a, b) => comparePageNames(a.name, b.name));
  if (entries.isEmpty) {
    throw const BookOpenException(BookFailure.empty);
  }
  return entries;
}

/// A copy, so that a page doesn't keep the whole archive in memory.
Uint8List readEntry(ArchiveFile entry, UnpackBudget budget) {
  final output = _LimitedOutput(math.min(budget.page, budget.book));
  entry.writeContent(output);
  budget.book -= output.length;
  return output.getBytes();
}

typedef PixelSize = ({int width, int height});

/// Read from the header only; null when it can't be.
PixelSize? readImageSize(Uint8List bytes) {
  final decoders = <img.Decoder>[
    img.JpegDecoder(),
    img.PngDecoder(),
    img.WebPDecoder(),
    img.GifDecoder(),
    img.BmpDecoder(),
  ];
  for (final decoder in decoders) {
    try {
      if (!decoder.isValidFile(bytes)) {
        continue;
      }
      final info = decoder.startDecode(bytes);
      if (info != null && info.width > 0 && info.height > 0) {
        return (width: info.width, height: info.height);
      }
    } catch (_) {
      // A damaged page keeps its place in the book and shows an error there.
    }
  }
  return null;
}

/// Shape given to a page that can't be read: the one of an ordinary page.
const PixelSize unknownPageSize = (width: 1000, height: 1500);
