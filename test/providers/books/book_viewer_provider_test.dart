import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/shared_provider.dart';

BookModel _book(String id, {int page = 0, bool played = false}) => BookModel(
  parentName: null,
  path: '/books/S/S $id.cbz',
  name: id,
  id: id,
  overview: const OverviewModel(),
  parentId: 'library',
  playlistId: null,
  images: null,
  childCount: 0,
  primaryRatio: null,
  userData: UserData(playbackPositionTicks: page * 10000, played: played),
  canDownload: true,
  canDelete: false,
);

Uint8List _cbz({int pages = 6, int height = 60}) {
  final archive = Archive();
  for (var i = 1; i <= pages; i++) {
    archive.add(ArchiveFile.bytes('$i.png', img.encodePng(img.Image(width: 40, height: height))));
  }
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late Directory temporary;
  late HttpServer server;
  late void Function(HttpRequest request) answer;
  late List<(String, int, bool)> sent;
  late Map<String, BookModel> current;
  late ProviderContainer container;

  setUp(() async {
    temporary = Directory.systemTemp.createTempSync('book_viewer_test');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temporary.path,
    );
    final file = _cbz();
    answer = (request) => request.response
      ..add(file)
      ..close();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) => answer(request));
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    sent = [];
    current = {};
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        serverUrlProvider.overrideWith((ref) => 'http://127.0.0.1:${server.port}'),
        currentBookProvider.overrideWithValue((book) async => current[book.id] ?? book),
        bookPositionsProvider.overrideWithValue(
          BookPositions(
            preferences: preferences,
            userId: () => 'me',
            incognito: () => false,
            send: (position) async => sent.add((position.bookId, position.ticks ~/ 10000, position.finished)),
            onServer: (_) async => (lastPlayed: null, played: false),
            onKept: () {},
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await server.close(force: true);
    temporary.deleteSync(recursive: true);
  });

  BookViewerNotifier reader() => container.read(bookViewerProvider.notifier);
  int page() => container.read(bookViewerProvider).currentPage;

  test('another book opens where the server says it stopped, and leaving at once sends nothing', () async {
    await reader().fetchBook(_book('T03'));
    reader().updatePlayback(1);
    current['T04'] = _book('T04', page: 4);
    await reader().fetchBook(_book('T04'));
    expect(page(), 4);
    reader().updatePlayback(4);
    await reader().stopPlayback();
    expect(sent, [('T03', 1, false)]);
  });

  test('a restart keeps the saved position until a page is turned', () async {
    await reader().fetchBook(_book('T04', page: 4), startPage: 0);
    expect(page(), 0);
    await reader().stopPlayback();
    expect(sent, isEmpty);
    await reader().fetchBook(_book('T04', page: 4), startPage: 0);
    reader().updatePlayback(1);
    await reader().stopPlayback();
    expect(sent, [('T04', 1, false)]);
  });

  test('a page beyond the end opens the last page and is not a finished book', () async {
    await reader().fetchBook(_book('T01', page: 9));
    expect(page(), 6);
    await reader().stopPlayback();
    expect(sent, isEmpty);

    await reader().fetchBook(_book('T01', page: 9));
    reader().updatePlayback(7);
    await reader().stopPlayback();
    expect(sent.last, ('T01', 6, true));
  });

  test('a finished book read again sends nothing', () async {
    await reader().fetchBook(_book('T01', played: true));
    reader().updatePlayback(3);
    await reader().stopPlayback();
    expect(sent, isEmpty);
  });

  for (final change in ['leaving', 'changing book']) {
    test('$change stops the download', () async {
      final started = Completer<void>();
      var over = false;
      addTearDown(() => over = true);
      final other = _cbz();
      answer = (request) async {
        if (request.uri.path.contains('T02')) {
          request.response.add(other);
          await request.response.close();
          return;
        }
        // Raw socket: the server's own response hides that the client is gone.
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.write('HTTP/1.1 200 OK\r\nContent-Length: ${1 << 30}\r\n\r\n');
        unawaited(socket.done.then((_) {}, onError: (_) {}).whenComplete(() => over = true));
        final chunk = Uint8List(1 << 16);
        started.complete();
        while (!over) {
          socket.add(chunk);
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
      };
      final opening = reader().fetchBook(_book('T01'));
      await started.future;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (change == 'leaving') {
        await reader().stopPlayback();
      } else {
        await reader().fetchBook(_book('T02'));
        expect(container.read(bookViewerProvider).book?.id, 'T02');
        expect(container.read(bookViewerProvider).pages.length, 6);
      }
      // The file never ends: only a stopped transfer lets the opening finish.
      await opening.timeout(const Duration(seconds: 5));
      for (var i = 0; i < 50 && !over; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(over, isTrue, reason: 'the connection is still open');
      expect(container.read(bookViewerProvider).error, isNull);
      expect(temporary.listSync().length, change == 'leaving' ? 0 : 1);
    });
  }

  test('lone books have their own mode, kept when a second file gives them a folder', () async {
    final webtoon = _cbz(height: 200);
    answer = (request) => request.response
      ..add(webtoon)
      ..close();
    // The folder can't be asked here: each book is alone, whatever its parent id.
    await reader().fetchBook(_book('Webby'));
    expect(container.read(currentBookReadingModeProvider), BookReadingMode.vertical);
    final manga = _cbz();
    answer = (request) => request.response
      ..add(manga)
      ..close();
    await reader().fetchBook(_book('Mono'));
    expect(container.read(currentBookReadingModeProvider), BookReadingMode.leftToRight);

    final modes = container.read(bookReadingModesProvider.notifier)..adopt('folder', ['Webby 2', 'Webby']);
    expect(container.read(bookReadingModesProvider)['folder'], BookReadingMode.vertical);
    modes
      ..choose('folder', BookReadingMode.rightToLeft)
      ..adopt('folder', ['Webby']);
    expect(container.read(bookReadingModesProvider)['folder'], BookReadingMode.rightToLeft);
  });
}
