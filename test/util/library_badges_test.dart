import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/util/library_badges.dart';

void main() {
  test('letters only libraries that share a type', () {
    final badges = libraryBadges([
      (id: 'animes', name: 'Animes', type: CollectionType.tvshows),
      (id: 'series', name: 'Series', type: CollectionType.tvshows),
      (id: 'films', name: 'Films', type: CollectionType.movies),
    ]);

    expect(badges, {'animes': 'A', 'series': 'S', 'films': null});
  });

  test('uses two letters, accents uppercased, when same-type libraries share a first letter', () {
    final badges = libraryBadges([
      (id: 'series', name: 'Series', type: CollectionType.tvshows),
      (id: 'seriesVf', name: 'Séries VF', type: CollectionType.tvshows),
    ]);

    expect(badges, {'series': 'SE', 'seriesVf': 'SÉ'});
  });

  test('a single library gets no badge', () {
    final badges = libraryBadges([(id: 'only', name: 'Only', type: CollectionType.movies)]);

    expect(badges, {'only': null});
  });
}
