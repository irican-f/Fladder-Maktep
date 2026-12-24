import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_add_results.dart';

AddTitleDto _title(String key, {String? name, List<String>? former}) =>
    AddTitleDto(key: key, title: name ?? key, formerKeys: former);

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
