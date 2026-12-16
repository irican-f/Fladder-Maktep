import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/anime_markers_provider.dart';

ItemBaseModel ep(String id) => ItemBaseModel(
  name: id,
  id: id,
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: const UserData(),
  canDelete: null,
  canDownload: null,
  jellyType: null,
);

void main() {
  test('parses Moonbase markers: filler and recap hidden, mixed kept, ids normalized', () {
    final markers = animeMarkersFromJson({
      'enabled': true,
      'episodes': {
        'AA': {'kind': 'Filler', 'recap': false, 'audio': 'Subbed'},
        'bb': {'kind': 'Mixed', 'recap': false, 'audio': 'SubbedAndDubbed'},
        'cc': {'kind': 'MangaCanon', 'recap': true, 'audio': null},
        'dd': {'kind': null, 'recap': false, 'audio': 'Dubbed'},
      },
    });
    expect(markers['aa']!.kind, AnimeKind.filler);
    expect(markers['aa']!.audio, AnimeAudio.subbed);
    expect(markers['bb']!.audio, AnimeAudio.both);
    expect(
      {
        for (final e in markers.entries)
          if (e.value.hidden) e.key,
      },
      {'aa', 'cc'},
    );
    expect(markers['dd']!.kind, isNull);
    expect(animeMarkersFromJson({'enabled': false, 'episodes': {}}), isEmpty);
    expect(animeMarkersFromJson('nope'), isEmpty);
  });

  test('filter keeps the picked episode; next kept skips a filler run', () {
    final list = ['e1', 'f2', 'f3', 'e4'].map(ep).toList();
    const hidden = {'f2', 'f3'};
    expect(keptEpisodes(list, hidden).map((e) => e.id), ['e1', 'e4']);
    expect(keptEpisodes(list, hidden, keep: 'f2').map((e) => e.id), ['e1', 'f2', 'e4']);
    expect(keptEpisodes(list, const {}), same(list));
    expect(nextKept(list.sublist(1), hidden)?.id, 'e4');
    expect(nextKept(list.sublist(1, 3), hidden), isNull);
  });

  test('parses the live Moonbase body: canon episodes carry no kind, only recap and audio', () {
    const body =
        '{"enabled":true,"matched":true,"slug":"ace-diamond","title":"Ace of the Diamond","pending":false,'
        '"recapKnown":true,"episodes":{"bf23e4764a8242f3e55c44c9527bdaf8":{"recap":false,"audio":"Subbed"},'
        '"e4c31183019ee1c2444461a19c81e223":{"recap":false,"audio":"Subbed"},'
        '"5cd7429fdd9904a951b32b91256066d8":{"recap":false,"audio":"Subbed"},'
        '"ab544b393c6a3bb1c44b7f99ea0940f1":{"recap":false,"audio":"Subbed"},'
        '"4d0baa41413274c7dcc8d3552486240c":{"recap":false,"audio":"Subbed"}},'
        '"seasons":{"3f871c5fb366d19ef2e8c516536f8e06":{"audio":"Subbed"}},"placement":"below","labelStyle":"full"}';
    final markers = animeMarkersFromJson(jsonDecode(body));
    expect(markers, hasLength(5));
    final e4 = markers[markerKey('ab544b393c6a3bb1c44b7f99ea0940f1')]!;
    expect(e4.kind, isNull);
    expect(e4.recap, isFalse);
    expect(e4.audio, AnimeAudio.subbed);
    expect(e4.hidden, isFalse);
  });
}
