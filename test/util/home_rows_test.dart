import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/home_rows.dart';

void main() {
  test('withoutIds removes the given ids and keeps order', () {
    final items = ['a', 'b', 'c', 'd'];

    expect(withoutIds(items, {'b', 'd'}, (e) => e), ['a', 'c']);
  });

  test('bannerItems is resume when there is any, else next up', () {
    expect(bannerItems(['r'], ['n']), ['r']);
    expect(bannerItems(<String>[], ['n']), ['n']);
    expect(bannerItems(<String>[], <String>[]), isEmpty);
  });

  group('pickGenres', () {
    const counts = {'Comédie': 9, 'Action': 7, 'Drame': 5, 'Horreur': 1};

    test('returns count distinct genres from the top count * 2', () {
      final picked = pickGenres(counts, count: 2, seed: 1);

      expect(picked.length, 2);
      expect(picked.toSet().length, 2);
      expect(counts.keys.toSet().containsAll(picked), isTrue);
    });

    test('is stable for the same seed', () {
      expect(pickGenres(counts, count: 2, seed: 1), pickGenres(counts, count: 2, seed: 1));
    });

    test('rotates with the seed', () {
      final first = pickGenres(counts, count: 2, seed: 1).toSet();
      final others = List.generate(20, (seed) => pickGenres(counts, count: 2, seed: seed + 2).toSet());

      expect(others.any((other) => !other.containsAll(first)), isTrue);
    });

    test('only draws from the top count * 2 genres', () {
      const many = {'A': 10, 'B': 9, 'C': 8, 'D': 7, 'E': 1};
      for (var seed = 0; seed < 20; seed++) {
        expect(pickGenres(many, count: 2, seed: seed), isNot(contains('E')));
      }
    });

    test('fewer genres than count returns all of them', () {
      expect(pickGenres({'Action': 3}, count: 3, seed: 0), ['Action']);
    });
  });

  test('in progress: the last played first, whatever the kind; the rest stays in order', () {
    final played = {'film': DateTime(2026, 12, 20), 'book': DateTime(2026, 12, 23), 'song': DateTime(2026, 12, 21)};
    expect(byLastPlayed(['film', 'show', 'song', 'album', 'book'], (e) => played[e]), [
      'book',
      'song',
      'film',
      'show',
      'album',
    ]);
  });
}
