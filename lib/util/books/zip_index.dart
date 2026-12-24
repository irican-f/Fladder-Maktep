import 'dart:developer';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/page_repair.dart';

/// Bytes at the end of a file that surely hold the end record of a zip: 22, and the longest comment.
const zipTailLength = 22 + 0xFFFF;

/// Where the index of a zip is.
typedef ZipEnd = ({int entries, int offset, int length, int fileSize});

/// A file of a zip, found without its content.
class ZipEntry {
  const ZipEntry({
    required this.name,
    required this.method,
    required this.packed,
    required this.size,
    required this.start,
    required this.end,
  });

  final String name;
  final int method;

  /// Bytes in the zip, and once unpacked.
  final int packed;
  final int size;

  /// What to ask the server for: from its own header to, at most, the entry that follows. [end] is not included.
  final int start;
  final int end;

  int get length => end - start;
}

/// Reads the end record from the last bytes of a file. Null for anything but a plain zip: another format, zip64, several
/// disks, something before or after. [fileSize] is null when the server's answer hides it.
ZipEnd? findZipEnd(Uint8List tail, int? fileSize) {
  final data = ByteData.sublistView(tail);
  for (var at = tail.length - 22; at >= 0; at--) {
    if (data.getUint32(at, Endian.little) != 0x06054b50 ||
        at + 22 + data.getUint16(at + 20, Endian.little) != tail.length) {
      continue;
    }
    final entries = data.getUint16(at + 10, Endian.little);
    final length = data.getUint32(at + 12, Endian.little);
    final offset = data.getUint32(at + 16, Endian.little);
    // The record follows the index, so its place says how long the file is.
    final size = offset + length + tail.length - at;
    final isPlain =
        data.getUint32(at + 4, Endian.little) == 0 &&
        data.getUint16(at + 8, Endian.little) == entries &&
        entries != 0xFFFF &&
        length != 0xFFFFFFFF &&
        offset != 0xFFFFFFFF &&
        length >= entries * 46 &&
        size >= tail.length &&
        size == (fileSize ?? size);
    return isPlain ? (entries: entries, offset: offset, length: length, fileSize: size) : null;
  }
  return null;
}

/// The images of the zip whose index is [index], in reading order: the same as when the whole file is read, since the
/// saved position is a rank. Null when something in it is unusual: the whole file is then read. Throws for a book that
/// could not be opened either way.
List<ZipEntry>? readZipIndex(Uint8List index, ZipEnd end) {
  if (end.entries > maxBookEntries) {
    throw const BookOpenException(BookFailure.tooLarge);
  }
  final input = InputMemoryStream(index);
  final headers = <(ZipFileHeader, int)>[];
  try {
    for (var i = 0; i < end.entries; i++) {
      if (input.length < 46 || input.readUint32() != ZipFileHeader.signature) {
        return null;
      }
      final at = input.position - 4;
      final header = ZipFileHeader()..read(input, verify: true);
      headers.add((header, ByteData.sublistView(index).getUint16(at + 28, Endian.little)));
    }
  } catch (_) {
    return null;
  }

  final starts = [for (final (header, _) in headers) header.localHeaderOffset]..sort();
  final following = {
    for (final (rank, start) in starts.indexed) start: rank + 1 < starts.length ? starts[rank + 1] : end.offset,
  };
  final files = <String, ZipEntry>{};
  for (final (header, nameLength) in headers) {
    final next = following[header.localHeaderOffset]!;
    final least = header.localHeaderOffset + 30 + nameLength + header.compressedSize;
    final fileType = header.versionMadeBy >> 8 == 3 ? header.externalFileAttributes >> 16 & 0xF000 : 0;
    final isEncrypted = header.generalPurposeBitFlag & 0x41 != 0;
    final isStored = header.compressionMethod == 0;
    if (isEncrypted ||
        !isStored && header.compressionMethod != 8 ||
        isStored && header.compressedSize != header.uncompressedSize ||
        header.diskNumberStart != 0 ||
        // Outside the file, or over the entry that follows.
        least > next ||
        // A link.
        fileType == 0xA000) {
      return null;
    }
    final name = header.filename;
    final isFolder =
        name.endsWith('/') ||
        name.endsWith(r'\') ||
        fileType == 0x4000 ||
        header.versionMadeBy >> 8 == 0 && header.externalFileAttributes & 0x10 != 0;
    if (!isFolder) {
      // The last of two files with one name wins, as when the whole file is read.
      files[name] = ZipEntry(
        name: name,
        method: header.compressionMethod,
        packed: header.compressedSize,
        size: header.uncompressedSize,
        start: header.localHeaderOffset,
        // Its own header can hold more than the index says, but not without limit.
        end: math.min(next, least + 0xFFFF),
      );
    }
  }
  final pages = pagesInOrder(files.values, (entry) => entry.name);
  final total = pages.fold(0, (sum, entry) => sum + entry.size);
  if (total > maxBookBytes || pages.any((entry) => math.max(entry.packed, entry.size) > maxPageBytes)) {
    throw const BookOpenException(BookFailure.tooLarge);
  }
  return pages;
}

/// The packed bytes of [entry] inside [bytes], what the server sent from [ZipEntry.start]. Null when no such entry starts
/// there. Its name there is not looked at: some tools write another one than in the index.
Uint8List? packedBytes(Uint8List bytes, ZipEntry entry) {
  if (bytes.length < 30) {
    return null;
  }
  final data = ByteData.sublistView(bytes);
  final from = 30 + data.getUint16(26, Endian.little) + data.getUint16(28, Endian.little);
  final isSame =
      data.getUint32(0, Endian.little) == 0x04034b50 &&
      data.getUint16(8, Endian.little) == entry.method &&
      from + entry.packed <= bytes.length;
  return isSame ? Uint8List.sublistView(bytes, from, from + entry.packed) : null;
}

/// What can be unpacked of the first bytes of [entry], to read the size of an image.
Uint8List unpackStart(Uint8List bytes, ZipEntry entry) {
  final data = ByteData.sublistView(bytes);
  final from = 30 + data.getUint16(26, Endian.little) + data.getUint16(28, Endian.little);
  final packed = Uint8List.sublistView(bytes, from, math.min(bytes.length, from + entry.packed));
  return entry.method == 0 ? packed : unpackDeflated(packed, maxPageBytes);
}

/// The content of a page is damaged beyond showing any of it, unlike an error of the device.
class BadPageException implements Exception {
  const BadPageException();
}

/// Unpacks and checks a page; [length] is what came out. Fails with [BadPageException] alone.
({CheckedPage page, int length}) unpackAndCheck(Uint8List packed, int method, int limit) {
  try {
    final bytes = unpackPage(packed, method, limit);
    return (page: checkPage(bytes), length: bytes.length);
  } catch (e) {
    log('Unable to unpack a page: $e');
    throw const BadPageException();
  }
}

/// A page out of its zip, no longer than [limit] whatever the zip says.
Uint8List unpackPage(Uint8List packed, int method, int limit) => method == 0
    // A copy: what came with it can go.
    ? Uint8List.fromList(packed)
    : unpackDeflated(packed, limit);
