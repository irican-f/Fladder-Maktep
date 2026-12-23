import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:fladder/models/books/epub/epub_book.dart';

/// The files of an EPUB, read in memory and unpacked one at a time.
class EpubArchive {
  final Map<String, ArchiveFile> _files;
  final Map<String, String> _lowerCase;

  EpubArchive._(this._files) : _lowerCase = {for (final name in _files.keys) name.toLowerCase(): name};

  /// More than any real picture, page, or whole book of text: a small file can unpack to gigabytes.
  static const _maxFileSize = 60 * 1024 * 1024;
  static const _maxTextSize = 20 * 1024 * 1024;
  static const _maxTotalText = 80 * 1024 * 1024;
  int _textRead = 0;

  factory EpubArchive.open(Uint8List bytes) {
    try {
      final files = {
        for (final file in ZipDecoder().decodeBytes(bytes).files)
          if (file.isFile) file.name.replaceAll(r'\', '/'): file,
      };
      if (files.isNotEmpty) {
        return EpubArchive._(files);
      }
    } catch (_) {
      // Reported below, like an empty archive.
    }
    throw const EpubException(EpubProblem.broken);
  }

  Iterable<String> get names => _files.keys;

  /// Real name of a file, whatever its case.
  String? find(String path) => _files.containsKey(path) ? path : _lowerCase[path.toLowerCase()];

  /// Null when the file is missing or damaged.
  Uint8List? bytes(String path, {int maxSize = _maxFileSize}) {
    final file = _files[find(path)];
    if (file == null || file.size > maxSize) {
      return null;
    }
    try {
      final bytes = file.readBytes();
      // Callers keep what they need: don't hold a second copy here.
      file.closeSync();
      return bytes;
    } catch (_) {
      return null;
    }
  }

  String? text(String path) {
    final data = bytes(path, maxSize: _maxTextSize);
    if (data == null || _textRead + data.length > _maxTotalText) {
      return null;
    }
    _textRead += data.length;
    return decodeEpubText(data);
  }

  /// Real name of the file that [href], found in the file [from], points to. Null when it isn't in the book.
  String? resolve(String from, String href) {
    final path = href.split('#').first.trim().replaceAll(r'\', '/');
    if (path.isEmpty) {
      return null;
    }
    // A name can also hold a literal percent sign.
    for (final candidate in {decodePercent(path), path}) {
      final parts = candidate.startsWith('/') ? <String>[] : (from.split('/')..removeLast());
      for (final part in candidate.split('/')) {
        if (part == '..') {
          if (parts.isNotEmpty) {
            parts.removeLast();
          }
        } else if (part.isNotEmpty && part != '.') {
          parts.add(part);
        }
      }
      final found = find(parts.join('/'));
      if (found != null) {
        return found;
      }
    }
    return null;
  }
}

String decodePercent(String text) {
  try {
    return Uri.decodeComponent(text);
  } catch (_) {
    return text;
  }
}

final _declaredEncoding = RegExp(r'''(?:encoding|charset)\s*=\s*["']?\s*([\w-]+)''', caseSensitive: false);

/// UTF-8 unless the file says or shows otherwise.
String decodeEpubText(Uint8List bytes) {
  if (bytes.length >= 2 && (bytes[0] == 0xFF && bytes[1] == 0xFE || bytes[0] == 0xFE && bytes[1] == 0xFF)) {
    final low = bytes[0] == 0xFF ? 0 : 1;
    return String.fromCharCodes([
      for (var i = 2; i + 1 < bytes.length; i += 2) bytes[i + low] | bytes[i + 1 - low] << 8,
    ]);
  }
  final start = latin1.decode(Uint8List.sublistView(bytes, 0, bytes.length < 1024 ? bytes.length : 1024));
  final encoding = _declaredEncoding.firstMatch(start)?[1]?.toLowerCase() ?? '';
  if (encoding == 'windows-1252' || encoding == 'cp1252' || encoding.startsWith('iso-8859-1') || encoding == 'latin1') {
    try {
      // Often declared by mistake on UTF-8 files.
      return utf8.decode(bytes);
    } on FormatException {
      return String.fromCharCodes([for (final byte in bytes) _windows1252[byte] ?? byte]);
    }
  }
  return utf8.decode(bytes, allowMalformed: true);
}

/// What differs from Latin-1: quotes, dashes, œ, €.
const _windows1252 = {
  0x80: 0x20AC, 0x82: 0x201A, 0x83: 0x0192, 0x84: 0x201E, 0x85: 0x2026, 0x86: 0x2020, 0x87: 0x2021, 0x88: 0x02C6, //
  0x89: 0x2030, 0x8A: 0x0160, 0x8B: 0x2039, 0x8C: 0x0152, 0x8E: 0x017D, 0x91: 0x2018, 0x92: 0x2019, 0x93: 0x201C,
  0x94: 0x201D, 0x95: 0x2022, 0x96: 0x2013, 0x97: 0x2014, 0x98: 0x02DC, 0x99: 0x2122, 0x9A: 0x0161, 0x9B: 0x203A,
  0x9C: 0x0153, 0x9E: 0x017E, 0x9F: 0x0178,
};
