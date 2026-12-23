import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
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

  /// Why [book] can't be shown.
  final BookOpenException? error;
  BookViewerModel({this.book, this.loading = false, this.pages = const [], this.currentPage = 0, this.error});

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
  }) {
    return BookViewerModel(
      book: book != null ? book.call() : this.book,
      loading: loading ?? this.loading,
      pages: pages ?? this.pages,
      currentPage: currentPage ?? this.currentPage,
      error: error != null ? error.call() : this.error,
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

  static const _scrollReportInterval = Duration(seconds: 5);
  static const _downloadStall = Duration(seconds: 30);

  BookSource? _source;

  /// Changes when another book is opened or the reader closes: a slower opening then drops its result.
  int _opening = 0;
  int? _closed;

  /// The book whose position is reported; null when nothing must be sent (reading a finished book again).
  BookModel? _reported;
  int _reportedPage = 0;
  Timer? _reportTimer;
  Future<void>? _sending;

  /// Books finished since the reader opened: the lists still say they are unread.
  final Set<String> _finished = {};

  Future<void> fetchBook(BookModel? book) async {
    final opening = ++_opening;
    final saving = _saveProgress(leaving: true);
    final oldSource = _source;
    _source = null;
    state = BookViewerModel(book: book, loading: book != null);

    await saving;
    await oldSource?.dispose();
    if (book == null || opening != _opening) return;

    try {
      if (book.format case BookFormat.unsupported || BookFormat.epub) {
        throw const BookOpenException(BookFailure.unsupported);
      }
      final source = await openBookFile(_download(book));
      if (opening != _opening) {
        await source.dispose();
        return;
      }
      _source = source;
      _reported = book.isReread || _finished.contains(book.id) ? null : book;
      _reportedPage = 0;
      ref.read(bookReadingModesProvider.notifier).guess(book, source.pages);
      state = state.copyWith(pages: source.pages, loading: false);
    } catch (e) {
      log('Unable to open book: $e');
      if (opening == _opening) {
        state = state.copyWith(
          loading: false,
          error: () => e is BookOpenException ? e : const BookOpenException(BookFailure.unreadable),
        );
      }
    }
  }

  Stream<List<int>> _download(BookModel book) async* {
    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(buildServerUrl(ref, pathSegments: ['Items', book.id, 'Download'])))
        ..headers.addAll(ref.read(userProvider)?.credentials.header(ref) ?? const {});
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
    if (state.pages.isEmpty) return;
    if (page != state.currentPage) {
      state = state.copyWith(currentPage: page);
    }
    if (_reported == null || state.clampedCurrentPage == _reportedPage) return;
    if (scrolling) {
      _reportTimer ??= Timer(_scrollReportInterval, _report);
    } else {
      _report();
    }
  }

  void _report() {
    _reportTimer?.cancel();
    _reportTimer = null;
    _sending ??= _sendLatest().whenComplete(() => _sending = null);
  }

  /// One request at a time, so that an older page never lands after a newer one.
  Future<void> _sendLatest() async {
    final book = _reported;
    while (book != null && identical(_reported, book) && _reportedPage != state.clampedCurrentPage) {
      _reportedPage = state.clampedCurrentPage;
      await _send(book, _reportedPage);
    }
  }

  /// Not the "playback stopped" report: Jellyfin answers it by marking a book read, at position 0, as long as it has
  /// not counted its pages, and it never dates it.
  Future<void> _send(BookModel book, int page) async {
    try {
      await api.api.userItemsItemIdUserDataPost(
        userId: ref.read(userProvider)?.id,
        itemId: book.id,
        body: UpdateUserItemDataDto(
          playbackPositionTicks: page * 10000,
          played: false,
          lastPlayedDate: DateTime.now().toUtc(),
        ),
      );
    } catch (e) {
      log('Unable to save the page: $e');
    }
  }

  Future<void> _saveProgress({required bool leaving}) async {
    _reportTimer?.cancel();
    _reportTimer = null;
    final book = _reported;
    if (book == null || state.pages.isEmpty) return;

    final page = state.clampedCurrentPage;
    final finished = state.isFinished(vertical: ref.read(currentBookReadingModeProvider) == BookReadingMode.vertical);
    if (finished) {
      _finished.add(book.id);
    }
    if (leaving || finished) {
      _reported = null;
    }
    _reportedPage = page;

    await _sending;
    await _send(book, page);
    if (finished) {
      try {
        await ref.read(userProvider.notifier).markAsPlayed(true, book.id);
      } catch (e) {
        log('Unable to mark the book as read: $e');
      }
    }
  }

  /// The app goes to the background and may never come back.
  Future<void> saveProgress() => _saveProgress(leaving: false);

  /// The reader closes. Its pages stay until [release], since they are still on screen.
  Future<void> stopPlayback() async {
    _closed = ++_opening;
    await _saveProgress(leaving: true);
    _finished.clear();
  }

  /// The reader is gone. A book opened meanwhile is left alone.
  Future<void> release() async {
    if (_closed != _opening) return;
    final source = _source;
    _source = null;
    state = BookViewerModel();
    await source?.dispose();
  }

  void setPage(double value) => state = state.copyWith(currentPage: value.toInt());
}
