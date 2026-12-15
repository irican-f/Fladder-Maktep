import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;
import 'package:fladder/models/items/mdb_rating.dart';
import 'package:fladder/models/items/movie_model.dart';
import 'package:fladder/models/items/series_model.dart';

MdbRating _r(String source, {double? value, double? score, int? votes}) =>
    MdbRating(source: source, value: value, score: score, votes: votes);

void main() {
  final ratings = [
    _r('imdb', value: 7.8, score: 78, votes: 612000),
    _r('tomatoes', value: 92, score: 92),
    _r('myanimelist', value: 8.9, score: 89),
    _r('metacritic', value: 0, score: 0),
  ];

  group('main score rule', () {
    test('MAL when MDBList has a MAL score (anime), IMDb otherwise', () {
      expect(mainRating(ratings)?.source, 'myanimelist');
      expect(mainRating([_r('imdb', value: 7.8), _r('myanimelist')])?.source, 'imdb');
    });

    test('an Animation title with an empty MAL entry keeps IMDb (Toy Story)', () {
      final toyStory = MovieModel.fromBaseDto(
        const dto.BaseItemDto(name: 'Toy Story', genres: ['Animation'], providerIds: {'Tmdb': '862'}),
        null,
      );
      expect(ratingsKeyOf(toyStory), (type: 'movie', tmdbId: '862'));
      expect(mainRating([_r('imdb', value: 8.3, score: 83), _r('myanimelist', value: 0, score: 0)])?.source, 'imdb');
    });

    test('no main score when neither has one', () {
      expect(mainRating([_r('imdb'), _r('myanimelist')]), isNull);
      expect(mainRating([_r('tomatoes', score: 92)]), isNull);
    });

    test('the TMDB id makes the request key; items without one never fetch', () {
      final series = SeriesModel.fromBaseDto(
        const dto.BaseItemDto(name: 'Frieren', providerIds: {'Tmdb': '209867'}),
        null,
      );
      final movie = MovieModel.fromBaseDto(const dto.BaseItemDto(name: 'Dune'), null);
      expect(ratingsKeyOf(series), (type: 'show', tmdbId: '209867'));
      expect(ratingsKeyOf(movie), isNull);
    });
  });

  test('display values per source; sources without a score are left out', () {
    expect(_r('tomatoes', value: 92, score: 92).displayValue, '92%');
    expect(_r('tmdb', value: 81, score: 81).displayValue, '8.1');
    expect(_r('letterboxd', value: 4.3, score: 86).displayValue, '4.3');
    expect(_r('metacritic', value: 79, score: 79).displayValue, '79');
    final film = ratings.where((r) => r.source != 'myanimelist').toList();
    expect(scoredRatings(film).map((r) => r.source), ['imdb', 'tomatoes']);
    expect(scoredRatings(ratings).map((r) => r.source), ['myanimelist', 'imdb', 'tomatoes']);
    expect(headerRatings(film).map((r) => r.source), ['imdb', 'tomatoes']);
    expect(headerRatings(ratings).map((r) => r.source), ['myanimelist', 'tomatoes']);
  });
}
