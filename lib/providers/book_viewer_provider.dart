import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_positions_provider.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/books/book_file_io.dart'
    if (dart.library.js_interop) 'package:fladder/util/books/book_file_web.dart';
import 'package:fladder/util/books/book_source.dart';

class BookViewerModel {
  final BookModel? book;
  final bool loading;
  final List<BookPage> pages;

  /// 0 is the start page, then the pages from 1, then the end page.
  final int currentPage;

  /// Key of the reading mode: the series folder, or the book when it is alone.
  final String? series;

  /// Why [book] can't be shown.
  final BookOpenException? error;
  BookViewerModel({
    this.book,
    this.loading = false,
    this.pages = const [],
    this.currentPage = 0,
    this.error,
    this.series,
  });

  /// What Jellyfin stores.
  int get clampedCurrentPage => currentPage.clamp(0, pages.length);

  /// Page by page, showing the last page is enough; it can be a very long one in vertical mode.
  bool isFinished({required bool vertical}) =>
      pages.isNotEmpty && (vertical ? currentPage > pages.length : currentPage >= pages.length);

  BookViewerModel copyWith({
    ValueGetter<BookModel?>? book,
    bool? loading,
    List<BookPage>? pages,
    int? currentPage,
    ValueGetter<BookOpenException?>? error,
    String? series,
  }) {
    return BookViewerModel(
      book: book != null ? book.call() : this.book,
      loading: loading ?? this.loading,
      pages: pages ?? this.pages,
      currentPage: currentPage ?? this.currentPage,
      error: error != null ? error.call() : this.error,
      series: series ?? this.series,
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

  /// Longest wait for the server before going on without it.
  static const _saveWait = Duration(seconds: 5);

  BookSource? _source;

  /// Changes when another book is opened or the reader closes: a slower opening then drops its result.
  int _opening = 0;
  int? _closed;
  Completer<void>? _abortDownload;

  /// The book whose position is reported; null when nothing must be sent (reading a finished book again).
  BookModel? _reported;
  int _reportedPage = 0;
  Timer? _reportTimer;

  /// Page the book was opened at. Nothing is sent before the user leaves it.
  int _startPage = 0;
  bool _moved = false;

  int _nextOpening() {
    _abortDownload?.complete();
    _abortDownload = null;
    return ++_opening;
  }

  /// Opens [book] at [startPage], or where the user stopped. [series] holds the known books of its series.
  Future<void> fetchBook(BookModel? book, {int? startPage, Iterable<BookModel> series = const []}) async {
    final opening = _nextOpening();
    final saving = _saveProgress(leaving: true);
    final oldSource = _source;
    _source = null;
    state = BookViewerModel(book: book, loading: book != null);
    final abort = _abortDownload = Completer<void>();

    await saving.timeout(_saveWait, onTimeout: () {});
    await oldSource?.dispose();
    if (book == null || opening != _opening) {
      return;
    }

    try {
      final (current, folder) = await (ref.read(currentBookProvider)(book), _seriesFolder(book)).wait;
      if (opening != _opening) {
        return;
      }
      final modeKey = folder ?? book.id;
      state = state.copyWith(book: () => current, series: modeKey);
      if (current.format case BookFormat.unsupported || BookFormat.epub) {
        throw const BookOpenException(BookFailure.unsupported);
      }
      final source = await openBookFile(_download(current, abort.future), isCancelled: () => opening != _opening);
      if (opening != _opening) {
        await source.dispose();
        return;
      }
      _source = source;
      _reported = current.isReread ? null : current;
      // A shorter file can have replaced the one the position was saved in.
      _startPage = (startPage ?? current.currentPage).clamp(0, source.pages.length);
      _reportedPage = _startPage;
      _moved = false;
      ref.read(bookReadingModesProvider.notifier)
        ..adopt(modeKey, [book.id, ...series.map((e) => e.id)])
        ..guess(modeKey, source.pages);
      state = state.copyWith(pages: source.pages, currentPage: _startPage, loading: false);
    } catch (e) {
      if (opening != _opening) {
        return;
      }
      log('Unable to open book: $e');
      state = state.copyWith(
        loading: false,
        error: () => e is BookOpenException ? e : const BookOpenException(BookFailure.unreadable),
      );
    }
  }

  Future<String?> _seriesFolder(BookModel book) async {
    try {
      return (await bookFolder(api, book.id, null).timeout(_saveWait))?.id;
    } catch (e) {
      log('Unable to find the series folder: $e');
      return null;
    }
  }

  Stream<List<int>> _download(BookModel book, Future<void> abort) async* {
    final client = http.Client();
    try {
      final request = http.AbortableRequest(
        'GET',
        Uri.parse(buildServerUrl(ref, pathSegments: ['Items', book.id, 'Download'])),
        abortTrigger: abort,
      )..headers.addAll(ref.read(userProvider)?.credentials.header(ref) ?? const {});
      final response = await client.send(request).timeout(_downloadStall);
      if (response.statusCode != 200) {
        throw http.ClientException('HTTP ${response.statusCode}');
      }
      yield* response.stream.timeout(_downloadStall);
    } finally {
      client.close();
    }
  }

  /// The page on screen. [scrolling] sends it at most once per interval: a strip goes through pages quickly.
  void updatePlayback(int page, {bool scrolling = false}) {
    if (state.pages.isEmpty) {
      return;
    }
    _moved = _moved || page != _startPage;
    if (page != state.currentPage) {
      state = state.copyWith(currentPage: page);
    }
    if (_reported == null || state.clampedCurrentPage == _reportedPage) {
      return;
    }
    if (scrolling) {
      _reportTimer ??= Timer(_scrollReportInterval, _report);
    } else {
      _report();
    }
  }

  void _report() {
    _reportTimer?.cancel();
    _reportTimer = null;
    final book = _reported;
    if (book != null) {
      _reportedPage = state.clampedCurrentPage;
      unawaited(_positions.save(book.id, _reportedPage * 10000));
    }
  }

  Future<void> _saveProgress({required bool leaving}) async {
    _reportTimer?.cancel();
    _reportTimer = null;
    final book = _reported;
    if (book == null || state.pages.isEmpty) {
      return;
    }
    final page = state.clampedCurrentPage;
    // Not currentBookReadingModeProvider, which depends on this one. Vertical is always a stored choice.
    final vertical = ref.read(bookReadingModesProvider)[state.series] == BookReadingMode.vertical;
    final finished = _moved && state.isFinished(vertical: vertical);
    if (leaving || finished) {
      _reported = null;
    }
    if (finished || page != _reportedPage) {
      _reportedPage = page;
      await _positions.save(book.id, page * 10000, finished: finished);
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
