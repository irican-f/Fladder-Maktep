import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:archive/archive.dart';
import 'package:background_downloader/background_downloader.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' show BaseItemDto;
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/models/syncing/database_item.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/incognito_mode_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync/background_download_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/books/book_source.dart';

Uint8List _cbz(int pages) {
  final archive = Archive();
  for (var i = 1; i <= pages; i++) {
    archive.add(ArchiveFile.bytes('$i.png', img.encodePng(img.Image(width: 40, height: 60))));
  }
  return ZipEncoder().encodeBytes(archive);
}

class _User extends User {
  @override
  AccountModel? build() => AccountModel(
    name: 'me',
    id: 'me',
    avatar: '',
    lastUsed: DateTime(2026),
    credentials: CredentialsModel.createNewCredentials().copyWith(token: 'token', url: 'http://server'),
  );
}

class _Network extends ConnectivityStatus {
  @override
  ConnectionState build() => ConnectionState.wifi;

  @override
  Future<void> checkConnectivity({bool immediate = false}) async {}

  @override
  Future<void> checkConnectivityThrottled() async {}

  void set(ConnectionState value) => state = value;
}

/// Downloads when told to, as the system would.
class _Downloader implements FileDownloader {
  final queue = <DownloadTask>[];

  /// What goes on without the app.
  final native = <Task>[];

  @override
  Future<bool> enqueue(Task task) async {
    queue.add(task as DownloadTask);
    return true;
  }

  @override
  Future<List<Task>> allTasks({String? group, bool includeTasksWaitingToRetry = true, bool allGroups = false}) async =>
      native;

  @override
  Future<bool> cancelTaskWithId(String taskId) async {
    queue.removeWhere((task) => task.taskId == taskId);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Without the setting of the folder, which is saved a second later.
class _Sync extends SyncNotifier {
  _Sync(super.ref, super.mobileDirectory, {super.database});

  @override
  Directory? get saveDirectory => Directory('${mobileDirectory.path}/downloads')..createSync();
}

class _DownloaderProvider extends BackgroundDownloader {
  _DownloaderProvider(this.downloader);
  final _Downloader downloader;

  @override
  FileDownloader? build() => downloader;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;

  late Directory disk;
  late HttpServer server;
  late AppDatabase database;
  late _Downloader downloader;
  late ProviderContainer container;
  late SharedPreferences preferences;

  /// The server's side.
  late Map<String, Uint8List> files;
  late Map<String, DateTime> modified;
  late Map<String, Map<String, dynamic>> books;
  late List<(String method, String path, Object? body)> requests;

  Map<String, dynamic> folder() => {
    'Id': 'series',
    'Name': 'One Piece',
    'Type': 'Folder',
    'ParentId': 'root',
    'Tags': ['Manga', 'Français'],
  };

  Future<void> answer(HttpRequest request) async {
    final path = request.uri.path;
    final text = await utf8.decodeStream(request);
    final body = text.isEmpty ? null : jsonDecode(text);
    if (request.method != 'GET') {
      requests.add((request.method, path, body));
    } else if (path.endsWith('/Download') && request.headers.value('range') == null) {
      requests.add(('GET', path, null));
    }
    final parts = request.uri.pathSegments;
    final response = request.response;
    void json(Object? value) => response
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(value));
    switch (parts) {
      case ['Items', final id, 'Download'] when files[id] != null:
        final file = files[id]!;
        response.headers.set('last-modified', HttpDate.format(modified[id]!));
        if (request.headers.value('range') == 'bytes=0-0') {
          response
            ..statusCode = 206
            ..headers.set('content-range', 'bytes 0-0/${file.length}')
            ..add([file.first]);
        } else {
          response
            ..contentLength = file.length
            ..add(file);
        }
      case ['Items', final id, 'Ancestors']:
        json([
          if (books.containsKey(id)) folder(),
          {'Id': 'library', 'Name': 'Livres', 'Type': 'CollectionFolder'},
        ]);
      case ['Items', 'series']:
        json(folder());
      case ['Items', final id] when books[id] != null:
        json(books[id]);
      case ['Items']:
        json({'Items': books.values.toList(), 'TotalRecordCount': books.length, 'StartIndex': 0});
      case ['UserItems', final id, 'UserData']:
        (books[id]!['UserData'] as Map<String, dynamic>).addAll(
          (body as Map<String, dynamic>)..removeWhere((_, value) => value == null),
        );
        json(books[id]!['UserData']);
      case ['UserPlayedItems', final id]:
        (books[id]!['UserData'] as Map<String, dynamic>).addAll({
          'Played': request.method == 'POST',
          'PlaybackPositionTicks': 0,
          'LastPlayedDate': request.uri.queryParameters['datePlayed'],
        });
        json(books[id]!['UserData']);
      default:
        response.statusCode = 404;
    }
    await response.close();
  }

  void addBook(String unit, {List<String> tags = const [], bool played = false, String? name}) {
    books[unit] = <String, dynamic>{
      'Id': unit,
      'Name': 'One Piece $unit',
      'Type': 'Book',
      'ParentId': 'series',
      'SortName': unit,
      'Path': '/books/One Piece/${name ?? 'One Piece $unit'}.cbz',
      'CanDownload': true,
      'Etag': 'first-$unit',
      'Tags': ['Manga', ...tags],
      'UserData': <String, dynamic>{
        'Key': unit,
        'Played': played,
        'PlaybackPositionTicks': 0,
        if (played) 'LastPlayedDate': '2026-12-01T10:00:00.000Z',
      },
    };
    files[unit] = _cbz(books.length + 2);
    modified[unit] = DateTime.utc(2026, 11);
  }

  void start() {
    downloader = _Downloader();
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        userProvider.overrideWith(_User.new),
        connectivityStatusProvider.overrideWith(_Network.new),
        incognitoProvider.overrideWithValue(false),
        serverUrlProvider.overrideWith((ref) => 'http://127.0.0.1:${server.port}'),
        backgroundDownloaderProvider.overrideWith(() => _DownloaderProvider(downloader)),
        syncProvider.overrideWith(
          (ref) =>
              _Sync(ref, disk, database: database = AppDatabase(ref, NativeDatabase(File('${disk.path}/sync.sqlite')))),
        ),
      ],
    );
  }

  SyncNotifier sync() => container.read(syncProvider.notifier);

  Future<void> network(ConnectionState state) async {
    (container.read(connectivityStatusProvider.notifier) as _Network).set(state);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  /// Lets the queued downloads end.
  Future<void> download() async {
    for (final task in [...downloader.queue]) {
      final response = await (await HttpClient().getUrl(Uri.parse(task.url))).close();
      final file = File('${task.directory}/${task.filename}');
      await file.create(recursive: true);
      await file.writeAsBytes([for (final part in await response.toList()) ...part]);
      downloader.queue.remove(task);
      await sync().bookDownloaded(task.taskId);
      container.read(downloadTasksProvider(task.taskId).notifier).state = container.read(downloadTasksProvider('none'));
    }
    requests.clear();
  }

  Future<BookProviderModel> openSeries([String id = 'T01']) async {
    final provider = bookDetailsProvider(id);
    container.listen(provider, (_, _) {});
    await container.read(provider.notifier).fetchDetails(BookModel.fromBaseDto(BaseItemDto.fromJson(books[id]!), null));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return container.read(provider);
  }

  Future<List<BookModel>> chosen(List<String> ids) async =>
      (await openSeries()).chapters.where((book) => ids.contains(book.id)).toList();

  Future<void> downloadTomes(List<String> ids) async {
    final details = await openSeries();
    await sync().downloadBooks(
      details.chapters.where((book) => ids.contains(book.id)).toList(),
      folder: details.parentModel,
    );
    await download();
  }

  Future<SyncedItem> stored(String id) async => (await sync().getSyncedItem(id))!;

  setUp(() async {
    disk = Directory.systemTemp.createTempSync('book_sync_test');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => (Directory('${disk.path}/temp')..createSync()).path,
    );
    files = {};
    modified = {};
    books = {};
    requests = [];
    addBook('T01', tags: ['chapters:0-8'], played: true);
    addBook('T02', tags: ['chapters:9-17']);
    addBook('T03', tags: ['chapters:18-26']);
    addBook('T04', tags: ['chapters:27-35']);
    addBook('T05');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(answer);
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    start();
  });

  tearDown(() async {
    await container.read(bookViewerProvider.notifier).fetchBook(null);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    container.dispose();
    await database.close();
    await server.close(force: true);
    for (var i = 0; i < 20; i++) {
      try {
        disk.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  test('a file name some systems refuse', () async {
    addBook('Guide', name: 'One Piece Guide: 1?');
    await sync().downloadBooks(await chosen(['Guide']), folder: (await openSeries()).parentModel);
    expect(downloader.queue.single.filename, 'One Piece Guide_ 1_.cbz');
    await download();
    expect(await sync().bookFile('Guide'), isNotNull);
  });

  test('downloads the chosen books and no other', () async {
    await sync().downloadBooks(await chosen(['T02', 'T05']), folder: (await openSeries()).parentModel);
    expect(downloader.queue.map((task) => task.taskId), ['T02', 'T05']);
    expect((await stored('T02')).syncing, isTrue);
    expect(await sync().bookFile('T02'), isNull);
    await download();
    expect((await stored('T02')).syncing, isFalse);
    expect((await sync().bookFile('T02'))!.lengthSync(), files['T02']!.length);
    expect((await stored('T02')).itemModel, isA<BookModel>());
    expect((await stored('series')).itemModel, isA<FolderModel>());
    expect(await sync().getSyncedItem('T03'), isNull);

    // A new tome stays on the server.
    addBook('T06');
    await sync().lookAfterBooks();
    expect(downloader.queue, isEmpty);
  });

  test('the series offline: every tome, what can be opened, where to resume, what comes next', () async {
    await downloadTomes(['T02', 'T04']);
    await network(ConnectionState.offline);
    final details = await openSeries('T02');
    expect(details.parentModel?.name, 'One Piece');
    expect(details.type, BookType.manga);
    expect(details.language, BookLanguage.french);
    expect(details.chapters.map((book) => book.id), ['T01', 'T02', 'T03', 'T04', 'T05']);
    expect(details.onDevice, {'T02', 'T04'});
    expect(details.progress.lastChapterRead?.number, 8);
    expect(details.openable?.id, 'T02');
    final t02 = details.chapters[1];
    expect(details.nextChapter(t02)?.id, 'T04');
    expect(details.missingAfter(t02)?.id, 'T03');
    expect(details.nextChapter(details.chapters[3]), isNull);
    expect(details.missingAfter(details.chapters[3])?.id, 'T05');
    expect(details.chapters[1].chapterRanges.toString(), '9-17');
  });

  test('the reader opens the file on the device, online too; without it, only online', () async {
    await downloadTomes(['T02']);
    final reader = container.read(bookViewerProvider.notifier);
    final [t02, t03] = await chosen(['T02', 'T03']);
    await reader.fetchBook(t02);
    expect(container.read(bookViewerProvider).pages.length, 4);
    expect(requests.where((request) => request.$2.endsWith('Download')), isEmpty);
    // It stays compressed where it is.
    expect(await sync().bookFile('T02'), isNotNull);

    await network(ConnectionState.offline);
    await reader.fetchBook(t02);
    expect(container.read(bookViewerProvider).pages.length, 4);
    await reader.fetchBook(t03);
    expect(container.read(bookViewerProvider).error?.failure, BookFailure.offline);
  });

  test('a damaged file: the one of the server, and it is downloaded again; a message offline', () async {
    await downloadTomes(['T02']);
    (await sync().bookFile('T02'))!.writeAsStringSync('damaged');
    final reader = container.read(bookViewerProvider.notifier);
    final [t02] = await chosen(['T02']);
    await network(ConnectionState.offline);
    await reader.fetchBook(t02);
    expect(container.read(bookViewerProvider).error, isNotNull);
    await network(ConnectionState.wifi);
    downloader.queue.clear();
    await reader.fetchBook(t02);
    expect(container.read(bookViewerProvider).pages.length, 4);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(downloader.queue.map((task) => task.taskId), ['T02']);
  });

  test('a position read offline shows offline, then is sent once', () async {
    await downloadTomes(['T02']);
    await network(ConnectionState.offline);
    await server.close(force: true);
    final positions = container.read(bookPositionsProvider);
    await positions.save('T02', 30000);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect((await openSeries('T02')).chapters[1].currentPage, 3);
    expect(positions.kept('T02')?.ticks, 30000);

    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(answer);
    container.read(serverUrlProvider.notifier).state = 'http://127.0.0.1:${server.port}';
    requests.clear();
    await network(ConnectionState.wifi);
    await positions.flush();
    await sync().updateSyncStates();
    expect(requests.map((request) => request.$2), ['/UserItems/T02/UserData']);
    expect(books['T02']!['UserData']['PlaybackPositionTicks'], 30000);
    expect(positions.kept('T02'), isNull);
  });

  test('read elsewhere since: the other device wins, for a position as for a mark', () async {
    await downloadTomes(['T02', 'T03']);
    (books['T03']!['UserData'] as Map<String, dynamic>).addAll({
      'PlaybackPositionTicks': 20000,
      'LastPlayedDate': '2026-12-21T10:00:00.000Z',
    });
    await sync().updatePlayedItem('T03', played: true, datePlayed: DateTime.utc(2026, 12, 20));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await sync().updateSyncStates();
    expect(books['T03']!['UserData']['PlaybackPositionTicks'], 20000);
    expect(books['T03']!['UserData']['Played'], isFalse);
    expect((await stored('T03')).unSyncedData, isFalse);
    // And the device follows.
    await sync().refreshBooks(await stored('series'));
    expect((await stored('T03')).userData?.playbackPositionTicks, 20000);
  });

  test('a mark made offline is sent when it is the latest', () async {
    await downloadTomes(['T03']);
    await sync().updatePlayedItem('T03', played: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sync().updateSyncStates();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(books['T03']!['UserData']['Played'], isTrue);
  });

  test('marked unread elsewhere: unread here too', () async {
    await downloadTomes(['T01']);
    expect((await stored('T01')).userData?.played, isTrue);
    (books['T01']!['UserData'] as Map<String, dynamic>)
      ..['Played'] = false
      ..remove('LastPlayedDate');
    await sync().refreshBooks(await stored('series'));
    expect((await stored('T01')).userData?.played, isFalse);
  });

  test('a file repaired on the server replaces the old one, position kept; new tags alone replace nothing', () async {
    await downloadTomes(['T02', 'T03']);
    await container.read(bookPositionsProvider).save('T02', 20000);
    books['T03']!
      ..['Etag'] = 'second'
      ..['Tags'] = ['Manga', 'chapters:18-20'];
    await sync().refreshBooks(await stored('series'));
    expect(downloader.queue, isEmpty);
    expect(((await stored('T03')).itemModel as BookModel).chapterRanges.toString(), '18-20');

    files['T02'] = _cbz(9);
    modified['T02'] = DateTime.now().toUtc().add(const Duration(hours: 1));
    books['T02']!['Etag'] = 'second';
    await sync().refreshBooks(await stored('series'));
    expect(downloader.queue.map((task) => task.taskId), ['T02']);
    // Readable until the new one is there.
    expect(await sync().bookFile('T02'), isNotNull);
    await download();
    expect((await sync().bookFile('T02'))!.lengthSync(), files['T02']!.length);
    expect((await stored('T02')).userData?.playbackPositionTicks, 20000);
    await sync().refreshBooks(await stored('series'));
    expect(downloader.queue, isEmpty);
  });

  test('after the app was killed: what was missing starts again, what ended or goes on is left alone', () async {
    final details = await openSeries();
    await sync().downloadBooks(details.chapters.skip(1).take(3).toList(), folder: details.parentModel);
    expect(downloader.queue.length, 3);
    final [ended, goesOn, _] = [...downloader.queue];
    File('${ended.directory}/${ended.filename}').writeAsBytesSync(files['T02']!);
    container.dispose();
    await database.close();

    start();
    downloader.native.add(goesOn);
    await sync().lookAfterBooks();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(downloader.queue.map((task) => task.taskId), ['T04']);
    expect((await stored('T02')).syncing, isFalse);
    expect(container.read(downloadTasksProvider('T03')).status, TaskStatus.enqueued);
  });

  test('deleting: the books asked for, the series with the last one, never one being read', () async {
    await downloadTomes(['T02', 'T03']);
    final path = (await stored('series')).directory.path;
    openLocalBooks.add((await stored('T03')).videoFile.path);
    expect(await sync().removeBooks([await stored('T02'), await stored('T03')]), isFalse);
    expect(await sync().getSyncedItem('T02'), isNull);
    expect(await sync().bookFile('T03'), isNotNull);
    openLocalBooks.clear();
    expect(await sync().removeBooks([await stored('T03')]), isTrue);
    expect(await sync().getSyncedItem('series'), isNull);
    expect(Directory(path).existsSync(), isFalse);
  });
}
