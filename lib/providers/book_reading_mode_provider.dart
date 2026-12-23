import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/models/books/book_reading_mode.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';

export 'package:fladder/models/books/book_reading_mode.dart';

part 'book_reading_mode_provider.g.dart';

/// Reading modes chosen by series and by type, kept on the device like the other reader settings.
@Riverpod(keepAlive: true)
class BookReadingModes extends _$BookReadingModes {
  static const _seriesKey = 'bookReadingModes';
  static const _typesKey = 'bookReadingTypeModes';
  static const _stripsKey = 'bookReadingStrips';

  /// Stands for the books without a type.
  static const _untyped = 'none';

  @override
  BookReadingChoices build() {
    final preferences = ref.read(sharedPreferencesProvider);
    final types = BookType.values.asNameMap();
    return BookReadingChoices(
      series: _read(_seriesKey),
      types: {
        for (final MapEntry(:key, :value) in _read(_typesKey).entries)
          if (key == _untyped || types.containsKey(key)) types[key]: value,
      },
      strips: {...?preferences.getStringList(_stripsKey)},
    );
  }

  Map<String, BookReadingMode> _read(String key) {
    try {
      final stored = jsonDecode(ref.read(sharedPreferencesProvider).getString(key) ?? '{}') as Map<String, dynamic>;
      final modes = BookReadingMode.values.asNameMap();
      return {for (final MapEntry(:key, :value) in stored.entries) key: ?modes[value]};
    } catch (_) {
      return const {};
    }
  }

  void choose(String series, BookReadingMode mode) => _storeSeries({...state.series, series: mode});

  /// Back to the default of its type.
  void follow(String series) => _storeSeries({...state.series}..remove(series));

  /// The default of a type; null goes back to the built-in one. Series with a choice of their own keep it.
  void chooseForType(BookType? type, BookReadingMode? mode) {
    final types = {...state.types}..remove(type);
    if (mode != null) {
      types[type] = mode;
    }
    _storeTypes(types);
  }

  void resetTypes() => _storeTypes(const {});

  /// A lone book is its own series until a second file gives it a folder: what is known of it moves to the folder.
  void adopt(String series, Iterable<String> bookIds) {
    final mode = bookIds.map((id) => state.series[id]).nonNulls.firstOrNull;
    if (mode != null && !state.series.containsKey(series)) {
      choose(series, mode);
    }
    if (bookIds.any(state.strips.contains)) {
      _addStrip(series);
    }
  }

  /// A series without a type: strips are read vertically, and so is the rest of the series.
  void guess(String series, List<BookPage> pages) {
    if (looksVertical(pages)) {
      _addStrip(series);
    }
  }

  void _addStrip(String series) {
    if (!state.strips.contains(series)) {
      state = state.copyWith(strips: {...state.strips, series});
      ref.read(sharedPreferencesProvider).setStringList(_stripsKey, state.strips.toList());
    }
  }

  void _storeSeries(Map<String, BookReadingMode> series) {
    state = state.copyWith(series: series);
    _write(_seriesKey, series);
  }

  void _storeTypes(Map<BookType?, BookReadingMode> types) {
    state = state.copyWith(types: types);
    _write(_typesKey, types.map((type, mode) => MapEntry(type?.name ?? _untyped, mode)));
  }

  void _write(String key, Map<String, BookReadingMode> modes) => ref
      .read(sharedPreferencesProvider)
      .setString(key, jsonEncode(modes.map((key, mode) => MapEntry(key, mode.name))));
}

/// Mode of the book being read.
@riverpod
BookReadingMode currentBookReadingMode(Ref ref) {
  final (series, type) = ref.watch(bookViewerProvider.select((value) => (value.series, value.type)));
  return ref
      .watch(bookReadingModesProvider)
      .resolve(series, type, fallback: ref.watch(bookViewerSettingsProvider.select((value) => value.readDirection)));
}
