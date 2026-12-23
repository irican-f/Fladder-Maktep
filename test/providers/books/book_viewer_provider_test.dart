import 'dart:async';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/util/books/book_file_io.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/util/books/book_source.dart';

BookModel _book(
  String id, {
  int page = 0,
  int below = 0,
  bool played = false,
  List<String> tags = const [],
  bool canDownload = true,
}) => BookModel(
  parentName: null,
  path: '/books/S/S $id.cbz',
  name: id,
  id: id,
  overview: OverviewModel(tags: tags),
  parentId: 'library',
  playlistId: null,
  images: null,
  childCount: 0,
  primaryRatio: null,
  userData: UserData(playbackPositionTicks: page * 10000 + below, played: played),
  canDownload: canDownload,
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
  late List<int> ticks;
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
    ticks = [];
    current = {};
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        serverUrlProvider.overrideWith((ref) => 'http://127.0.0.1:${server.port}'),
        localBookProvider.overrideWithValue((_) async => null),
        offlineStateProvider.overrideWithValue(false),
        currentBookProvider.overrideWithValue((book) async => current[book.id] ?? book),
        bookPositionsProvider.overrideWithValue(
          BookPositions(
            preferences: preferences,
            userId: () => 'me',
            incognito: () => false,
            send: (position) async {
              sent.add((position.bookId, position.ticks ~/ 10000, position.finished));
              ticks.add(position.ticks);
            },
            onServer: (_) async => (lastPlayed: null, played: false),
            onKept: () {},
          ),
        ),
      ],
    );
  });

  tearDown(() async {
    // Closes the open book, whose files are held; an aborted one goes a little later.
    await container.read(bookViewerProvider.notifier).fetchBook(null);
    for (var i = 0; i < 40 && temporary.listSync().any((e) => e.path.contains('fladder_book_${pid}_')); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    container.dispose();
    await server.close(force: true);
    temporary.deleteSync(recursive: true);
  });

  BookViewerNotifier reader() => container.read(bookViewerProvider.notifier);
  int page() => container.read(bookViewerProvider).currentPage;

  test('another book opens where the server says it stopped, and leaving at once sends nothing', () async {
    await reader().fetchBook(_book('T03'));
    reader().updatePlayback(2);
    current['T04'] = _book('T04', page: 4);
    await reader().fetchBook(_book('T04'));
    expect(page(), 4);
    reader().updatePlayback(4);
    await reader().stopPlayback();
    expect(sent, [('T03', 2, false)]);
  });

  test('a restart keeps the saved position until a page is turned', () async {
    await reader().fetchBook(_book('T04', page: 4), startPage: 0);
    expect(page(), 1);
    await reader().stopPlayback();
    expect(sent, isEmpty);
    await reader().fetchBook(_book('T04', page: 4), startPage: 0);
    reader().updatePlayback(2);
    await reader().stopPlayback();
    expect(sent, [('T04', 2, false)]);
  });

  test('a new book opens on its first page; the start page is before it', () async {
    await reader().fetchBook(_book('T01'));
    expect(page(), 1);
    reader().updatePlayback(0);
    expect(page(), 0);
    await reader().stopPlayback();
    expect(sent, [('T01', 0, false)]);
  });

  test('the place inside a page is in the part of the ticks that older versions drop', () async {
    await reader().fetchBook(_book('W1', page: 3, below: 5000, tags: ['Webtoon']));
    expect(page(), 3);
    expect(reader().fractionAt(3), closeTo(0.5, 0.001));
    expect(reader().fractionAt(4), 0);
    await reader().stopPlayback();
    expect(ticks, isEmpty);

    await reader().fetchBook(_book('W1', page: 3, below: 5000, tags: ['Webtoon']));
    reader().scrolledTo((page: 3, fraction: 1));
    await reader().stopPlayback();
    expect(ticks, [39999]);
    expect(ticks.last ~/ 10000, 3);

    // Page by page, the page alone.
    await reader().fetchBook(_book('W1', page: 3, below: 5000));
    reader().updatePlayback(4);
    await reader().stopPlayback();
    expect(ticks.last, 40000);
  });

  test('the type of the series gives its first mode, a choice wins and stays in its series', () async {
    BookReadingMode mode() => container.read(currentBookReadingModeProvider);
    for (final (tag, expected) in [
      ('Manga', BookReadingMode.rightToLeft),
      ('Webtoon', BookReadingMode.vertical),
      ('BD', BookReadingMode.leftToRight),
    ]) {
      await reader().fetchBook(_book(tag, tags: ['x', tag]));
      expect(mode(), expected, reason: tag);
    }
    container.read(bookReadingModesProvider.notifier).choose('BD', BookReadingMode.rightToLeft);
    expect(mode(), BookReadingMode.rightToLeft);
    await reader().fetchBook(_book('Another BD', tags: ['BD']));
    expect(mode(), BookReadingMode.leftToRight);
    await reader().fetchBook(_book('No type'));
    expect(mode(), BookReadingMode.leftToRight);
    await reader().fetchBook(_book('BD', tags: ['BD']));
    expect(mode(), BookReadingMode.rightToLeft);
  });

  test('a type changed while reading applies to the open book, unless its series has a choice', () async {
    BookReadingMode mode() => container.read(currentBookReadingModeProvider);
    final modes = container.read(bookReadingModesProvider.notifier);
    await reader().fetchBook(_book('M', tags: ['Manga']));
    modes.chooseForType(BookType.manga, BookReadingMode.vertical);
    expect(mode(), BookReadingMode.vertical);
    modes.choose('M', BookReadingMode.leftToRight);
    modes.chooseForType(BookType.manga, BookReadingMode.rightToLeft);
    expect(mode(), BookReadingMode.leftToRight);
    modes.follow('M');
    expect(mode(), BookReadingMode.rightToLeft);
    modes.chooseForType(BookType.manga, BookReadingMode.vertical);
    await reader().fetchBook(_book('Another', tags: ['Manga']));
    expect(mode(), BookReadingMode.vertical);
  });

  test('no download right is told apart from a failed download', () async {
    answer = (request) => request.response
      ..statusCode = 403
      ..close();
    await reader().fetchBook(_book('T01'));
    expect(container.read(bookViewerProvider).error?.failure, BookFailure.forbidden);
    answer = (request) => request.response
      ..statusCode = 500
      ..close();
    await reader().fetchBook(_book('T01'));
    expect(container.read(bookViewerProvider).error?.failure, BookFailure.download);
    // What a browser sees of a refusal: no status.
    await reader().fetchBook(_book('T01', canDownload: false));
    expect(container.read(bookViewerProvider).error?.failure, BookFailure.forbidden);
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
    expect(container.read(bookReadingModesProvider).strips, {'Webby', 'folder'});
    modes
      ..choose('folder', BookReadingMode.rightToLeft)
      ..adopt('folder', ['Webby']);
    expect(container.read(bookReadingModesProvider).series, {'folder': BookReadingMode.rightToLeft});
    modes.adopt('folder 2', ['folder']);
    expect(container.read(bookReadingModesProvider).series['folder 2'], BookReadingMode.rightToLeft);
  });

  test('says how much of a slow download is there, and nothing once it is over', () async {
    final file = _cbz();
    answer = (request) async {
      final response = request.response..contentLength = file.length;
      for (final part in [file.sublist(0, 100), file.sublist(100, 200), file.sublist(200)]) {
        response.add(part);
        await response.flush();
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
      await response.close();
    };
    final seen = <BookDownload?>[];
    container.listen(bookViewerProvider, (_, next) => seen.add(next.download));
    await reader().fetchBook(_book('T01'));
    expect(seen.nonNulls, isNotEmpty);
    expect(seen.nonNulls.every((e) => e.total == file.length && e.received <= file.length), isTrue);
    expect(container.read(bookViewerProvider).download, isNull);
    expect(container.read(bookViewerProvider).pages.length, 6);
  });

  test('leftovers of a killed app go at the next start, not the open books', () async {
    await reader().fetchBook(_book('T01'));
    Directory folder(String name, {bool lock = true}) {
      final folder = Directory('${temporary.path}/$name')..createSync();
      File('${folder.path}/0').writeAsStringSync('page');
      if (lock) {
        File('${folder.path}/lock').createSync();
      }
      return folder;
    }

    final killed = folder('fladder_book_${pid + 1}_abc');
    final reading = folder('fladder_book_${pid + 2}_abc');
    final justCreated = folder('fladder_book_${pid + 3}_abc', lock: false);
    final other = folder('other');
    // Another process holds it: on Windows a second handle is refused in the same process too.
    final held = File('${reading.path}/lock').openSync(mode: FileMode.append)..lockSync();
    await deleteBookLeftovers(temporary);
    expect(killed.existsSync(), isFalse);
    if (Platform.isWindows) {
      expect(reading.existsSync(), isTrue);
    }
    expect(justCreated.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
    held.closeSync();
    final open = temporary.listSync().where((e) => e.path.contains('fladder_book_${pid}_')).toList();
    expect(open, hasLength(1));
    await reader().stopPlayback();
    await reader().release();
    expect(open.single.existsSync(), isFalse);

    // In a sandbox, the app that was killed can have had the number of this one.
    final sameNumber = folder('fladder_book_${pid}_abc');
    await deleteBookLeftovers(temporary);
    expect(sameNumber.existsSync(), isTrue);
    await deleteBookLeftovers(temporary, DateTime.now().add(const Duration(days: 2)));
    expect(sameNumber.existsSync(), isFalse);
  });

  test('a full disk is not a damaged book', () {
    FileSystemException error(int code) => FileSystemException('', 'path', OSError('', code));
    expect(isDiskFull(error(Platform.isWindows ? 112 : 28)), isTrue);
    expect(isDiskFull(error(2)), isFalse);
    expect(isDiskFull(const FileSystemException('')), isFalse);
  });

  test('back into a tome: past the pages of the chapters read on their own; a restart starts at the start', () async {
    final archive = Archive();
    for (final (chapter, count) in [2, 3, 3, 4].indexed) {
      for (var i = 1; i <= count; i++) {
        archive.add(ArchiveFile.bytes('Ch00${chapter}_00$i.png', img.encodePng(img.Image(width: 40, height: 60))));
      }
    }
    final file = ZipEncoder().encodeBytes(archive);
    answer = (request) => request.response
      ..add(file)
      ..close();
    // Left on the first page of chapter 1.
    await reader().fetchBook(_book('T01', page: 3), readChapters: {1, 2});
    expect(container.read(bookViewerProvider).pageChapters, [0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 3]);
    expect(page(), 9);
    await reader().fetchBook(_book('T01', page: 3));
    expect(page(), 3);
    await reader().fetchBook(_book('T01', page: 3), startPage: 0, readChapters: {0});
    expect(page(), 1);
  });
}
