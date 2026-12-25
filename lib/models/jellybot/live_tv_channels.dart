import 'dart:convert';

import 'package:collection/collection.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';

/// The name to show: the sites number their copies, "13EME RUE (1)".
String liveTvDisplayName(String? name) {
  final raw = (name ?? '').trim();
  final shown = raw.replaceFirst(RegExp(r'\s*\(\d+\)$'), '');
  return shown.isEmpty ? raw : shown;
}

const _accents = {
  'a': 'àáâãäå', 'c': 'ç', 'e': 'èéêë', 'i': 'ìíîï', 'n': 'ñ', 'o': 'òóôõö', 'u': 'ùúûü', 'y': 'ýÿ', //
  'ae': 'æ', 'oe': 'œ', 'ss': 'ß',
};
final _plainLetters = {
  for (final MapEntry(key: plain, value: letters) in _accents.entries)
    for (final letter in letters.split('')) letter: plain,
};

/// Case, accents and spaces do not count in a search.
String liveTvSearchKey(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), '')
    .replaceAllMapped(RegExp('[${_plainLetters.keys.join()}]'), (match) => _plainLetters[match[0]]!);

/// A channel as the page shows it. Worked out once for the whole list, never while a tile is built.
class LiveTvEntry {
  final LiveTvChannelDto channel;
  final String id;
  final String name;
  final String searchKey;

  LiveTvEntry._(this.channel, this.name) : id = channel.id ?? '', searchKey = liveTvSearchKey(name);
  factory LiveTvEntry(LiveTvChannelDto channel) => LiveTvEntry._(channel, liveTvDisplayName(channel.name));

  String? get language => switch (channel.language?.trim().toLowerCase()) {
    null || '' => null,
    final code => code,
  };

  String? get logoUrl => switch (channel.iconUrl) {
    null || '' => null,
    final url => url,
  };

  LiveTvChannelCategory get category => switch (channel.category) {
    null || LiveTvChannelCategory.swaggerGeneratedUnknown => LiveTvChannelCategory.other,
    final category => category,
  };
}

/// Every channel that can be opened, in the order of the page: by name, "CANAL 2" before "CANAL 10".
List<LiveTvEntry> liveTvEntriesOf(Iterable<LiveTvChannelDto> channels) =>
    [
      for (final channel in channels)
        if (channel.id != null && channel.isEnabled != false) LiveTvEntry(channel),
    ]..sort(
      (a, b) => switch (compareNatural(a.name.toLowerCase(), b.name.toLowerCase())) {
        0 => a.id.compareTo(b.id),
        final order => order,
      },
    );

/// What is offered as a filter, with how many channels it leaves: never one that leaves none.
typedef LiveTvOption<T> = ({T value, int count});

/// The languages of [entries], [first] ahead, then the ones with the most channels. Empty when no channel has one.
List<LiveTvOption<String>> liveTvLanguagesOf(List<LiveTvEntry> entries, {String? first}) =>
    _countedBy(entries, (entry) => entry.language, first: first);

/// The categories of [entries], the ones with the most channels ahead and "other" last.
List<LiveTvOption<LiveTvChannelCategory>> liveTvCategoriesOf(List<LiveTvEntry> entries) =>
    _countedBy(entries, (entry) => entry.category, last: LiveTvChannelCategory.other);

List<LiveTvOption<T>> _countedBy<T extends Object>(
  List<LiveTvEntry> entries,
  T? Function(LiveTvEntry entry) valueOf, {
  T? first,
  T? last,
}) {
  final counts = <T, int>{};
  for (final entry in entries) {
    if (valueOf(entry) case final value?) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
  }
  int rank(T value) => value == first ? 0 : (value == last ? 2 : 1);
  return [for (final MapEntry(:key, :value) in counts.entries) (value: key, count: value)]..sort(
    (a, b) => switch (rank(a.value).compareTo(rank(b.value))) {
      0 => b.count.compareTo(a.count),
      final order => order,
    },
  );
}

/// The channels left by the filters and the search. Null filters let everything through.
List<LiveTvEntry> liveTvFiltered(
  List<LiveTvEntry> entries, {
  String? language,
  LiveTvChannelCategory? category,
  String query = '',
}) {
  final key = liveTvSearchKey(query);
  return [
    for (final entry in entries)
      if ((language == null || entry.language == language) &&
          (category == null || entry.category == category) &&
          entry.searchKey.contains(key))
        entry,
  ];
}

/// The channels of [ids], in their order. One that is gone for now is only skipped: it may come back.
List<LiveTvEntry> liveTvEntriesById(List<LiveTvEntry> entries, List<String> ids) {
  if (ids.isEmpty) return const [];
  final wanted = ids.toSet();
  final byId = {
    for (final entry in entries)
      if (wanted.contains(entry.id)) entry.id: entry,
  };
  return [for (final id in ids) ?byId[id]];
}

/// What an account chose and watched, kept on the device.
class LiveTvMemory {
  /// Null: never chosen. [everyLanguage]: all of them, on purpose.
  final String? language;
  final LiveTvChannelCategory? category;

  /// Channel ids, the last watched first.
  final List<String> recent;

  /// Channel ids, the last added at the end.
  final List<String> favourites;

  const LiveTvMemory({this.language, this.category, this.recent = const [], this.favourites = const []});

  static const everyLanguage = '';

  LiveTvMemory watched(String id, {required int limit}) =>
      _with(recent: [id, ...recent.where((other) => other != id)].take(limit).toList());

  LiveTvMemory toggleFavourite(String id) => _with(
    favourites: favourites.contains(id) ? favourites.where((other) => other != id).toList() : [...favourites, id],
  );

  LiveTvMemory withFilters({required String? language, required LiveTvChannelCategory? category}) =>
      LiveTvMemory(language: language, category: category, recent: recent, favourites: favourites);

  LiveTvMemory _with({List<String>? recent, List<String>? favourites}) => LiveTvMemory(
    language: language,
    category: category,
    recent: recent ?? this.recent,
    favourites: favourites ?? this.favourites,
  );

  /// The language in use among [languages]: the one chosen, or at first the app's own when channels have it. One that
  /// no channel has any more is no filter.
  String? languageAmong(List<LiveTvOption<String>> languages, {required String appLanguage}) {
    final wanted = language ?? appLanguage;
    return languages.any((option) => option.value == wanted) ? wanted : null;
  }

  String encode() =>
      jsonEncode({'language': ?language, 'category': ?category?.value, 'recent': recent, 'favourites': favourites});

  /// What can't be read counts as nothing kept.
  static LiveTvMemory decode(String? text) {
    if (text == null) return const LiveTvMemory();
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      return LiveTvMemory(
        language: json['language'] as String?,
        category: LiveTvChannelCategory.values.firstWhereOrNull(
          (category) => category.value != null && category.value == json['category'],
        ),
        recent: (json['recent'] as List).cast<String>().toList(),
        favourites: (json['favourites'] as List).cast<String>().toList(),
      );
    } catch (_) {
      return const LiveTvMemory();
    }
  }
}
