import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/enum_models.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/sync/offline_episodes_provider.dart';

EpisodeModel _episode(int number, {bool played = false}) => EpisodeModel(
  seriesName: 'Serie',
  season: 1,
  episode: number,
  episodeEnd: null,
  location: ItemLocation.filesystem,
  name: 'E$number',
  id: 'e$number',
  overview: const OverviewModel(),
  parentId: 'serie',
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: UserData(played: played),
  parentImages: null,
  mediaStreams: MediaStreamsModel(versionStreams: []),
);

void main() {
  final episodes = [_episode(1, played: true), _episode(2), _episode(3), _episode(4)];

  for (final (onDevice, offered) in [
    ({'e2', 'e4'}, 'e2'),
    ({'e1', 'e4'}, 'e4'),
    ({'e1'}, null),
    (<String>{}, null),
  ]) {
    test('E1 watched, $onDevice on the device: offline, "Lire" offers $offered', () {
      expect(nextOnDevice(episodes, onDevice)?.id, offered);
    });
  }

  test('no episode, nothing offered', () => expect(nextOnDevice([], {'e1'}), isNull));
}
