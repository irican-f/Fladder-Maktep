import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/reviews/review_model.dart';

void main() {
  group('score colours', () {
    test('1-4 low, 5-6 mid, 7-10 high', () {
      expect(
        [for (var s = 1; s <= 10; s++) scoreBandOf(s)],
        [...List.filled(4, ScoreBand.low), ...List.filled(2, ScoreBand.mid), ...List.filled(4, ScoreBand.high)],
      );
    });
  });

  group('poster line', () {
    test('my score then the main score', () {
      expect(myScoreLine(9, mainLabel: 'IMDb', mainValue: '8.3'), '★ 9 • IMDb 8.3');
    });
    test('my score alone without Moonbase data', () {
      expect(myScoreLine(9), '★ 9');
      expect(myScoreLine(9, mainLabel: 'IMDb', mainValue: '8.4', comment: 'Comment'), '★ 9 • IMDb 8.4 • Comment');
    });
    test('an unrated title shows the main score alone, or nothing', () {
      expect(myScoreLine(null, mainLabel: 'MAL', mainValue: '7.7'), 'MAL 7.7');
      expect(myScoreLine(null), isNull);
    });
  });

  group('plugin JSON', () {
    test('PascalCase scores keep the plugin order', () {
      final scores = scoresFromJson([
        {'ItemId': 'b', 'Score': 9},
        {'ItemId': 'a', 'Score': 6},
      ]);
      expect(scores.keys, ['b', 'a']);
      expect(scores['a'], 6);
    });

    test('a PascalCase review, empty comment as none', () {
      final review = Review.fromJson({'ItemId': 'x', 'Score': 8, 'Comment': ' ', 'UpdatedAt': '2026-12-16T10:00:00Z'});
      expect(review.score, 8);
      expect(review.comment, isNull);
      expect(review.reviewedAt, DateTime.utc(2026, 12, 16, 10));
    });
  });
}
