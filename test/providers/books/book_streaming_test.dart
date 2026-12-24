import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/metered_connection_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';

import '../../util/books/support/range_server.dart';

BookModel _book(String id, {int page = 0, int below = 0, List<String> tags = const ['Manga'], String type = 'cbz'}) =>
    BookModel(
      parentName: null,
      path: '/books/S/S $id.$type',
      name: id,
      id: id,
      overview: OverviewModel(tags: tags),
      parentId: 'library',
      playlistId: null,
      images: null,
      childCount: 0,
      primaryRatio: null,
      userData: UserData(playbackPositionTicks: page * 10000 + below),
      canDownload: true,
      canDelete: false,
    );

/// Wi-Fi, until the test says otherwise.
class _Network extends MeteredConnection {
  @override
  bool build() => false;

  void change({required bool isMobile}) => state = isMobile;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  final images = [for (var i = 1; i <= 40; i++) pageImage(i, bytes: 300000)];
  final comic = comicFile(images, name: (page) => 'Ch00${(page - 1) ~/ 10}_${'$page'.padLeft(3, '0')}.jpg');
  late Directory temporary;
  late RangeServer server;
  late ProviderContainer container;
  late List<int> sent;
  late List<bool> finished;

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('book_streaming_test');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temporary.path,
    );
    server = await RangeServer.start(comic);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    sent = [];
    finished = [];
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        serverUrlProvider.overrideWith((ref) => server.url.origin),
        localBookProvider.overrideWithValue((_) async => null),
        offlineStateProvider.overrideWithValue(false),
        meteredConnectionProvider.overrideWith(_Network.new),
        currentBookProvider.overrideWithValue((book) async => book),
        bookPositionsProvider.overrideWithValue(
          BookPositions(
            preferences: preferences,
            userId: () => 'me',
            incognito: () => false,
            send: (position) async {
              sent.add(position.ticks);
              finished.add(position.finished);
            },
            onServer: (_) async => (lastPlayed: null, played: false),
            onKept: () {},
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    await container.read(bookViewerProvider.notifier).fetchBook(null);
    container.dispose();
    await server.stop();
    temporary.deleteSync(recursive: true);
  });

  BookViewerNotifier reader() => container.read(bookViewerProvider.notifier);
  BookViewerModel state() => container.read(bookViewerProvider);

  Future<void> until(bool Function() isDone, String reason) async {
    final watch = Stopwatch()..start();
    while (!isDone()) {
      if (watch.elapsed.inSeconds > 25) {
        fail('Never: $reason');
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  /// The server sends these pages alone, and the index, until the completer is done: the test decides what comes, not the
  /// speed of the machine.
  Completer<void> sendOnly(Set<int> pages) {
    final others = Completer<void>();
    server.gate = (at) {
      final page = at ~/ 300043 + 1;
      return page >= 40 || pages.contains(page) ? Future.value() : others.future;
    };
    return others;
  }

  int there(List<BookPage> pages) => pages.where((page) => page.arrival == PageArrival.there).length;

  test('opens on the saved place before any page is there, and leaving stops everything', () async {
    var others = sendOnly({});
    await reader().fetchBook(_book('T01', page: 30, below: 5000));
    expect((state().currentPage, state().pages.length, state().loading), (30, 40, false));
    expect(reader().fractionAt(30), closeTo(0.5, 0.001));
    expect(state().pages[29].arrival, PageArrival.awaited);
    expect(state().pageChapters!.toSet(), {0, 1, 2, 3});
    final nothing = others;
    others = sendOnly({30});
    nothing.complete();
    await until(() => state().pages[29].arrival == PageArrival.there, 'the page on screen');
    expect(there(state().pages), 1);

    server
      ..gate = null
      ..pace = const Duration(milliseconds: 20);
    others.complete();
    reader().updatePlayback(5);
    await until(() => state().pages[4].arrival == PageArrival.there, 'the page turned to');
    final leaving = reader().stopPlayback();
    await until(() => server.active == 0, 'no request left');
    await leaving;
    expect(sent.last, 50000);
    final asked = server.asked.length;
    // The page is still on screen while the reader closes.
    expect(state().pages[4].arrival, PageArrival.there);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(server.asked.length, asked);
    await reader().release();
    expect(state().pages, isEmpty);
  });

  test('opening another book ends the requests of the first', () async {
    final others = sendOnly({1});
    await reader().fetchBook(_book('T01'));
    final first = state().pages;
    await until(() => there(first) == 1 && server.active > 0, 'the first page');
    final opening = reader().fetchBook(_book('T02'));
    server.gate = null;
    others.complete();
    await opening;
    await until(() => state().pages.first.arrival == PageArrival.there, 'the first page of the other');
    expect(identical(first, state().pages), isFalse);
    // Nothing came after leaving it, though the server went on.
    expect(there(first), 1);
  });

  test('a file replaced while it is read is opened again at the same page', () async {
    final others = sendOnly({3});
    await reader().fetchBook(_book('T01', page: 3));
    await until(() => state().pages[2].arrival == PageArrival.there, 'the page');
    final before = state().pages;
    server
      ..file = comicFile([...images, pageImage(41)])
      ..modified = DateTime.utc(2027);
    reader().updatePlayback(38);
    expect(before[37].arrival, PageArrival.awaited);
    await until(() => state().pages.length == 41, 'the new file');
    expect(state().currentPage, 38);
    others.complete();
    await until(() => state().pages[37].arrival == PageArrival.there, 'its page');
  });

  test('a last page that never came does not finish the book', () async {
    server.broken = (server.file.length - 400000, server.file.length - 100000);
    await reader().fetchBook(_book('T01', page: 3));
    reader().updatePlayback(40);
    await until(() => sent.isNotEmpty, 'the position');
    await reader().stopPlayback();
    expect(finished, isNot(contains(true)));
  });

  test('a file replaced: the place inside the page is kept', () async {
    // Shut until the end: the answer under way must not bring the rest of the old file.
    final others = sendOnly({1, 2, 3});
    await reader().fetchBook(_book('T01', page: 3, tags: const ['Webtoon']));
    // Then nothing more is asked for by itself.
    await until(() => state().pages.take(3).every((page) => page.arrival == PageArrival.there), 'the first pages');
    server.modified = DateTime.utc(2027);
    final before = state().pages;
    expect(before[35].arrival, PageArrival.awaited);
    // What the strip says at each move.
    reader()
      ..updatePlayback(36, scrolling: true)
      ..showing(36, 36)
      ..scrolledTo((page: 36, fraction: 0.5));
    await until(() => state().pages.isNotEmpty && !identical(state().pages, before), 'the new file');
    expect(state().currentPage, 36);
    expect(reader().fractionAt(36), closeTo(0.5, 0.001));
    others.complete();
    await until(() => state().pages[35].arrival == PageArrival.there, 'its page');
  });

  test('a file replaced before the first page shows: still the saved place', () async {
    server.changesFrom = 1;
    final opening = reader().fetchBook(_book('T01', page: 30, below: 5000, tags: const []));
    await until(() => server.asked.length > 2, 'a page');
    server.changesFrom = null;
    await opening;
    await until(() => state().pages.isNotEmpty, 'the book');
    expect(state().currentPage, 30);
    expect(reader().fractionAt(30), closeTo(0.5, 0.001));
  });

  test('a server whose dates never stay the same: an error, not a loop', () async {
    server.changesFrom = 0;
    await reader().fetchBook(_book('T01', page: 30));
    await until(() => state().error != null, 'the error');
    expect(server.asked.length, lessThan(8));
  });

  test('a book without a type: a few shapes give its mode when it opens, all of them for the next time', () async {
    BookReadingMode mode() => container.read(currentBookReadingModeProvider);
    final strip = pageImage(3, width: 20, height: 200, bytes: 20000);
    server.file = comicFile(List.filled(30, strip));
    await reader().fetchBook(_book('Webby', tags: const []));
    expect(mode(), BookReadingMode.vertical);
    // 3 strips the few asked for don't see.
    final page = pageImage(1, bytes: 20000);
    final tall = pageImage(3, width: 20, height: 600, bytes: 20000);
    server.file = comicFile([tall, tall, page, page, page, tall, ...List.filled(30, page)]);
    server.modified = DateTime.utc(2027);
    await reader().fetchBook(_book('Mixed', tags: const []));
    expect(mode(), BookReadingMode.leftToRight);
    await until(() => state().pages.every((page) => page.isSized), 'all the pages');
    expect(mode(), BookReadingMode.leftToRight, reason: 'not while it is read');
    await reader().fetchBook(_book('Mixed', tags: const []));
    expect(mode(), BookReadingMode.vertical);
    // Known now: nothing is asked for.
    expect(container.read(bookReadingModesProvider).strips, contains('Mixed'));
  });

  for (final (name, wasMobile) in [('the Wi-Fi is back', true), ('from one Wi-Fi to another', false)]) {
    test('$name: the page on screen is asked for again, once', () async {
      // Only the change of network can end a silent request: the reader itself would wait an hour.
      container
          .read(bookViewerSettingsProvider.notifier)
          .update(
            (settings) =>
                settings.copyWith(loading: const BookLoadingLimits(screenStallSeconds: 3600, stallSeconds: 3600)),
          );
      // A request to a network that is gone hangs, it doesn't fail.
      var isSilent = false;
      server.gate = (at) {
        if (at > 11000000) {
          return Future.value();
        }
        isSilent = true;
        return Completer<void>().future;
      };
      final network = container.read(meteredConnectionProvider.notifier) as _Network..change(isMobile: wasMobile);
      await reader().fetchBook(_book('T01', page: 3));
      await until(() => isSilent, 'a request');
      final page = state().pages[2];
      // When the page shows. The rest of the book is asked for right after, as it should be.
      List<int>? asked;
      page.changes!.addListener(() {
        if (page.arrival == PageArrival.there) {
          asked ??= [for (final part in server.asked) part!.$1];
        }
      });
      final [index, first] = [for (final part in server.asked) part!.$1];
      server.gate = null;
      network.change(isMobile: false);
      await until(() => asked != null, 'the page');
      expect(asked, [index, first, first]);
    });
  }

  test('another network while the app is hidden asks for nothing', () async {
    final others = sendOnly({3});
    await reader().fetchBook(_book('T01', page: 3));
    await until(() => state().pages[2].arrival == PageArrival.there, 'the page');
    // The index, page 3 and those after it, page 2, page 1: three at a time is all.
    await until(() => server.asked.length == 4, 'the others');
    reader().pauseLoading();
    final asked = server.asked.length;
    (container.read(meteredConnectionProvider.notifier) as _Network).change(isMobile: true);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(server.asked.length, asked);
    server.gate = null;
    others.complete();
    reader().resumeLoading();
    await until(() => state().pages[3].arrival == PageArrival.there, 'the next page');
  });

  test('a PDF is asked for whole at once', () async {
    server.file = Uint8List.fromList('no book at all'.codeUnits);
    await reader().fetchBook(_book('P', type: 'pdf'));
    expect(server.asked, [null]);
    expect(state().error, isNotNull);
  });

  test('a server that ignores ranges is asked once, and the book opens as before', () async {
    server.ignoresRanges = true;
    await reader().fetchBook(_book('T01', page: 7));
    expect(server.asked, hasLength(1));
    expect((state().currentPage, state().pages.length), (7, 40));
    expect(state().pages.every((page) => page.arrival == PageArrival.there), isTrue);
  });
}
