import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/live_tv_channels.dart';

LiveTvChannelDto _channel(String name, {String? id, String? language, LiveTvChannelCategory? category}) =>
    LiveTvChannelDto(id: id ?? name, name: name, language: language, category: category);

List<String> _names(Iterable<LiveTvEntry> entries) => [for (final entry in entries) entry.name];

void main() {
  test('the name shown loses its copy number, and nothing else', () {
    for (final (raw, shown) in [
      ('13EME RUE (1)', '13EME RUE'),
      ('BEIN SPORTS MAX 10 (EVENT ONLY) (7)', 'BEIN SPORTS MAX 10 (EVENT ONLY)'),
      ('BEIN SPORTS MAX 10 (EVENT ONLY)', 'BEIN SPORTS MAX 10 (EVENT ONLY)'),
      ('TVR (BRETAGNE)', 'TVR (BRETAGNE)'),
      ('CANAL+ SPORT 1', 'CANAL+ SPORT 1'),
      ('(3)', '(3)'),
      (null, ''),
    ]) {
      expect(liveTvDisplayName(raw), shown);
    }
  });

  test('by name, 2 before 10, whatever the case; the data stays as it came', () {
    final entries = liveTvEntriesOf([
      _channel('CANAL 10 (1)'),
      _channel('canal 2'),
      _channel('AB1'),
      _channel('A LA CARTE'),
      const LiveTvChannelDto(name: 'no id'),
      const LiveTvChannelDto(id: 'off', name: 'OFF', isEnabled: false),
    ]);
    expect(_names(entries), ['A LA CARTE', 'AB1', 'canal 2', 'CANAL 10']);
    expect(entries.last.channel.name, 'CANAL 10 (1)');
  });

  final entries = liveTvEntriesOf([
    _channel('TF1', language: 'fr', category: LiveTvChannelCategory.general),
    _channel("L'ÉQUIPE", language: 'fr', category: LiveTvChannelCategory.sports),
    _channel('BEIN SPORTS 1', language: 'fr', category: LiveTvChannelCategory.sports),
    _channel('ZDF', language: 'de', category: LiveTvChannelCategory.general),
    _channel('ARD', language: 'de'),
    _channel('RTL', language: 'DE', category: LiveTvChannelCategory.general),
    _channel('SKY', language: 'de', category: LiveTvChannelCategory.cinema),
    _channel('MYSTERE', language: ' '),
  ]);

  test('the search ignores case, accents and spaces, and adds to the filters', () {
    expect(_names(liveTvFiltered(entries, query: 'equipe')), ["L'ÉQUIPE"]);
    expect(_names(liveTvFiltered(entries, query: 'beinsp')), ['BEIN SPORTS 1']);
    expect(_names(liveTvFiltered(entries, language: 'fr', category: LiveTvChannelCategory.sports)), [
      'BEIN SPORTS 1',
      "L'ÉQUIPE",
    ]);
    expect(liveTvFiltered(entries, language: 'fr', query: 'zdf'), isEmpty);
    expect(liveTvFiltered(entries), hasLength(entries.length));
  });

  test('languages: the one of the app first, then the most channels; none when no channel has one', () {
    expect(liveTvLanguagesOf(entries, first: 'fr'), [(value: 'fr', count: 3), (value: 'de', count: 4)]);
    expect(liveTvLanguagesOf(entries, first: 'it').map((option) => option.value), ['de', 'fr']);
    expect(liveTvLanguagesOf(liveTvEntriesOf([_channel('TF1')])), isEmpty);
  });

  test('categories: only the ones of the channels left, "other" last', () {
    expect(liveTvCategoriesOf(liveTvFiltered(entries, language: 'fr')).map((option) => option.value), [
      LiveTvChannelCategory.sports,
      LiveTvChannelCategory.general,
    ]);
    expect(liveTvCategoriesOf(entries).last, (value: LiveTvChannelCategory.other, count: 2));
  });

  group('what the account keeps', () {
    final languages = liveTvLanguagesOf(entries);

    test("the first time the app's language, when channels have it; then the one chosen", () {
      expect(const LiveTvMemory().languageAmong(languages, appLanguage: 'fr'), 'fr');
      expect(const LiveTvMemory().languageAmong(languages, appLanguage: 'it'), isNull);
      expect(const LiveTvMemory(language: 'de').languageAmong(languages, appLanguage: 'fr'), 'de');
      expect(
        const LiveTvMemory(language: LiveTvMemory.everyLanguage).languageAmong(languages, appLanguage: 'fr'),
        isNull,
      );
      expect(const LiveTvMemory(language: 'nl').languageAmong(languages, appLanguage: 'fr'), isNull);
    });

    test('the last watched first, once each, no more than the limit', () {
      var memory = const LiveTvMemory();
      for (final id in ['a', 'b', 'c', 'a', 'd']) {
        memory = memory.watched(id, limit: 3);
      }
      expect(memory.recent, ['d', 'a', 'c']);
    });

    test('a favourite is added, then removed', () {
      final memory = const LiveTvMemory().toggleFavourite('a').toggleFavourite('b');
      expect(memory.favourites, ['a', 'b']);
      expect(memory.toggleFavourite('a').favourites, ['b']);
    });

    test('is read again as it was written; anything else is nothing kept', () {
      final memory = const LiveTvMemory()
          .withFilters(language: 'de', category: LiveTvChannelCategory.sports)
          .watched('a', limit: 5)
          .toggleFavourite('b');
      final read = LiveTvMemory.decode(memory.encode());
      expect((read.language, read.category), ('de', LiveTvChannelCategory.sports));
      expect(
        [read.recent, read.favourites],
        [
          ['a'],
          ['b'],
        ],
      );
      final first = LiveTvMemory.decode(const LiveTvMemory().encode());
      expect((first.language, first.category), (null, null));
      for (final text in [null, '', '[]', '{"recent": 3}']) {
        expect(LiveTvMemory.decode(text).recent, isEmpty);
      }
    });

    test('channels in the order kept; one that is gone is skipped', () {
      expect(_names(liveTvEntriesById(entries, ['ZDF', 'gone', 'ARD'])), ['ZDF', 'ARD']);
    });
  });
}
