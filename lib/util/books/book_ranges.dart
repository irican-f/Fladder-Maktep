import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;

/// The file on the server is no longer the one that was opened.
class BookFileChanged implements Exception {
  const BookFileChanged();
}

/// Reads parts of one file of the server.
class BookRanges {
  BookRanges(this.url, this.headers, {this.stall = const Duration(seconds: 30)});

  final Uri url;
  final Map<String, String> headers;

  /// Longest wait for an answer, then between two pieces of it.
  final Duration stall;
  final http.Client _client = http.Client();

  /// What was asked for, and came, since the book was opened.
  int requests = 0;
  int received = 0;

  /// Null while unknown: a browser hides the size from another address.
  int? fileSize;
  String? modified;

  /// The answer to a plain request, or to one for [range], whatever it is.
  Future<http.StreamedResponse> send(Future<void> abort, {String? range}) {
    requests++;
    final request = http.AbortableRequest('GET', url, abortTrigger: abort)..headers.addAll(headers);
    if (range != null) {
      request.headers['Range'] = 'bytes=$range';
      if (!kIsWeb) {
        // Compressed on the way, the bytes would not be the ones asked for. A browser sees to it itself.
        request.headers['Accept-Encoding'] = 'identity';
      }
    }
    return _client.send(request).timeout(stall);
  }

  /// The content of [response], counted. Fails when nothing comes any more.
  Stream<List<int>> read(http.StreamedResponse response) => response.stream.timeout(stall).map((chunk) {
    received += chunk.length;
    return chunk;
  });

  /// The size of the whole file, said by a partial answer that starts where it should.
  static int? sizeIn(http.StreamedResponse response, {int? from}) {
    final match = RegExp(r'^bytes (\d+)-\d+/(\d+)$').firstMatch(response.headers['content-range'] ?? '');
    return match == null || from != null && int.parse(match.group(1)!) != from ? null : int.parse(match.group(2)!);
  }

  /// The bytes from [from] to [end], which is not included. Never takes a whole file in place of a part: [abort] then
  /// ends it.
  Future<Stream<List<int>>> open(int from, int end, Completer<void> abort) async {
    final response = await send(abort.future, range: '$from-${end - 1}');
    final said = response.headers['content-range'];
    final size = sizeIn(response, from: from);
    final isPart = response.statusCode == 206 && (said == null || size != null);
    final isSame =
        response.statusCode != 416 &&
        (size == null || fileSize == null || size == fileSize) &&
        (!isPart || response.headers['last-modified'] == modified);
    if (isPart && isSame) {
      return read(response);
    }
    if (!abort.isCompleted) {
      abort.complete();
    }
    response.stream.listen(null, onError: (_) {}).cancel().ignore();
    throw isSame ? http.ClientException('HTTP ${response.statusCode}', url) : const BookFileChanged();
  }

  /// The same, whole.
  Future<Uint8List> bytes(int from, int end, Completer<void> abort) async {
    final bytes = Uint8List(end - from);
    var at = 0;
    await for (final chunk in await open(from, end, abort)) {
      if (at + chunk.length > bytes.length) {
        break;
      }
      bytes.setAll(at, chunk);
      at += chunk.length;
    }
    if (at != bytes.length) {
      throw http.ClientException('Cut after $at of ${bytes.length} bytes', url);
    }
    return bytes;
  }

  void close() => _client.close();
}
