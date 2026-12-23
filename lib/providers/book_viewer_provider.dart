import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/books/book_file_io.dart'
    if (dart.library.js_interop) 'package:fladder/util/books/book_file_web.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/page_chapters.dart';

/// Bytes received, and how many there are when the server says it.
typedef BookDownload = ({int received, int? total});

/// A place in a book: the page, from 1, and how far down it, from 0 to 1.
typedef BookSpot = ({int page, double fraction});

class BookViewerModel {
  final BookModel? book;
  final bool loading;

  /// While the file comes in; null before, after, and for one that comes at once.
  final BookDownload? download;
  final List<BookPage> pages;

  /// 0 is the start page, then the pages from 1, then the end page.
  final int currentPage;

  /// Key of the reading mode: the series folder, or the book when it is alone.
  final String? series;

  /// Type of the series, when it is known.
  final BookType? type;

  /// The chapter of each page, when the names in the file say it.
  final List<int?>? pageChapters;

  /// Why [book] can't be shown.
  final BookOpenException? error;
  BookViewerModel({
    this.book,
    this.loading = false,
    this.download,
    this.pages = const [],
    this.currentPage = 0,
    this.error,
    this.series,
    this.type,
    this.pageChapters,
  });

  /// What Jellyfin stores.
  int get clampedCurrentPage => currentPage.clamp(0, pages.length);

  /// Page by page, showing the last page is enough; it can be a very long one in vertical mode.
  bool isFinished({required bool vertical}) =>
      pages.isNotEmpty && (vertical ? currentPage > pages.length : currentPage >= pages.length);

  BookViewerModel copyWith({
    ValueGetter<BookModel?>? book,
    bool? loading,
    ValueGetter<BookDownload?>? download,
    List<BookPage>? pages,
    int? currentPage,
    ValueGetter<BookOpenException?>? error,
    String? series,
    BookType? type,
    List<int?>? pageChapters,
  }) {
    return BookViewerModel(
      book: book != null ? book.call() : this.book,
      loading: loading ?? this.loading,
      download: download != null ? download.call() : this.download,
      pages: pages ?? this.pages,
      currentPage: currentPage ?? this.currentPage,
      error: error != null ? error.call() : this.error,
      series: series ?? this.series,
      type: type ?? this.type,
      pageChapters: pageChapters ?? this.pageChapters,
    );
  }
}

final bookViewerProvider = StateNotifierProvider<BookViewerNotifier, BookViewerModel>((ref) {
  return BookViewerNotifier(ref);
});

class BookViewerNotifier extends StateNotifier<BookViewerModel> {
  BookViewerNotifier(this.ref) : super(BookViewerModel());

  final Ref ref;

  late final JellyService api = ref.read(jellyApiProvider);

  BookPositions get _positions => ref.read(bookPositionsProvider);

  static const _scrollReportInterval = Duration(seconds: 5);
  static const _downloadStall = Duration(seconds: 30);
  static const _downloadReportInterval = Duration(milliseconds: 300);

  /// Longest wait for the server before going on without it.
  static const _saveWait = Duration(seconds: 5);

  BookSource? _source;

  /// Changes when another book is opened or the reader closes: a slower opening then drops its result.
  int _opening = 0;
  int? _closed;
  Completer<void>? _abortDownload;

  /// The book whose position is reported; null when nothing must be sent (reading a finished book again).
  BookModel? _reported;
  int _reportedTicks = 0;
  Timer? _reportTimer;

  /// Place the book was opened at. Nothing is sent before the user leaves it.
  BookSpot _start = (page: 0, fraction: 0);
  bool _moved = false;

  /// Place on screen, inside the page as well in vertical mode.
  BookSpot _spot = (page: 0, fraction: 0);

  /// The part of the ticks below a page holds the place inside it: `currentPage` and older versions still read the page.
  int get _ticks => _spot.page * 10000 + (_spot.fraction * 9999).round();

  /// Set while the file is not entirely there: whatever fails then is the download, not the file.
  BookFailure? _downloadFailure;

  int _nextOpening() {
    _abortDownload?.complete();
    _abortDownload = null;
    return ++_opening;
  }

  /// Opens [book] at [startPage], or where the user stopped. [series] holds the known books of its series.
  /// [readChapters] are the repaired chapters of this tome that were read: their pages are passed over.
  Future<void> fetchBook(
    BookModel? book, {
    int? startPage,
    Iterable<BookModel> series = const [],
    Set<int> readChapters = const {},
  }) async {
    final opening = _nextOpening();
    final saving = _saveProgress(leaving: true);
    final oldSource = _source;
    _source = null;
    state = BookViewerModel(book: book, loading: book != null);
    final abort = _abortDownload = Completer<void>();
    _downloadFailure = null;

    await saving.timeout(_saveWait, onTimeout: () {});
    await oldSource?.dispose();
    if (book == null || opening != _opening) {
      return;
    }

    var mayDownload = true;
    try {
      final (current, folder) = await (ref.read(currentBookProvider)(book), _seriesFolder(book)).wait;
      if (opening != _opening) {
        return;
      }
      mayDownload = current.canDownload != false;
      final modeKey = folder?.id ?? book.id;
      final type = BookType.fromTags(current.overview.tags) ?? BookType.fromTags(folder?.overview.tags ?? const []);
      state = state.copyWith(book: () => current, series: modeKey, type: type);
      if (current.format case BookFormat.unsupported || BookFormat.epub) {
        throw const BookOpenException(BookFailure.unsupported);
      }
      final source = await _open(current, opening, abort.future);
      if (opening != _opening) {
        await source.dispose();
        return;
      }
      _source = source;
      _reported = current.isReread ? null : current;
      // A shorter file can have replaced the one the position was saved in.
      final saved = (startPage ?? current.currentPage).clamp(1, source.pages.length).toInt();
      final unit = current.unit;
      final chapters = chaptersOfPages(source.names, tome: unit.kind == BookUnitKind.tome ? unit.number : null);
      final page = startPage == null ? pageAfterChapters(saved, chapters, readChapters) : saved;
      final isSaved = startPage == null && page == current.currentPage;
      _spot = _start = (page: page, fraction: isSaved ? current.userData.playbackPositionTicks % 10000 / 9999 : 0);
      _reportedTicks = _ticks;
      _moved = false;
      final modes = ref.read(bookReadingModesProvider.notifier)..adopt(modeKey, [book.id, ...series.map((e) => e.id)]);
      if (type == null) {
        modes.guess(modeKey, source.pages);
      }
      state = state.copyWith(pages: source.pages, currentPage: page, loading: false, pageChapters: chapters);
    } catch (e) {
      if (opening != _opening) {
        return;
      }
      log('Unable to open book: $e');
      state = state.copyWith(
        loading: false,
        error: () => switch ((_downloadFailure, e)) {
          // A browser hides the status of a refusal: the server also says it on the book.
          (_?, _) when !mayDownload => const BookOpenException(BookFailure.forbidden),
          (_, final BookOpenException e) when e.failure == BookFailure.noSpace => e,
          (final failure?, _) => BookOpenException(failure),
          (_, final BookOpenException e) => e,
          _ => const BookOpenException(BookFailure.unreadable),
        },
      );
    }
  }

  /// The file on this device when there is one, online too, else the one of the server.
  Future<BookSource> _open(BookModel book, int opening, Future<void> abort) async {
    final local = await ref.read(localBookProvider)(book.id);
    final offline = ref.read(offlineStateProvider);
    var isDamaged = false;
    if (local != null) {
      try {
        return await openLocalBook(local);
      } catch (e) {
        log('Unable to open the local file: $e');
        // Without room to unpack it, downloading it again would not help.
        if (offline || e is BookOpenException && e.failure == BookFailure.noSpace) {
          rethrow;
        }
        isDamaged = true;
      }
    } else if (offline) {
      throw const BookOpenException(BookFailure.offline);
    }
    final source = await openBookFile(_download(book, opening, abort), isCancelled: () => opening != _opening);
    if (isDamaged) {
      unawaited(ref.read(syncProvider.notifier).downloadBookAgain(book.id));
    }
    return source;
  }

  Future<ItemBaseModel?> _seriesFolder(BookModel book) async {
    try {
      return await bookFolder(api, book.id, null).timeout(_saveWait);
    } catch (e) {
      log('Unable to find the series folder: $e');
      return null;
    }
  }

  Stream<List<int>> _download(BookModel book, int opening, Future<void> abort) async* {
    final client = http.Client();
    _downloadFailure = BookFailure.download;
    try {
      final request = http.AbortableRequest(
        'GET',
        Uri.parse(buildServerUrl(ref, pathSegments: ['Items', book.id, 'Download'])),
        abortTrigger: abort,
      )..headers.addAll(ref.read(userProvider)?.credentials.header(ref) ?? const {});
      final response = await client.send(request).timeout(_downloadStall);
      if (response.statusCode != 200) {
        if (response.statusCode == 403) {
          _downloadFailure = BookFailure.forbidden;
        }
        throw http.ClientException('HTTP ${response.statusCode}');
      }
      final total = response.contentLength;
      var received = 0;
      final sinceReport = Stopwatch()..start();
      await for (final chunk in response.stream.timeout(_downloadStall)) {
        received += chunk.length;
        if (opening == _opening && sinceReport.elapsed > _downloadReportInterval) {
          sinceReport.reset();
          final progress = (received: received, total: total == null || total < received ? null : total);
          state = state.copyWith(download: () => progress);
        }
        yield chunk;
      }
      _downloadFailure = null;
    } finally {
      client.close();
      if (opening == _opening && state.download != null) {
        state = state.copyWith(download: () => null);
      }
    }
  }

  /// The page on screen: 0 is the start page, one more than the last page the end. In vertical mode the place itself
  /// comes from [scrolledTo].
  void updatePlayback(int page, {bool scrolling = false}) {
    if (state.pages.isEmpty) {
      return;
    }
    _moved = _moved || page != _start.page;
    if (page != state.currentPage) {
      state = state.copyWith(currentPage: page);
    }
    if (scrolling) {
      return;
    }
    if (_spot.page != state.clampedCurrentPage) {
      _spot = (page: state.clampedCurrentPage, fraction: 0);
    }
    if (_reported != null && _moved && _ticks != _reportedTicks) {
      _report();
    }
  }

  /// Vertical mode: the top of the screen. Sent at most once per interval, since a strip goes through pages quickly.
  /// Can be called during a layout, so the state is left alone.
  void scrolledTo(BookSpot spot) {
    if (state.pages.isEmpty) {
      return;
    }
    _spot = spot;
    _moved = _moved || spot.page != _start.page || (spot.fraction - _start.fraction).abs() > 0.0005;
    if (_reported != null && _moved && _ticks != _reportedTicks) {
      _reportTimer ??= Timer(_scrollReportInterval, _report);
    }
  }

  /// How far down [page] the user is, when a vertical strip opens on it.
  double fractionAt(int page) => _spot.page == page ? _spot.fraction : 0;

  void _report() {
    _reportTimer?.cancel();
    _reportTimer = null;
    final book = _reported;
    if (book != null) {
      _reportedTicks = _ticks;
      unawaited(_positions.save(book.id, _reportedTicks));
    }
  }

  Future<void> _saveProgress({required bool leaving}) async {
    _reportTimer?.cancel();
    _reportTimer = null;
    final book = _reported;
    if (book == null || state.pages.isEmpty) {
      return;
    }
    // Not currentBookReadingModeProvider, which depends on this one.
    final mode = ref
        .read(bookReadingModesProvider)
        .resolve(state.series, state.type, fallback: ref.read(bookViewerSettingsProvider).readDirection);
    final finished = _moved && state.isFinished(vertical: mode == BookReadingMode.vertical);
    if (leaving || finished) {
      _reported = null;
    }
    if (finished || (_moved && _ticks != _reportedTicks)) {
      _reportedTicks = _ticks;
      await _positions.save(book.id, _reportedTicks, finished: finished);
    } else {
      // Waits for the positions already on their way.
      await _positions.flush();
    }
  }

  /// The app goes to the background and may never come back.
  Future<void> saveProgress() => _saveProgress(leaving: false);

  /// The reader closes. Its pages stay until [release], since they are still on screen.
  Future<void> stopPlayback() async {
    _closed = _nextOpening();
    await _saveProgress(leaving: true).timeout(_saveWait, onTimeout: () {});
  }

  /// The reader is gone. A book opened meanwhile is left alone.
  Future<void> release() async {
    if (_closed != _opening) {
      return;
    }
    final source = _source;
    _source = null;
    state = BookViewerModel();
    await source?.dispose();
  }

  void setPage(double value) => state = state.copyWith(currentPage: value.toInt());
}
