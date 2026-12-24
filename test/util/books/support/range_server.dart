import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:image/image.dart' as img;

import 'package:fladder/util/books/book_ranges.dart';

/// One file served as Jellyfin does, or worse.
class RangeServer {
  RangeServer._(this._server, this.file);

  final HttpServer _server;
  Uint8List file;
  DateTime modified = DateTime.utc(2026, 12, 1);

  /// Answers everything with 200 and the whole file, as a proxy that drops the header.
  bool ignoresRanges = false;

  /// The gateway of a browser: closes the door on `bytes=-n`, or on every range for an older one.
  bool refusesSuffix = false;
  bool refusesRanges = false;

  /// Answers 500 to the ranges that touch these bytes, or to all of them.
  (int, int)? broken;

  /// Closes the connection after this many bytes of each answer.
  int? cutAfter;

  /// A new date in each answer, from this one on.
  int? changesFrom;

  /// Asked before each 64 kB, with where they are in the file: the test decides what comes, and when.
  Future<void> Function(int at)? gate;

  /// Before each answer, then for each 64 kB of it.
  Duration latency = Duration.zero;
  Duration pace = Duration.zero;

  /// The part each request asked for, null for the whole file.
  final List<(int, int)?> asked = [];
  int sent = 0;
  int active = 0;

  Uri get url => Uri.parse('http://127.0.0.1:${_server.port}/Items/x/Download');

  static Future<RangeServer> start(Uint8List file) async {
    final server = RangeServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0), file);
    server._server.listen(server.answer);
    return server;
  }

  Future<void> stop() => _server.close(force: true);

  Future<void> answer(HttpRequest request) async {
    final response = request.response;
    final header = request.headers.value('range');
    final match = RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(header ?? '');
    if (refusesRanges && header != null || refusesSuffix && (header?.startsWith('bytes=-') ?? false)) {
      (await request.response.detachSocket(writeHeaders: false)).destroy();
      return;
    }
    final file = this.file;
    var (from, end) = (0, file.length);
    if (match != null && match.group(1)!.isEmpty) {
      from = (file.length - int.parse(match.group(2)!)).clamp(0, file.length);
    } else if (match != null) {
      from = int.parse(match.group(1)!);
      if (match.group(2)!.isNotEmpty) {
        end = (int.parse(match.group(2)!) + 1).clamp(0, file.length);
      }
    }
    asked.add(match == null ? null : (from, end));
    if (changesFrom case final first? when asked.length > first) {
      modified = modified.add(const Duration(hours: 1));
    }
    active++;
    try {
      await Future<void>.delayed(latency);
      // The connection ends with each answer, below.
      response
        ..persistentConnection = false
        ..headers.set('last-modified', HttpDate.format(modified));
      final broken = this.broken;
      if (broken != null && from < broken.$2 && end > broken.$1) {
        response.statusCode = 500;
        await response.close();
        return;
      }
      if (match != null && from >= file.length) {
        response
          ..statusCode = 416
          ..headers.set('content-range', 'bytes */${file.length}');
        await response.close();
        return;
      }
      if (match == null || ignoresRanges) {
        (from, end) = (0, file.length);
      } else {
        response
          ..statusCode = 206
          ..headers.set('content-range', 'bytes $from-${end - 1}/${file.length}');
      }
      response
        ..contentLength = end - from
        ..bufferOutput = false;
      // Raw from here: the server's own response hides that the client is gone, and can't be cut.
      final socket = await response.detachSocket();
      var isGone = false;
      unawaited(socket.done.then((_) => isGone = true, onError: (_) => isGone = true));
      final last = cutAfter == null ? end : (from + cutAfter!).clamp(from, end);
      for (var at = from; at < last && !isGone; at += 1 << 16) {
        final until = (at + (1 << 16)).clamp(at, last);
        await gate?.call(at);
        socket.add(Uint8List.sublistView(file, at, until));
        await socket.flush();
        sent += until - at;
        if (pace > Duration.zero) {
          await Future<void>.delayed(pace);
        }
      }
      socket.destroy();
    } catch (_) {
      // Gone.
    } finally {
      active--;
    }
  }
}

/// Counts the requests the app holds open. The server can't: it learns late that an answer was read or given up.
class CountedRanges extends BookRanges {
  CountedRanges(super.url, super.headers, {super.stall});

  final Set<Completer<void>> _open = {};
  int mostOpen = 0;

  /// One given up is over at once, as it is for the line.
  int get held => _open.where((abort) => !abort.isCompleted).length;

  @override
  Future<Stream<List<int>>> open(int from, int end, Completer<void> abort) async {
    _open.add(abort);
    mostOpen = held > mostOpen ? held : mostOpen;
    try {
      final content = await super.open(from, end, abort);
      return content.transform(
        StreamTransformer.fromHandlers(
          handleDone: (sink) {
            _open.remove(abort);
            sink.close();
          },
        ),
      );
    } catch (_) {
      _open.remove(abort);
      rethrow;
    }
  }
}

/// Writes [bytes] at the [at]th byte of the index entry of the file number [rank].
Uint8List lieInIndex(Uint8List file, int rank, int at, List<int> bytes) {
  final data = ByteData.sublistView(file);
  var entry = data.getUint32(file.length - 6, Endian.little);
  for (var i = 0; i < rank; i++) {
    entry +=
        46 +
        data.getUint16(entry + 28, Endian.little) +
        data.getUint16(entry + 30, Endian.little) +
        data.getUint16(entry + 32, Endian.little);
  }
  return Uint8List.fromList(file)..setAll(entry + at, bytes);
}

List<int> uint32(int value) => [value & 255, value >> 8 & 255, value >> 16 & 255, value >> 24 & 255];

/// Never the same twice, and hard to pack: as heavy as a real page of [bytes].
Uint8List pageImage(int number, {int width = 40, int height = 60, int bytes = 0}) {
  final jpeg = img.encodeJpg(img.Image(width: width, height: height)..clear(img.ColorRgb8(number % 256, 90, 40)));
  if (bytes <= jpeg.length) {
    return jpeg;
  }
  // As comments, before the size of the image as an editor does for the first.
  final comments = BytesBuilder()..add(jpeg.sublist(0, 2));
  final rest = BytesBuilder();
  var left = bytes - jpeg.length;
  var seed = number + 1;
  while (left > 4) {
    final length = left < 60000 ? left - 4 : 60000;
    final comment = Uint8List(length + 4)..setAll(0, [0xFF, 0xFE, (length + 2) >> 8, (length + 2) & 255]);
    for (var i = 4; i < comment.length; i++) {
      seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
      comment[i] = seed >> 16 & 0x7F;
    }
    rest.add(comment);
    left -= length + 4;
  }
  // The comments go before the image data, after the header that holds the size.
  final data = _startOfScan(jpeg);
  return (comments
        ..add(jpeg.sublist(2, data))
        ..add(rest.takeBytes())
        ..add(jpeg.sublist(data)))
      .takeBytes();
}

int _startOfScan(Uint8List jpeg) {
  var at = 2;
  while (jpeg[at + 1] != 0xDA) {
    at += 2 + (jpeg[at + 2] << 8 | jpeg[at + 3]);
  }
  return at;
}

/// A CBZ as JellyBot makes them: pages stored as they are, unless [packed].
Uint8List comicFile(List<Uint8List> pages, {bool packed = false, String Function(int page)? name}) {
  final archive = Archive();
  for (final (index, page) in pages.indexed) {
    final file = ArchiveFile.bytes(name?.call(index + 1) ?? '${'${index + 1}'.padLeft(3, '0')}.jpg', page);
    archive.add(packed ? file : (file..compression = CompressionType.none));
  }
  return ZipEncoder().encodeBytes(archive);
}
