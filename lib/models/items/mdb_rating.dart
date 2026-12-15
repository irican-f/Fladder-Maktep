import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/series_model.dart';

/// One source's score from Moonbase's `/Moonfin/MdbList/Ratings` (MDBList data).
class MdbRating {
  final String source;
  final double? value;
  final double? score;
  final int? votes;
  final String? url;

  const MdbRating({required this.source, this.value, this.score, this.votes, this.url});

  factory MdbRating.fromJson(Map<String, dynamic> json) => MdbRating(
    source: (json['source'] as String? ?? '').toLowerCase(),
    value: (json['value'] as num?)?.toDouble(),
    score: (json['score'] as num?)?.toDouble(),
    votes: (json['votes'] as num?)?.toInt(),
    url: json['url'] as String?,
  );

  /// RT critics' and audience scores, Trakt's, are percentages.
  bool get isPercent => const {'tomatoes', 'popcorn', 'trakt'}.contains(source);

  /// The score as the source shows it (`7.8`, `92%`, `79`), or null when the source has none.
  String? get displayValue {
    final v = value;
    final s = score;
    switch (source) {
      case 'tomatoes' || 'popcorn' || 'trakt':
        final percent = s ?? v;
        return percent == null || percent <= 0 ? null : '${percent.round()}%';
      case 'metacritic':
        final mc = v ?? s;
        return mc == null || mc <= 0 ? null : mc.round().toString();
      case 'letterboxd' || 'rogerebert':
        return v == null || v <= 0 ? null : v.toStringAsFixed(1);
      default:
        // 0-10 sources (imdb, tmdb, metacriticuser, myanimelist); fall back to the 0-100 score.
        final ten = (v != null && v > 0 && v <= 10) ? v : (s != null && s > 0 ? s / 10 : null);
        return ten?.toStringAsFixed(1);
    }
  }

  /// Short name for the source, as shown on posters and cards.
  String get label => switch (source) {
    'imdb' => 'IMDb',
    'tmdb' => 'TMDB',
    'trakt' => 'Trakt',
    'letterboxd' => 'Letterboxd',
    'tomatoes' => 'Rotten Tomatoes',
    'popcorn' => 'Rotten Tomatoes',
    'metacritic' => 'Metacritic',
    'metacriticuser' => 'Metacritic',
    'rogerebert' => 'Roger Ebert',
    'myanimelist' => 'MAL',
    _ => source,
  };

  /// Logo in assets/ratings/, or null for an unknown source.
  String? get logoAsset => switch (source) {
    'imdb' => 'assets/ratings/imdb.svg',
    'tmdb' => 'assets/ratings/tmdb.svg',
    'trakt' => 'assets/ratings/trakt.svg',
    'letterboxd' => 'assets/ratings/letterboxd.svg',
    'tomatoes' => (score ?? value ?? 0) >= 60 ? 'assets/ratings/tomato_fresh.svg' : 'assets/ratings/tomato_rotten.svg',
    'popcorn' => (score ?? value ?? 0) >= 60 ? 'assets/ratings/popcorn_up.svg' : 'assets/ratings/popcorn_down.svg',
    'metacritic' => 'assets/ratings/metacritic.svg',
    'metacriticuser' => 'assets/ratings/metacritic_user.svg',
    'rogerebert' => 'assets/ratings/rogerebert.svg',
    'myanimelist' => 'assets/ratings/mal.svg',
    _ => null,
  };
}

/// What `/Moonfin/MdbList/Ratings` is asked for: `movie` or `show`, and the TMDB id.
typedef RatingsKey = ({String type, String tmdbId});

/// Movies and series with a TMDB id have ratings; anything else never fetches.
RatingsKey? ratingsKeyOf(ItemBaseModel item) {
  final (type, ids) = switch (item) {
    MovieModel m => ('movie', m.providerIds),
    SeriesModel s => ('show', s.providerIds),
    _ => (null, null),
  };
  final tmdbId = _providerId(ids, 'tmdb');
  if (type == null || tmdbId == null) {
    return null;
  }
  return (type: type, tmdbId: tmdbId);
}

String? _providerId(Map<String, dynamic>? ids, String key) {
  final entry = ids?.entries.where((e) => e.key.toLowerCase() == key).firstOrNull;
  final id = entry?.value?.toString();
  return (id == null || id.isEmpty) ? null : id;
}

/// The score users trust: MAL when MDBList has one (it only scores anime there), IMDb otherwise.
/// Data-driven because Jellyfin tags anime "Animation" like any cartoon, with no AniList id.
/// Null when neither has a score.
MdbRating? mainRating(List<MdbRating> ratings) {
  MdbRating? scored(String source) => ratings.where((r) => r.source == source && r.displayValue != null).firstOrNull;
  return scored('myanimelist') ?? scored('imdb');
}

/// Sources that have a score, in the order of the details page's Ratings section.
List<MdbRating> scoredRatings(List<MdbRating> ratings) {
  const order = [
    'imdb',
    'tomatoes',
    'popcorn',
    'metacritic',
    'metacriticuser',
    'letterboxd',
    'tmdb',
    'trakt',
    'rogerebert',
    'myanimelist',
  ];
  final scored = ratings.where((r) => r.displayValue != null && order.contains(r.source)).toList();
  // The main score leads, so MAL comes first for anime.
  final main = mainRating(ratings);
  int rank(MdbRating r) => identical(r, main) ? -1 : order.indexOf(r.source);
  scored.sort((a, b) => rank(a).compareTo(rank(b)));
  return scored;
}

/// The details header's large scores: the main score and RT critics', each only when it has a score.
List<MdbRating> headerRatings(List<MdbRating> ratings) => [
  mainRating(ratings),
  ratings.where((r) => r.source == 'tomatoes' && r.displayValue != null).firstOrNull,
].nonNulls.toList();
