/// A user's own review from the JellyMaktep plugin (`/JellyMaktep/Reviews`). Private to its author.
class Review {
  final String itemId;
  final int score;
  final String? comment;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Review({required this.itemId, required this.score, this.comment, this.createdAt, this.updatedAt});

  /// Reads camelCase or PascalCase keys: the plugin's JSON casing is not settled.
  factory Review.fromJson(Map<String, dynamic> json) {
    final comment = _field(json, 'comment') as String?;
    return Review(
      itemId: _field(json, 'itemId')?.toString() ?? '',
      score: (_field(json, 'score') as num?)?.toInt() ?? 0,
      comment: comment == null || comment.trim().isEmpty ? null : comment,
      createdAt: DateTime.tryParse(_field(json, 'createdAt')?.toString() ?? ''),
      updatedAt: DateTime.tryParse(_field(json, 'updatedAt')?.toString() ?? ''),
    );
  }

  /// When the review was last written, for the "Mes critiques" row.
  DateTime? get reviewedAt => updatedAt ?? createdAt;

  /// The comment's first line, or null without a comment.
  String? get firstLine => comment?.trim().split('\n').first;
}

/// `json[key]`, or the same key with a capital first letter.
Object? _field(Map<String, dynamic> json, String key) =>
    json[key] ?? json['${key[0].toUpperCase()}${key.substring(1)}'];

/// `/JellyMaktep/Reviews/Ids`: `[{itemId, score}]` in the plugin's order (score, then title), as an ordered map.
Map<String, int> scoresFromJson(Object? json) => {
  for (final entry in (json is List ? json : const []).whereType<Map<String, dynamic>>())
    if (_field(entry, 'itemId') != null)
      _field(entry, 'itemId').toString(): (_field(entry, 'score') as num?)?.toInt() ?? 0,
};

const reviewMinScore = 1;
const reviewMaxScore = 10;
const reviewMaxComment = 2000;

/// The score's colour band on the 1-10 row: 1-4 low (red), 5-6 mid (yellow), 7-10 high (green).
enum ScoreBand { low, mid, high }

ScoreBand scoreBandOf(int score) => switch (score) {
  <= 4 => ScoreBand.low,
  <= 6 => ScoreBand.mid,
  _ => ScoreBand.high,
};

/// `★ 9`, the user's score as the details button and the posters show it.
String myScoreLabel(int score) => '★ $score';

/// The "Ma note" poster line in text: `★ 9 • IMDb 8.3`, `★ 9` without a main score, the main score alone for an
/// unrated title, null when there is neither. [comment] ("Commentaire") ends the line when the review has one.
String? myScoreLine(int? myScore, {String? mainLabel, String? mainValue, String? comment}) {
  final main = mainValue == null ? null : [mainLabel, mainValue].nonNulls.join(' ');
  final parts = [if (myScore != null) myScoreLabel(myScore), ?main, ?comment];
  return parts.isEmpty ? null : parts.join(' • ');
}
