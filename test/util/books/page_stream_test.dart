import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_file_io.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/page_stream.dart';
import 'package:fladder/util/books/zip_index.dart';

import 'support/range_server.dart';

/// Memory with a limited room, as in a browser.
class _Memory implements PageStore {
  _Memory([this.room]);

  @override
  final int? room;
  final Map<int, int> held = {};
  int most = 0;
  bool isFull = false;

  /// Errors of the device to come: an antivirus, a cache emptied by the system.
  int errors = 0;

  @override
  Map<int, ArchivePage> get kept => const {};

  @override
  bool isLost(ArchivePage content) => false;

  @override
  Future<({ArchivePage content, int length})> put(int page, Uint8List packed, int method, int limit) async {
    if (errors > 0) {
      errors--;
      throw const FileSystemException('Refused');
    }
    if (isFull) {
      throw const BookOpenException(BookFailure.noSpace);
    }
    final (page: checked, :length) = unpackAndCheck(packed, method, limit);
    held[page] = checked.bytes.length;
    final sum = held.values.fold(0, (sum, bytes) => sum + bytes);
    most = sum > most ? sum : most;
    return (content: _Page(checked.size, checked.damage), length: length);
  }

  @override
  void drop(int page, ArchivePage content) => held.remove(page);

  @override
  Future<void> dispose() async => held.clear();
}

class _Page extends ArchivePage {
  _Page(PixelSize size, PageDamage damage)
    : super(width: size.width.toDouble(), height: size.height.toDouble(), damage: damage);

  @override
  ImageProvider get source => throw UnimplementedError();

  @override
  ImageProvider strip(int tile) => throw UnimplementedError();
}

const _mega = 1024 * 1024;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  // 60 pages of 300 kB: 18 MB.
  final images = [for (var i = 1; i <= 60; i++) pageImage(i, bytes: 300000)];
  final comic = comicFile(images);
  late RangeServer server;
  late Directory temporary;
  PageStream? stream;
  late CountedRanges ranges;
  var changed = 0;

  /// The pages as they came.
  final order = <int>[];

  /// The server sends nothing from [page] on, before [to], until told otherwise.
  Completer<void> holdFrom(int page, {int to = 100}) {
    final held = Completer<void>();
    server.gate = (at) => at >= (page - 1) * 301000 && at < (to - 1) * 300000 ? held.future : Future.value();
    return held;
  }

  setUp(() async {
    server = await RangeServer.start(comic);
    temporary = Directory.systemTemp.createTempSync('page_stream_test');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temporary.path,
    );
    changed = 0;
    stream = null;
  });

  tearDown(() async {
    await stream?.dispose();
    await server.stop();
    temporary.deleteSync(recursive: true);
  });

  Future<PageStream?> open({
    BookLoadingLimits limits = const BookLoadingLimits(groupMb: 2),
    PageStore? store,
    Duration stall = const Duration(seconds: 30),
    bool Function()? isMetered,
    bool isBrowser = false,
  }) async {
    ranges = CountedRanges(server.url, const {}, stall: stall);
    final opened = await openStreamed(
      ranges,
      abort: Completer(),
      limits: limits,
      store: () async => store ?? await openPageStore('item ${ranges.fileSize} ${ranges.modified}', limits),
      onChanged: () => changed++,
      isMetered: isMetered,
      isBrowser: isBrowser,
    );
    stream = opened.source?.stream;
    order.clear();
    for (final (rank, page) in [...?stream?.pages].indexed) {
      page.addListener(() {
        if (page.arrival == PageArrival.there && !order.contains(rank + 1)) {
          order.add(rank + 1);
        }
      });
    }
    return stream;
  }

  Future<void> until(bool Function() isDone, {String? reason, int seconds = 60}) async {
    final watch = Stopwatch()..start();
    while (!isDone()) {
      if (watch.elapsed.inSeconds >= seconds) {
        fail('Not after $seconds s: $reason');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  bool isThere(int page) => stream!.pages[page - 1].arrival == PageArrival.there;
  int there() => stream!.pages.where((page) => page.arrival == PageArrival.there).length;
  Uint8List file(int page) => File(((stream!.pages[page - 1].source) as FileImage).file.path).readAsBytesSync();

  test('one request opens the book; the page asked for comes first, wherever it is, then all of it', () async {
    await open();
    expect(server.asked, hasLength(1));
    expect(stream!.pages, hasLength(60));
    // When the page shows, not when the test looks.
    (int, int)? spent;
    stream!.pages[43].addListener(() => spent ??= (server.asked.length, ranges.received));
    stream!.focus(43);
    await until(() => there() == 60);
    expect(order.first, 44);
    expect(server.asked[1]!.$1, greaterThan(43 * 300000));
    expect(spent!.$1, 2);
    expect(spent!.$2, lessThan(_mega));
    for (final page in [1, 43, 44, 60]) {
      expect(file(page), images[page - 1], reason: '$page');
    }
    expect((stream!.pages[43].width, stream!.pages[43].height), (40, 60));
    expect(ranges.mostOpen, lessThanOrEqualTo(3));
    // 18 MB by 2 MB: the pages are not asked for one by one.
    expect(server.asked.length, lessThan(14));
    // Each byte came once.
    expect(ranges.received, lessThan(comic.length + zipTailLength + 1000));
  });

  test('without the rest of the book, only the pages around come', () async {
    await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never));
    stream!.focus(20);
    await until(() => there() == 6);
    expect(order.first, 21);
    expect(order.toSet(), {20, 21, 22, 23, 24, 25});
    final asked = server.asked.length;
    stream!.focus(21);
    await until(() => isThere(26));
    // One request, for one page: nothing else was missing.
    expect(server.asked.length, asked + 1);
    expect(there(), 7);
  });

  test('all the pages on screen come, whatever is set', () async {
    await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never, ahead: 0));
    stream!.focus(20, last: 23);
    await until(() => there() == 5);
    expect(order.toSet(), {20, 21, 22, 23, 24});
    // Pages that got smaller: more of them on screen, at the same place.
    stream!.focus(20, last: 25);
    await until(() => there() == 7);
    expect(isThere(26), isTrue);
  });

  test('on mobile data the rest of the book waits, and stops when the Wi-Fi goes', () async {
    await open(isMetered: () => true);
    stream!.focus(0);
    await until(() => there() == 5);
    await until(() => ranges.held == 0);
    expect(order.toSet(), {1, 2, 3, 4, 5});
    final held = holdFrom(12);
    stream!.isMetered = false;
    await until(() => there() == 11);
    expect(ranges.held, greaterThan(0));
    stream!.isMetered = true;
    expect(ranges.held, 0);
    held.complete();
    final asked = server.asked.length;
    stream!.isMetered = false;
    await until(() => there() == 60);
    expect(server.asked.length, greaterThan(asked));
  });

  test('a jump puts its page first and drops what is under way', () async {
    await open();
    holdFrom(10, to: 40);
    stream!.focus(0);
    await until(() => there() == 9 && ranges.held == 3 && server.asked.length == ranges.requests);
    final (asked, before) = (server.asked.length, order.length);
    stream!.focus(50);
    await until(() => isThere(51));
    expect(server.asked[asked]!.$1, inInclusiveRange(50 * 300000, 51 * 302000));
    expect(order[before], 51);
    expect(ranges.mostOpen, 3);
  });

  test('going through pages fast does not ask for each of them', () async {
    await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never));
    for (var page = 0; page < 60; page += 6) {
      stream!.focus(page);
    }
    stream!.focus(59);
    await until(() => there() == 2);
    // The index, the page where it ends, the one before.
    expect(server.asked, hasLength(3));
    expect(order, [60, 59]);
  });

  test('leaving ends every request at once and deletes the files', () async {
    server.pace = const Duration(milliseconds: 20);
    await open(limits: const BookLoadingLimits(groupMb: 2, cacheMb: 0));
    final held = holdFrom(4);
    stream!.focus(0);
    await until(() => isThere(1) && server.active > 1);
    stream!.stop();
    expect(ranges.held, 0);
    held.complete();
    // The server sees them go: it would take seconds to send the rest.
    await until(() => server.active == 0);
    expect(server.sent, lessThan(comic.length ~/ 2));
    final asked = server.asked.length;
    // Still on screen.
    expect(isThere(1), isTrue);
    expect(file(1), images[0]);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.asked.length, asked);
    await stream!.dispose();
    expect(temporary.listSync(), isEmpty);
  });

  test('a server without ranges: its one answer is the book, asked for once', () async {
    server.ignoresRanges = true;
    ranges = CountedRanges(server.url, const {});
    final opened = await openStreamed(
      ranges,
      abort: Completer(),
      limits: const BookLoadingLimits(),
      store: () async => _Memory(),
    );
    expect(opened.source, isNull);
    final whole = BytesBuilder();
    await ranges.read(opened.started!).forEach(whole.add);
    expect(whole.takeBytes(), comic);
    expect(server.asked, hasLength(1));
    ranges.close();
  });

  test('in a browser, a gateway that refuses `bytes=-n` does not close the book', () async {
    server.refusesSuffix = true;
    await expectLater(open(), throwsA(isA<http.ClientException>()));
    ranges.close();
    await open(isBrowser: true);
    expect(stream!.pages, hasLength(60));
    expect(server.asked.last, (comic.length - zipTailLength, comic.length));
    stream!.focus(43);
    await until(() => isThere(44));
    // The answer that says the size is dropped as it starts.
    expect(server.sent, lessThan(comic.length));
  });

  test('a browser that lets no range out reads the whole book', () async {
    server.refusesRanges = true;
    expect(await open(isBrowser: true), isNull);
    expect(server.asked, isEmpty);
    ranges.close();
  });

  test('another format, or an index that lies, is read whole', () async {
    for (final bytes in [
      Uint8List(200000),
      Uint8List.fromList(comic)..setAll(comic.length - 6, [9, 9, 9]),
    ]) {
      server.file = bytes;
      expect(await open(), isNull);
      ranges.close();
    }
  });

  test('ranges that stop in the middle never bring the whole file', () async {
    await open(limits: const BookLoadingLimits(retries: 0));
    server
      ..ignoresRanges = true
      ..pace = const Duration(milliseconds: 10);
    stream!.focus(0);
    await until(() => stream!.pages[0].arrival == PageArrival.failed);
    expect(ranges.received, lessThan(zipTailLength + 1000));
    await until(() => server.active == 0);
    server.ignoresRanges = false;
    stream!.pages[0].retry();
    expect(stream!.pages[0].arrival, PageArrival.awaited);
    await until(() => isThere(1));
  });

  test('the page on screen does not wait long for a silent answer', () async {
    // Only the short wait can end it.
    await open(stall: const Duration(hours: 1), limits: const BookLoadingLimits(screenStallSeconds: 1));
    var isSilent = false;
    server.gate = (_) {
      isSilent = true;
      return Completer<void>().future;
    };
    stream!.focus(0);
    // Opened only once the answer is held there: before, it would just go on.
    await until(() => isSilent);
    server.gate = null;
    await until(() => isThere(1));
    expect(server.asked[2]!.$1, server.asked[1]!.$1);
  });

  test('a server that is only slow still gives the page', () async {
    await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never, ahead: 0, screenStallSeconds: 1));
    server.latency = const Duration(milliseconds: 2500);
    stream!.focus(0);
    await until(() => isThere(1));
    // The index, the page, and the page once more: not again and again.
    expect(server.asked, hasLength(3));
  });

  /// Nothing comes any more: the request goes to a network that is gone. Done once the server holds an answer.
  Future<void> goSilent() async {
    var isSilent = false;
    server.gate = (_) {
      isSilent = true;
      return Completer<void>().future;
    };
    stream!.focus(0);
    await until(() => isSilent);
  }

  test('the network is back: a request that hangs is not waited for', () async {
    // Nothing else can end it.
    await open(stall: const Duration(hours: 1), limits: const BookLoadingLimits(screenStallSeconds: 3600));
    await goSilent();
    server.gate = null;
    stream!.retry();
    await until(() => isThere(1));
    expect(server.asked[2]!.$1, server.asked[1]!.$1);
  });

  test('the network is back: an answer that still comes, however slowly, goes on', () async {
    await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never, ahead: 0, deadAfterChangeSeconds: 2));
    // 5 pieces: longer in all than what is allowed between two of them.
    server.pace = const Duration(milliseconds: 700);
    stream!.focus(0);
    await until(() => server.sent > zipTailLength);
    stream!.retry();
    await until(() => isThere(1));
    expect(server.asked, hasLength(2));
  });

  test('a page that stays silent says so, then comes by itself; one try at a time', () async {
    await open(stall: const Duration(hours: 1), limits: const BookLoadingLimits(screenStallSeconds: 1));
    await goSilent();
    await until(() => stream!.pages[0].arrival == PageArrival.failed);
    // Not a word on the pages nobody looks at.
    expect(stream!.pages[30].arrival, PageArrival.awaited);
    expect(ranges.mostOpen, 1);
    expect(server.asked.length, lessThanOrEqualTo(4));
    server.gate = null;
    await until(() => isThere(1));
  });

  test('from its first byte, a page that was silent is on its way again', () async {
    await open(stall: const Duration(hours: 1), limits: const BookLoadingLimits(screenStallSeconds: 1));
    final (first, rest) = (Completer<void>(), Completer<void>());
    server.gate = (at) => at == 0 ? first.future : rest.future;
    stream!.focus(0);
    await until(() => stream!.pages[0].arrival == PageArrival.failed);
    // As the reader hears it: a state can be too short to be seen from here.
    final said = <PageArrival>[];
    stream!.pages[0].addListener(() => said.add(stream!.pages[0].arrival));
    // The first piece of the page, and no more.
    first.complete();
    await until(() => said.isNotEmpty);
    expect(said.first, PageArrival.awaited);
    // Silent again: said again.
    await until(() => said.contains(PageArrival.failed));
    rest.complete();
    await until(() => isThere(1));
  });

  test('nothing is asked for while the app is hidden', () async {
    await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never, ahead: 0));
    stream!.focus(0);
    await until(() => isThere(1) && ranges.held == 0);
    final asked = server.asked.length;
    stream!
      ..pause()
      ..focus(30);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(server.asked.length, asked);
    // Another network, or the server back: still hidden.
    stream!
      ..isMetered = true
      ..retry();
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(server.asked.length, asked);
    stream!.resume();
    await until(() => isThere(31));
  });

  test('answers cut in the middle: what came is kept, the rest comes back by itself', () async {
    server.cutAfter = 700000;
    await open();
    stream!.focus(9);
    await until(() => isThere(10) && isThere(11));
    server.cutAfter = null;
    await until(() => there() == 60);
    expect(file(12), images[11]);
  });

  test('no network: said after a few tries, the pages there stay, and all of it comes back', () async {
    await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never, retries: 1, lastRetrySeconds: 1));
    stream!.focus(0);
    await until(() => isThere(5));
    server.broken = (0, comic.length);
    var told = 0;
    stream!.pages[30].addListener(() => told++);
    stream!.focus(30);
    await until(() => stream!.pages[30].arrival == PageArrival.failed);
    expect(told, greaterThan(0));
    expect(isThere(5), isTrue);
    // Not a storm.
    expect(server.asked.length, lessThan(10));
    server.broken = null;
    await until(() => isThere(31), reason: 'it comes back without a press');
  });

  test('one page that fails does not hold the others', () async {
    await open(limits: const BookLoadingLimits(groupMb: 0, retries: 1, lastRetrySeconds: 1));
    final bad = stream!.pages[2].entry;
    server.broken = (bad.start, bad.end);
    stream!.focus(0);
    await until(() => there() == 59);
    await until(() => stream!.pages[2].arrival == PageArrival.failed);
    server.broken = null;
    stream!.pages[2].retry();
    await until(() => isThere(3));
  });

  test('a file replaced meanwhile is told once and never mixed', () async {
    for (final replace in [
      () => server.modified = DateTime.utc(2026, 12, 2),
      () => server.file = comicFile(images.reversed.toList()..removeLast()),
    ]) {
      changed = 0;
      await open(limits: const BookLoadingLimits(wholeBook: WholeBook.never));
      stream!.focus(0);
      await until(() => isThere(5));
      replace();
      stream!.focus(40);
      await until(() => changed > 0);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(changed, 1);
      expect(isThere(41), isFalse);
      expect(file(5), images[4]);
      await stream!.dispose();
    }
  });

  test('an error of the device is not a damaged page', () async {
    final memory = _Memory()..errors = 1;
    await open(store: memory);
    stream!.focus(0);
    await until(() => there() == 60);
    expect(stream!.pages.where((page) => page.damage != PageDamage.none), isEmpty);
  });

  test('a page longer than the index says is not unpacked', () async {
    server.file = lieInIndex(comicFile(images, packed: true), 2, 24, uint32(1000));
    await open();
    stream!.focus(0);
    await until(() => there() == 60);
    expect(stream!.pages[2].damage, PageDamage.unreadable);
    expect(stream!.pages[3].damage, PageDamage.none);
  });

  test('the shapes asked for do not hold the book', () async {
    await open();
    server.gate = (_) => Completer<void>().future;
    var isOver = false;
    unawaited(stream!.look().then((_) => isOver = true));
    await until(() => isOver);
  });

  test('a page whose bytes are not the ones of the index is unreadable, alone', () async {
    final index = findZipEnd(comic, comic.length)!;
    final entries = readZipIndex(Uint8List.sublistView(comic, index.offset, index.offset + index.length), index)!;
    // Page 3 doesn't start there, and page 4 has another name than in the index, which is no damage.
    server.file = Uint8List.fromList(comic)
      ..setAll(entries[2].start, [0, 0])
      ..setAll(entries[3].start + 30, [65, 65]);
    // And page 5 is cut.
    final page5 = entries[4].start + 30 + entries[4].name.length;
    server.file.fillRange(page5 + 200000, entries[4].end, 0);
    await open();
    stream!.focus(0);
    await until(() => there() == 60);
    expect(stream!.pages[2].damage, PageDamage.unreadable);
    expect(stream!.pages[4].damage, isNot(PageDamage.none));
    expect(stream!.pages[3].damage, PageDamage.none);
  });

  test('limited memory: never more than its room, and pages far away come again', () async {
    final memory = _Memory(4 * _mega);
    await open(store: memory);
    for (final page in [0, 20, 40, 59]) {
      stream!.focus(page);
      await until(() => isThere(page + 1));
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
    // What is on its way when room is made: a page for each request.
    expect(memory.most, lessThan(4 * _mega + 3 * 300000));
    expect(memory.held.length, lessThan(15));
    expect(isThere(1), isFalse);
    // Its size stays known.
    expect(stream!.pages[0].isSized, isTrue);
    stream!.focus(0);
    await until(() => isThere(1));
    // Nothing is loaded and dropped in turn.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final asked = server.asked.length;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(server.asked.length, asked);
  });

  test('a full device makes room with the pages far away', () async {
    final memory = _Memory();
    await open(store: memory, limits: const BookLoadingLimits(groupMb: 1, lastRetrySeconds: 1));
    stream!.focus(0);
    await until(() => memory.held.length > 20);
    memory.isFull = true;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    memory.isFull = false;
    final before = memory.held.length;
    stream!.focus(55);
    await until(() => isThere(56));
    expect(memory.held.length, lessThanOrEqualTo(before + 1));
  });

  test('the usual shape stands for the pages to come, and a few heads tell a webtoon', () async {
    server.file = comicFile([
      pageImage(0),
      for (var i = 1; i < 40; i++) pageImage(i, width: 20, height: 200, bytes: 100000),
    ], packed: true);
    await open();
    expect(stream!.pages[5].aspect, 1.5);
    final shapes = await stream!.look();
    expect(looksVertical(shapes), isTrue);
    expect(server.asked, hasLength(1 + 8));
    expect(stream!.pages[6].isSized, isFalse);
    expect(stream!.pages[6].aspect, 10);
    expect(there(), 0);
  });

  test('opened again: the pages of the last time are there, not those of another file', () async {
    final cut = Uint8List.sublistView(images[1], 0, images[1].length - 60);
    server.file = comicFile([images[0], cut, ...images.sublist(2, 10)]);
    await open();
    stream!.focus(0);
    await until(() => there() == 10);
    final damage = stream!.pages[1].damage;
    expect(damage, isNot(PageDamage.none));
    await stream!.dispose();
    server.asked.clear();

    await open();
    expect(there(), 10);
    expect(stream!.pages[1].damage, damage);
    expect(file(3), images[2]);
    stream!.focus(5);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(server.asked, hasLength(1));
    await stream!.dispose();

    server.modified = DateTime.utc(2027);
    await open();
    expect(there(), 0);
    await stream!.dispose();
    await trimPageCache(0);
    expect(Directory('${temporary.path}/fladder_pages').listSync(), isEmpty);
  });

  test('the kept books stay under the limit: the ones read last', () async {
    const limits = BookLoadingLimits(cacheMb: 25);
    for (final day in [1, 2, 3]) {
      server.modified = DateTime.utc(2026, 11, day);
      await open(limits: limits);
      stream!.focus(0);
      await until(() => there() == 60);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await stream!.dispose();
      expect(Directory('${temporary.path}/fladder_pages').listSync(), hasLength(1));
    }
    server.asked.clear();
    await open(limits: limits);
    expect(there(), 60);
  });
}
