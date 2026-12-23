import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';

part 'book_reading_mode_provider.g.dart';

enum BookReadingMode {
  leftToRight,
  rightToLeft,
  vertical;

  ReadDirection get direction => this == rightToLeft ? ReadDirection.rightToLeft : ReadDirection.leftToRight;

  static BookReadingMode of(ReadDirection direction) => switch (direction) {
    ReadDirection.leftToRight => leftToRight,
    ReadDirection.rightToLeft => rightToLeft,
  };
}

/// Reading mode of each series, kept on the device. A series without one follows the global direction.
@Riverpod(keepAlive: true)
class BookReadingModes extends _$BookReadingModes {
  static const _storageKey = 'bookReadingModes';

  static String keyOf(BookModel book) => book.parentId?.isNotEmpty == true ? book.parentId! : book.id;

  @override
  Map<String, BookReadingMode> build() {
    try {
      final stored = jsonDecode(ref.read(sharedPreferencesProvider).getString(_storageKey) ?? '{}') as Map;
      return {
        for (final MapEntry(:key, :value) in stored.entries)
          key as String: ?BookReadingMode.values.firstWhereOrNull((mode) => mode.name == value),
      };
    } catch (_) {
      return const {};
    }
  }

  /// A page by page choice also becomes the default of the series never opened.
  void choose(BookModel book, BookReadingMode mode) {
    _store(book, mode);
    if (mode != BookReadingMode.vertical) {
      ref.read(bookViewerSettingsProvider.notifier).update((state) => state.copyWith(readDirection: mode.direction));
    }
  }

  /// First opening of a series: webtoons are read vertically.
  void guess(BookModel book, List<BookPage> pages) {
    if (!state.containsKey(keyOf(book)) && looksVertical(pages)) {
      _store(book, BookReadingMode.vertical);
    }
  }

  void _store(BookModel book, BookReadingMode mode) {
    state = {...state, keyOf(book): mode};
    ref
        .read(sharedPreferencesProvider)
        .setString(_storageKey, jsonEncode(state.map((key, value) => MapEntry(key, value.name))));
  }
}

/// Mode of the book being read.
@riverpod
BookReadingMode currentBookReadingMode(Ref ref) {
  final book = ref.watch(bookViewerProvider.select((value) => value.book));
  final chosen = book == null ? null : ref.watch(bookReadingModesProvider)[BookReadingModes.keyOf(book)];
  return chosen ?? BookReadingMode.of(ref.watch(bookViewerSettingsProvider.select((value) => value.readDirection)));
}
