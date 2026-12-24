import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_add_results.dart';

AddTitleDto _title(String key, {String? name, List<String>? former, int? year}) =>
    AddTitleDto(key: key, title: name ?? key, formerKeys: former, year: year, type: AddTitleType.movie);

void main() {
  List<AddResultCard> cards(List<String> keys) =>
      mergeAddResults(const [], [for (final k in keys) _title(k)], frozen: 0);
  String line(List<AddResultCard> cards) => cards.map((c) => c.title.title).join(' ');

  test('the first titles take the order of JellyBot', () => expect(line(cards(['b', 'a'])), 'b a'));

  test('a better title goes after the cards that do not move, and in its place among the others', () {
    final merged = mergeAddResults(cards(['a', 'b', 'c', 'd']), [
      for (final k in ['new', 'd', 'a', 'b', 'c']) _title(k),
    ], frozen: 2);
    expect(line(merged), 'a b new d c');
  });

  test('a title is completed in its card, also under another key, and the card keeps its id', () {
    final merged = mergeAddResults(cards(['x', 'dune:-']), [
      _title('tmdb:1', name: 'Dune (2021)', former: ['dune:-']),
      _title('x'),
    ], frozen: 2);
    expect(line(merged), 'x Dune (2021)');
    expect(merged.map((c) => c.id), ['x', 'dune:-']);
    // Below what is frozen too: the card follows its title.
    final free = mergeAddResults(cards(['x', 'dune:-']), [
      _title('tmdb:1', former: ['dune:-']),
      _title('x'),
    ], frozen: 0);
    expect(free.map((c) => c.id), ['dune:-', 'x']);
  });

  test('two cards that turn out to be one title: neither leaves the screen, the second goes when it is below', () {
    final fresh = [
      _title('tmdb:1', name: 'Dune', former: ['dune:-', 'dune:2021']),
    ];
    expect(line(mergeAddResults(cards(['dune:-', 'dune:2021', 'z']), fresh, frozen: 2)), 'Dune dune:2021');
    expect(line(mergeAddResults(cards(['dune:-', 'dune:2021', 'z']), fresh, frozen: 1)), 'Dune');
  });

  test('a title that splits: the card goes on with the film it showed, whatever the order and the keys', () {
    final shown = mergeAddResults(const [], [
      _title('movie:roi lion:2019', name: 'Le Roi Lion', year: 2019),
    ], frozen: 0);
    final of2019 = _title('movie:tmdb-movie:2', name: 'Le Roi Lion', year: 2019, former: ['movie:roi lion:2019']);
    final of1994 = _title('movie:tmdb-movie:1', name: 'Le Roi Lion', year: 1994, former: ['movie:roi lion:2019']);
    for (final fresh in [
      [of2019, of1994],
      [of1994, of2019],
    ]) {
      for (final frozen in [0, 1]) {
        final merged = mergeAddResults(shown, fresh, frozen: frozen);
        expect(merged.firstWhere((c) => c.id == 'movie:roi lion:2019').title.year, 2019, reason: '$frozen');
        expect(merged.map((c) => c.title.year).toSet(), {2019, 1994});
      }
    }
    // Only the other film is left: the card stays as it was.
    expect(mergeAddResults(shown, [of1994], frozen: 1).map((c) => c.title.year), [2019, 1994]);
  });

  test('its own key goes before the former key of another', () {
    final merged = mergeAddResults(cards(['dune']), [
      _title('dune', name: 'Dune'),
      _title('x', former: ['dune']),
    ], frozen: 1);
    expect(merged.first.title.title, 'Dune');
  });

  test('ids stay unique when a new title takes a key a card once had', () {
    final merged = mergeAddResults(cards(['dune']), [
      _title('tmdb:1', former: ['dune']),
      _title('dune:2'),
    ], frozen: 1);
    final again = mergeAddResults(merged, [_title('tmdb:1'), _title('dune:2'), _title('dune')], frozen: 2);
    expect(again.map((c) => c.id).toSet(), hasLength(3));
  });

  test('where a search stands, older JellyBot included', () {
    expect(addSearchProgressOf(null), AddSearchProgress.complete);
    expect(addSearchProgressOf(const AddSearchResponseDto()), AddSearchProgress.complete);
    expect(addSearchProgressOf(const AddSearchResponseDto(complete: false, searchId: 'a')), AddSearchProgress.running);
    expect(addSearchProgressOf(const AddSearchResponseDto(complete: false)), AddSearchProgress.interrupted);
  });
}
