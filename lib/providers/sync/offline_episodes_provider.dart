import 'package:background_downloader/background_downloader.dart';
import 'package:collection/collection.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/sync_provider.dart';

part 'offline_episodes_provider.g.dart';

/// Offline, the ids of the episodes of [seriesId] that can be played: those on the device. Null while online.
@riverpod
Future<Set<String>?> offlineEpisodes(Ref ref, String seriesId) async {
  if (!ref.watch(offlineStateProvider)) {
    return null;
  }
  final sync = ref.watch(syncProvider.notifier);
  final series = await sync.getSyncedItem(seriesId);
  if (series == null) {
    return const {};
  }
  final items = await sync.getNestedChildren(series);
  return {
    for (final item in items)
      if (item.itemModel is EpisodeModel && item.status == TaskStatus.complete) item.id,
  };
}

/// What "Lire" offers offline: the next episode, or the first one after it that is on the device.
EpisodeModel? nextOnDevice(List<EpisodeModel> episodes, Set<String> onDevice) {
  final next = episodes.nextUp;
  return next == null
      ? null
      : episodes.skip(episodes.indexOf(next)).firstWhereOrNull((episode) => onDevice.contains(episode.id));
}
