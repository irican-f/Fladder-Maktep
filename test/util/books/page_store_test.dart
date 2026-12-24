import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/util/books/book_file_io.dart';
import 'package:fladder/util/books/page_stream.dart';

import 'support/range_server.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temporary;
  const limits = BookLoadingLimits();
  final image = pageImage(1);

  setUp(() {
    temporary = Directory.systemTemp.createTempSync('page_store_test');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => temporary.path,
    );
  });
  tearDown(() => temporary.deleteSync(recursive: true));

  Future<String> put(PageStore store, int page) async {
    final (:content, length: _) = await store.put(page, image, 0, maxPage);
    return (content as FilePage).path;
  }

  Directory cache() => Directory('${temporary.path}/fladder_pages');

  /// A book left by a reader, with a piece of a strip and a page half written.
  Directory book(String name, {String? lock}) {
    final folder = Directory('${cache().path}/$name')..createSync(recursive: true);
    File('${folder.path}/0-40x60-none').writeAsBytesSync(image);
    File('${folder.path}/0-40x60-none.0').writeAsBytesSync(image);
    File('${folder.path}/1-40x60-none.part').writeAsBytesSync(image);
    if (lock != null) {
      File('${folder.path}/$lock').createSync();
    }
    return folder;
  }

  test('a book open in another window loses nothing', () async {
    // Another process: it holds the lock.
    final folder = book('held', lock: 'lock-${pid + 1}-a');
    File('${folder.path}/lock').createSync();
    final held = [
      for (final name in ['lock', 'lock-${pid + 1}-a'])
        File('${folder.path}/$name').openSync(mode: FileMode.append)..lockSync(),
    ];
    final before = folder.listSync().length;
    for (final megabytes in [600, 0]) {
      await trimPageCache(megabytes);
      expect(folder.existsSync() ? folder.listSync().length : 0, before, reason: '$megabytes MB');
    }
    for (final lock in held) {
      lock.closeSync();
    }
    await trimPageCache(0);
    expect(folder.existsSync(), isFalse);
    // Locks don't conflict inside one process on the other systems.
  }, skip: !Platform.isWindows);

  test('another window of this process: spared while its lock is recent', () async {
    final folder = book('window', lock: 'lock-$pid-a');
    final before = folder.listSync().length;
    await trimPageCache(0);
    expect(folder.existsSync() ? folder.listSync().length : 0, before);
    File('${folder.path}/lock-$pid-a').setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    await trimPageCache(0);
    expect(folder.existsSync(), isFalse);
  });

  test('a book nobody reads: what was half written goes, its pages stay', () async {
    final folder = book('old');
    await trimPageCache(600);
    expect(folder.listSync().map((e) => e.uri.pathSegments.last), ['0-40x60-none']);
  });

  test('opened again before the first reader is gone: the second keeps its files', () async {
    final first = await openPageStore('T01', limits);
    await put(first, 0);
    final second = await openPageStore('T01', limits);
    expect(second.kept.keys, [0]);
    await first.dispose();
    await trimPageCache(0);
    expect(File(await put(second, 1)).existsSync(), isTrue);
    expect(cache().listSync(), hasLength(1));
    await second.dispose();
    await trimPageCache(0);
    expect(cache().listSync(), isEmpty);
  });

  test('a cache emptied by the system is made again', () async {
    final store = await openPageStore('T01', limits);
    // Its lock can't go on Windows.
    final folder = Directory(File(await put(store, 0)).parent.path);
    await store.dispose();
    folder.deleteSync(recursive: true);
    expect(File(await put(store, 1)).existsSync(), isTrue);
  });

  test('a full device: the kept books are given up once, then it fails', () async {
    final full = FileSystemException('', '', OSError('', Platform.isWindows ? 112 : 28));
    var (writes, rooms) = (0, 0);
    Future<void> makeRoom() async => rooms++;
    expect(await withRoom(() async => ++writes == 1 ? throw full : 'written', makeRoom: makeRoom), 'written');
    expect((writes, rooms), (2, 1));
    await expectLater(withRoom<void>(() async => throw full, makeRoom: makeRoom), throwsA(full));
    expect(rooms, 2);
    await expectLater(
      withRoom<void>(() async => throw const FileSystemException('Refused'), makeRoom: makeRoom),
      throwsA(isA<FileSystemException>()),
    );
    expect(rooms, 2);
  });

  test('without a cache folder, the pages go to a temporary one', () async {
    File(cache().path).writeAsStringSync('in the way');
    final store = await openPageStore('T01', limits);
    expect(File(await put(store, 0)).existsSync(), isTrue);
    await store.dispose();
    expect(temporary.listSync(), hasLength(1));
  });

  test('a page dropped takes its pieces with it', () async {
    final store = await openPageStore('T01', limits);
    final (:content, length: _) = await store.put(0, pageImage(1, width: 20, height: 5000), 0, maxPage);
    final strip = content as FilePage;
    expect(strip.tileCount, 3);
    final piece = File('${strip.path}.2048')..createSync();
    store.drop(0, strip);
    for (var i = 0; i < 400 && (piece.existsSync() || File(strip.path).existsSync()); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect((File(strip.path).existsSync(), piece.existsSync()), (false, false));
    await store.dispose();
  });
}

const maxPage = 1 << 26;
