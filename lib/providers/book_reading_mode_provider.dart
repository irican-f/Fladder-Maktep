import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';

part 'book_reading_mode_provider.g.dart';

enum BookReadingMode {
  leftToRight,
  rightToLeft,
  vertical;

  ReadDirection get direction => this == rightToLeft ? ReadDirection.rightToLeft : ReadDirection.leftToRight;

  /// First direction of a series of this type; null without a type.
  static BookReadingMode? ofType(BookType? type) => switch (type) {
    null => null,
    BookType.manga => rightToLeft,
    BookType.webtoon => vertical,
    _ => leftToRight,
  };

  static BookReadingMode of(ReadDirection direction) => switch (direction) {
    ReadDirection.leftToRight => leftToRight,
    ReadDirection.rightToLeft => rightToLeft,
  };
}

/// Reading mode of each series, kept on the device by folder id, or book id for a book alone. A series without one
/// follows its type, else the global direction.
@Riverpod(keepAlive: true)
class BookReadingModes extends _$BookReadingModes {
  static const _storageKey = 'bookReadingModes';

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

  void choose(String series, BookReadingMode mode) => _store(series, mode);

  /// A lone book is its own series until a second file gives it a folder: its mode moves to the folder.
  void adopt(String series, Iterable<String> bookIds) {
    if (state.containsKey(series)) {
      return;
    }
    final mode = bookIds.map((id) => state[id]).nonNulls.firstOrNull;
    if (mode != null) {
      _store(series, mode);
    }
  }

  /// First opening of a series without a type: strips are read vertically.
  void guess(String series, List<BookPage> pages) {
    if (!state.containsKey(series) && looksVertical(pages)) {
      _store(series, BookReadingMode.vertical);
    }
  }

  void _store(String series, BookReadingMode mode) {
    state = {...state, series: mode};
    ref
        .read(sharedPreferencesProvider)
        .setString(_storageKey, jsonEncode(state.map((key, value) => MapEntry(key, value.name))));
  }
}

/// Mode of the book being read.
@riverpod
BookReadingMode currentBookReadingMode(Ref ref) {
  final (series, typeMode) = ref.watch(bookViewerProvider.select((value) => (value.series, value.typeMode)));
  final chosen = series == null ? null : ref.watch(bookReadingModesProvider)[series];
  return chosen ??
      typeMode ??
      BookReadingMode.of(ref.watch(bookViewerSettingsProvider.select((value) => value.readDirection)));
}
