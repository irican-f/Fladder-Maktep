import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/book_file_io.dart';
import 'package:fladder/util/books/page_stream.dart';

import '../util/books/support/range_server.dart';

/// What a user waits for, and what the server is asked, to open a tome: 150 pages of 400 kB on a line of 100 ms.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  const mega = 1024 * 1024;
  final comic = comicFile([for (var i = 1; i <= 150; i++) pageImage(i, bytes: 400000)]);
  late RangeServer server;
  late Directory temporary;

  setUp(() async {
    server = await RangeServer.start(comic);
    server.latency = const Duration(milliseconds: 100);
    temporary = Directory.systemTemp.createTempSync('book_budget');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temporary.path,
    );
  });

  tearDown(() async {
    await server.stop();
    temporary.deleteSync(recursive: true);
  });

  Future<(PageStream, CountedRanges)> open(BookLoadingLimits limits) async {
    final ranges = CountedRanges(server.url, const {});
    final opened = await openStreamed(
      ranges,
      abort: Completer(),
      limits: limits,
      store: () => openPageStore('${ranges.fileSize}', limits),
    );
    return (opened.source!.stream!, ranges);
  }

  Future<void> comes(BookPage page) async {
    while (page.arrival != PageArrival.there) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  test('the first page: two round trips and its own bytes, at page 1 as at page 44', () async {
    server.pace = const Duration(milliseconds: 1);
    for (final page in [1, 44]) {
      final watch = Stopwatch()..start();
      final (stream, ranges) = await open(const BookLoadingLimits(cacheMb: 0));
      // When the page shows: the others are asked for right after.
      (int, int)? spent;
      stream.pages[page - 1].addListener(() => spent ??= (ranges.requests, ranges.received));
      stream.focus(page - 1);
      await comes(stream.pages[page - 1]);
      final time = watch.elapsedMilliseconds;
      await stream.dispose();
      final (requests, received) = spent!;
      print('BUDGET book page $page: $requests requests, ${received ~/ 1024} kB, $time ms');
      expect(requests, 2);
      expect(received, lessThan(mega));
    }
    // The whole file, as before.
    final watch = Stopwatch()..start();
    final client = http.Client();
    final source = await openBookFile(
      (await client.send(http.Request('GET', server.url))).stream,
      isCancelled: () => false,
    );
    print('BUDGET whole book: ${comic.length ~/ 1024} kB, ${watch.elapsedMilliseconds} ms');
    client.close();
    await source.dispose();
  });

  test('the whole tome: a handful of requests, each byte once', () async {
    final (stream, ranges) = await open(const BookLoadingLimits(cacheMb: 0));
    stream.focus(43);
    await Future.wait(stream.pages.map(comes));
    print('BUDGET whole tome: ${ranges.requests} requests, ${ranges.received ~/ 1024} of ${comic.length ~/ 1024} kB');
    // One of 57 MB.
    expect(ranges.requests, lessThanOrEqualTo(8));
    expect(ranges.received, lessThan(comic.length + 70000));
    expect(ranges.mostOpen, lessThanOrEqualTo(3));
    await stream.dispose();
  });
}
