import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/external_list.dart';
import 'package:fladder/models/settings/home_settings_model.dart';

void main() {
  final amelie = ExternalListItem.fromJson({
    'name': "Le Fabuleux Destin d'Amélie Poulain",
    'type': 'Movie',
    'productionYear': 2001,
    'providerIds': {'Tmdb': '194', 'Imdb': 'tt0211915', 'Tvdb': ''},
  });

  test('a Moonbase item reads its ids, an empty id is none', () {
    expect(amelie.toLookupJson(), {'Tmdb': '194', 'Imdb': 'tt0211915', 'Type': 'Movie'});
  });

  test('a TMDB poster path becomes a CDN URL, a full URL stays, none stays none', () {
    expect(posterUrlOf('/k3u.jpg'), 'https://image.tmdb.org/t/p/w342/k3u.jpg');
    expect(posterUrlOf('https://x/y.jpg'), 'https://x/y.jpg');
    expect(posterUrlOf(''), isNull);
    expect(posterUrlOf(null), isNull);
  });

  test('lookup answers pair with items by position; a short or missing answer leaves the rest absent', () {
    final other = ExternalListItem.fromJson({'name': 'Heat', 'type': 'Movie'});
    final entries = entriesFromLookup(
      [amelie, other],
      {
        'Items': [
          {'Tmdb': '194', 'ItemId': 'abc'},
        ],
      },
    );
    expect(entries.map((e) => e.itemId), ['abc', null]);
    expect(entriesFromLookup([amelie], null).single.itemId, isNull);
    expect(
      entriesFromLookup(
        [amelie],
        {
          'items': [
            {'itemId': 'x'},
          ],
        },
      ).single.itemId,
      'x',
    );
  });

  group('availability', () {
    AdditionDto addition(String title, AdditionState state, {int? year}) =>
        AdditionDto(title: title, year: year, state: state);

    test('on Jellyfin wins over a pending addition', () {
      expect(
        externalAvailabilityOf((item: amelie, itemId: 'abc'), [addition('Amelie', AdditionState.waiting)]),
        ExternalAvailability.available,
      );
    });

    test('a pending addition with the same title (accents, case, punctuation aside) is being added', () {
      final pending = [addition("le fabuleux destin d'amelie poulain", AdditionState.downloading, year: 2001)];
      expect(externalAvailabilityOf((item: amelie, itemId: null), pending), ExternalAvailability.adding);
    });

    test('a ready addition, another year or another title leaves it absent', () {
      for (final other in [
        addition("Le Fabuleux Destin d'Amélie Poulain", AdditionState.ready),
        addition("Le Fabuleux Destin d'Amélie Poulain", AdditionState.waiting, year: 2010),
        addition('Amélie', AdditionState.waiting),
      ]) {
        expect(externalAvailabilityOf((item: amelie, itemId: null), [other]), ExternalAvailability.missing);
      }
    });

    test('titles with no letters never match each other', () {
      final empty = ExternalListItem.fromJson({'name': '!!!', 'type': 'Movie'});
      expect(isAddingTitle(addition('???', AdditionState.waiting), empty), isFalse);
    });

    test('non-Latin titles keep their letters', () {
      expect(titleKey('千と千尋の神隠し'), '千と千尋の神隠し');
    });
  });

  test('external rows start hidden, built-in sections shown', () {
    final sorting = UserSettings.fromJson({}).dashboardSorting;
    for (final section in DashboardSorting.values) {
      expect(sorting[section], section.externalList == null, reason: section.name);
    }
    expect(DashboardSorting.defaultSorting, sorting);
  });
}
