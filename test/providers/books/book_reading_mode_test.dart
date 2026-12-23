import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';

const _ltr = BookReadingMode.leftToRight;
const _rtl = BookReadingMode.rightToLeft;
const _vertical = BookReadingMode.vertical;

void main() {
  BookReadingMode resolve(BookReadingChoices choices, BookType? type, {ReadDirection? fallback}) =>
      choices.resolve('S', type, fallback: fallback ?? ReadDirection.leftToRight);

  test('built-in default of every type, whatever the old global direction', () {
    for (final fallback in ReadDirection.values) {
      expect(
        {for (final type in BookType.values) type: resolve(const BookReadingChoices(), type, fallback: fallback)},
        {
          BookType.manga: _rtl,
          BookType.webtoon: _vertical,
          BookType.manhwa: _ltr,
          BookType.manhua: _ltr,
          BookType.bd: _ltr,
          BookType.comics: _ltr,
          BookType.lightNovel: _ltr,
          BookType.novel: _ltr,
        },
      );
    }
  });

  test('the series wins over its type, the type over the built-in default', () {
    const type = BookReadingChoices(types: {BookType.manga: _vertical});
    expect(resolve(type, BookType.manga), _vertical);
    expect(resolve(type, BookType.bd), _ltr);
    expect(resolve(type.copyWith(series: {'S': _ltr}), BookType.manga), _ltr);
    expect(resolve(type.copyWith(series: {'other': _ltr}), BookType.manga), _vertical);
  });

  test('without a type: the default chosen for them, then the page shapes, then the old global direction', () {
    const strips = BookReadingChoices(strips: {'S'});
    expect(resolve(const BookReadingChoices(), null), _ltr);
    expect(resolve(const BookReadingChoices(), null, fallback: ReadDirection.rightToLeft), _rtl);
    expect(resolve(strips, null, fallback: ReadDirection.rightToLeft), _vertical);
    expect(resolve(strips.copyWith(types: {null: _ltr}), null), _ltr);
    // The shapes are only for them.
    expect(resolve(strips, BookType.bd), _ltr);
  });

  group('stored', () {
    late SharedPreferences preferences;

    ProviderContainer start() {
      final container = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(preferences)]);
      addTearDown(container.dispose);
      return container;
    }

    Future<void> withStored(Map<String, Object> values) async {
      SharedPreferences.setMockInitialValues(values);
      preferences = await SharedPreferences.getInstance();
    }

    test('directions chosen before this version stay choices of their series', () async {
      await withStored({'bookReadingModes': '{"S":"leftToRight","W":"vertical","X":"unknown"}'});
      final choices = start().read(bookReadingModesProvider);
      expect(choices.series, {'S': _ltr, 'W': _vertical});
      expect(choices.types, isEmpty);
      expect(resolve(choices, BookType.manga), _ltr);
    });

    test('damaged settings are ignored', () async {
      await withStored({
        'bookReadingModes': 'x',
        'bookReadingTypeModes': '{"manga":3,"none":"vertical","gone":"vertical"}',
      });
      final choices = start().read(bookReadingModesProvider);
      expect(choices.series, isEmpty);
      expect(choices.types, {null: _vertical});
    });

    test('everything survives a restart; resetting the types leaves the series', () async {
      await withStored({});
      final first = start();
      first.read(bookReadingModesProvider.notifier)
        ..chooseForType(BookType.manga, _ltr)
        ..chooseForType(BookType.bd, _vertical)
        ..chooseForType(BookType.bd, null)
        ..chooseForType(null, _rtl)
        ..choose('S', _vertical)
        ..choose('T', _ltr)
        ..follow('T');

      final container = start();
      final choices = container.read(bookReadingModesProvider);
      expect(choices.types, {BookType.manga: _ltr, null: _rtl});
      expect(choices.series, {'S': _vertical});

      container.read(bookReadingModesProvider.notifier).resetTypes();
      final after = start().read(bookReadingModesProvider);
      expect(after.types, isEmpty);
      expect(after.series, {'S': _vertical});
    });
  });

  test('names of the types in both languages', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(
      [for (final type in BookType.values) fr.bookReadingUseForType(type.name)],
      [
        'Utiliser pour tous les mangas',
        'Utiliser pour tous les webtoons',
        'Utiliser pour tous les manhwas',
        'Utiliser pour tous les manhuas',
        'Utiliser pour toutes les BD',
        'Utiliser pour tous les comics',
        'Utiliser pour tous les light novels',
        'Utiliser pour tous les romans',
      ],
    );
    expect(fr.bookReadingFollowType('bd'), 'Revenir au réglage des BD');
    expect(fr.bookReadingFollowType(''), 'Revenir au réglage par défaut');
    final en = lookupAppLocalizations(const Locale('en'));
    for (final type in BookType.values) {
      expect(en.bookReadingUseForType(type.name), isNot(contains('without')), reason: type.name);
      expect(en.bookTypePlural(type.name), isNot(contains('without')), reason: type.name);
    }
  });
}
