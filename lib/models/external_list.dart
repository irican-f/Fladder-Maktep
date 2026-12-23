import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_addition.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';

/// A ready-made Accueil row: a list Moonbase resolves (`GET /Moonfin/CustomRows/Items?source=&type=&params=`).
/// [mdblist] rows need the server's MDBList key, the others its TMDB key.
class ExternalList {
  final String source;
  final String type;
  final Map<String, String> params;
  final bool mdblist;

  const ExternalList(this.source, this.type, [this.params = const {}, this.mdblist = false]);
}

/// One title of a Moonbase list (`CustomRowItem`), in list order.
class ExternalListItem {
  final String name;

  /// "Movie" or "Series".
  final String type;
  final int? year;
  final String? posterUrl;
  final String? tmdb;
  final String? imdb;
  final String? tvdb;

  const ExternalListItem({
    required this.name,
    required this.type,
    this.year,
    this.posterUrl,
    this.tmdb,
    this.imdb,
    this.tvdb,
  });

  factory ExternalListItem.fromJson(Map<String, dynamic> json) {
    final ids = json['providerIds'] is Map<String, dynamic> ? json['providerIds'] as Map<String, dynamic> : const {};
    String? id(String key) => switch (ids[key]) {
      final String value when value.isNotEmpty => value,
      _ => null,
    };
    return ExternalListItem(
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? 'Movie',
      year: json['productionYear'] as int?,
      posterUrl: posterUrlOf(json['posterUrl'] as String?),
      tmdb: id('Tmdb'),
      imdb: id('Imdb'),
      tvdb: id('Tvdb'),
    );
  }

  /// An entry of the `POST /JellyMaktep/Library/Lookup` body (jellymaktep docs/library-lookup-api.md, 1000 max).
  Map<String, dynamic> toLookupJson() => {'Tmdb': ?tmdb, 'Imdb': ?imdb, 'Tvdb': ?tvdb, 'Type': type};
}

/// Moonbase gives TMDB's poster path (`/abc.jpg`), served by TMDB's image CDN without a key; a full URL stays.
String? posterUrlOf(String? path) => path == null || path.isEmpty
    ? null
    : path.startsWith('/')
    ? 'https://image.tmdb.org/t/p/w342$path'
    : path;

/// A list title and the Jellyfin item that holds it, if any.
typedef ExternalEntry = ({ExternalListItem item, String? itemId});

/// Pairs [items] with the Lookup answer's `Items`, which come back in the same order. A short or missing answer
/// leaves the rest absent.
List<ExternalEntry> entriesFromLookup(List<ExternalListItem> items, Object? json) {
  final answers = json is Map<String, dynamic> ? (json['Items'] ?? json['items']) : null;
  final list = answers is List ? answers : const [];
  return [
    for (final (index, item) in items.indexed)
      (
        item: item,
        itemId: switch (index < list.length ? list[index] : null) {
          final Map<String, dynamic> answer => switch (answer['ItemId'] ?? answer['itemId']) {
            final String id when id.isNotEmpty => id,
            _ => null,
          },
          _ => null,
        },
      ),
  ];
}

enum ExternalAvailability { available, adding, missing }

/// Disponible when Jellyfin has it, en cours d'ajout when one of [additions] not yet ready matches it, else absent.
ExternalAvailability externalAvailabilityOf(ExternalEntry entry, List<AdditionDto> additions) {
  if (entry.itemId != null) {
    return ExternalAvailability.available;
  }
  return additions.any((addition) => isAddingTitle(addition, entry.item))
      ? ExternalAvailability.adding
      : ExternalAvailability.missing;
}

/// JellyBot's additions carry no TMDB id, so an addition matches a list title by its title (case, accents and
/// punctuation ignored) and year when both have one. Ready additions do not count: the lookup sees those.
// ponytail: title match; switch to the TMDB id once JellyBot's AdditionDto carries it.
bool isAddingTitle(AdditionDto addition, ExternalListItem item) {
  final key = titleKey(item.name);
  return key.isNotEmpty &&
      // These lists hold films and series: a manga often shares its anime's title.
      !isBookAddition(addition) &&
      additionStatusOf(addition) != AdditionStatus.ready &&
      titleKey(addition.title ?? '') == key &&
      (addition.year == null || item.year == null || addition.year == item.year);
}

const _accents = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'á': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'í': 'i',
  'ô': 'o',
  'ö': 'o',
  'ó': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ú': 'u',
  'ÿ': 'y',
  'ñ': 'n',
  'œ': 'oe',
  'æ': 'ae',
};
final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// "Le Fabuleux Destin d'Amélie Poulain" → "lefabuleuxdestindameliepoulain".
String titleKey(String title) =>
    title.toLowerCase().split('').where(_wordChar.hasMatch).map((char) => _accents[char] ?? char).join();
