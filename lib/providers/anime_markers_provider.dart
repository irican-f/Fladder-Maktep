import 'dart:convert';
import 'dart:developer';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/episode_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/user_provider.dart';

part 'anime_markers_provider.g.dart';

enum AnimeKind { filler, mixed }

enum AnimeAudio { subbed, dubbed, both }

/// One episode's Moonbase marker. Canon episodes carry no [kind].
class AnimeMarker {
  final AnimeKind? kind;
  final bool recap;
  final AnimeAudio? audio;
  const AnimeMarker({this.kind, this.recap = false, this.audio});

  /// What "Masquer les fillers" hides: filler and recap. Mixed episodes stay, they carry canon.
  bool get hidden => kind == AnimeKind.filler || recap;
}

/// Ids compared the way Moonbase writes them (`Guid.ToString("N")`).
String markerKey(String id) => id.replaceAll('-', '').toLowerCase();

/// Moonbase's `/Moonfin/AnimeMarkers/Series` answer, by episode id. Empty when off, pending or unmatched.
Map<String, AnimeMarker> animeMarkersFromJson(Object? json) {
  if (json is! Map<String, dynamic> || json['enabled'] != true) {
    return const {};
  }
  final episodes = json['episodes'];
  if (episodes is! Map<String, dynamic>) {
    return const {};
  }
  return {
    for (final MapEntry(:key, :value) in episodes.entries)
      if (value is Map<String, dynamic>)
        markerKey(key): AnimeMarker(
          kind: switch (value['kind']) {
            'Filler' => AnimeKind.filler,
            'Mixed' => AnimeKind.mixed,
            _ => null,
          },
          recap: value['recap'] == true,
          audio: switch (value['audio']) {
            'Subbed' => AnimeAudio.subbed,
            'Dubbed' => AnimeAudio.dubbed,
            'SubbedAndDubbed' => AnimeAudio.both,
            _ => null,
          },
        ),
  };
}

/// [episodes] without the [hidden] ones, keeping [keep] (the episode the user picked) whatever it is.
List<T> keptEpisodes<T extends ItemBaseModel>(List<T> episodes, Set<String> hidden, {String? keep}) =>
    hidden.isEmpty ? episodes : episodes.where((e) => e.id == keep || !hidden.contains(markerKey(e.id))).toList();

/// The first episode of [from] that is not [hidden]; [from] is in watch order, starting at the candidate.
T? nextKept<T extends ItemBaseModel>(List<T> from, Set<String> hidden) =>
    from.where((e) => !hidden.contains(markerKey(e.id))).firstOrNull;

/// Moonbase markers of one series, kept for the session (one cheap call per series). No Moonbase, an error or a
/// series it does not know all give an empty map: no badge, no switch. Invalidated with the series page refresh.
@Riverpod(keepAlive: true)
Future<Map<String, AnimeMarker>> animeMarkers(Ref ref, String seriesId) async {
  try {
    // ponytail: raw GET on the Jellyfin ChopperClient, like moonbase_ratings_provider.dart.
    final response = await ref
        .read(jellyApiProvider)
        .api
        .client
        .get<String, String>(Uri.parse('/Moonfin/AnimeMarkers/Series'), parameters: {'seriesId': seriesId});
    if (!response.isSuccessful || response.bodyString.isEmpty) {
      return const {};
    }
    return animeMarkersFromJson(jsonDecode(response.bodyString));
  } catch (e) {
    log('Moonbase anime markers unavailable for $seriesId: $e');
    return const {};
  }
}

/// The JellyMaktep plugin's per-user "Masquer les fillers" list (`/JellyMaktep/Prefs/HideFiller`).
class HideFillerClient {
  final ChopperClient client;
  const HideFillerClient(this.client);

  static const _path = '/JellyMaktep/Prefs/HideFiller';

  /// The masked series ids, or null when the plugin is missing (404).
  Future<Set<String>?> get() async {
    final response = await client.get<String, String>(Uri.parse(_path));
    if (response.statusCode == 404) {
      return null;
    }
    _check(response);
    final json = jsonDecode(response.bodyString);
    final ids = json is Map<String, dynamic> ? (json['SeriesIds'] ?? json['seriesIds']) : null;
    return {
      for (final id in ids is List ? ids : const [])
        if (id is String) markerKey(id),
    };
  }

  Future<void> put(Set<String> seriesIds) async => _check(
    await client.put<String, String>(
      Uri.parse(_path),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'SeriesIds': seriesIds.toList()}),
    ),
  );

  void _check(Response response) {
    if (!response.isSuccessful) {
      throw Exception('JellyMaktep hide-filler request failed (${response.statusCode}): ${response.error}');
    }
  }
}

/// My masked series ids. Null (no plugin, or the server could not answer) hides the switch.
@Riverpod(keepAlive: true)
class HiddenFillerSeries extends _$HiddenFillerSeries {
  HideFillerClient get _client => HideFillerClient(ref.read(jellyApiProvider).api.client);

  @override
  Future<Set<String>?> build() async {
    ref.watch(userProvider.select((user) => user?.id));
    try {
      return await _client.get();
    } catch (e) {
      log('JellyMaktep hide-filler unavailable: $e');
      return null;
    }
  }

  Future<void> toggle(String seriesId) async {
    final current = state.value;
    if (current == null) return;
    final key = markerKey(seriesId);
    final next = current.contains(key) ? ({...current}..remove(key)) : {...current, key};
    await _client.put(next);
    state = AsyncData(next);
  }
}

/// Episode ids (marker keys) hidden in [seriesId]: empty unless the series is masked.
@Riverpod(keepAlive: true)
Future<Set<String>> hiddenEpisodes(Ref ref, String seriesId) async {
  final masked = await ref.watch(hiddenFillerSeriesProvider.future);
  if (masked == null || !masked.contains(markerKey(seriesId))) {
    return const {};
  }
  final markers = await ref.watch(animeMarkersProvider(seriesId).future);
  return {
    for (final MapEntry(:key, :value) in markers.entries)
      if (value.hidden) key,
  };
}

/// [hiddenEpisodes] for building a queue or next-up without blocking playback: offline it takes the last known
/// answer (empty if none) with no request; online it waits at most 3 s, then plays everything.
Future<Set<String>> hiddenEpisodesNow(Ref ref, String seriesId) async {
  final provider = hiddenEpisodesProvider(seriesId);
  if (ref.read(offlineStateProvider)) {
    return ref.read(provider.exists) ? ref.read(provider).value ?? const {} : const {};
  }
  return ref.read(provider.future).timeout(const Duration(seconds: 3), onTimeout: () => const {});
}

/// Series whose hidden episodes the user revealed with "Afficher", for the session.
@Riverpod(keepAlive: true)
class RevealedFillerSeries extends _$RevealedFillerSeries {
  @override
  Set<String> build() => const {};

  void reveal(String seriesId) => state = {...state, markerKey(seriesId)};
}

/// [episodes] as a series list shows them: without the hidden fillers unless the user revealed them.
List<EpisodeModel> watchKeptEpisodes(WidgetRef ref, List<EpisodeModel> episodes) {
  final seriesId = episodes.firstOrNull?.parentId;
  if (seriesId == null || ref.watch(revealedFillerSeriesProvider).contains(markerKey(seriesId))) return episodes;
  return keptEpisodes(episodes, ref.watch(hiddenEpisodesProvider(seriesId)).value ?? const {});
}

/// Jellyfin's next-up with each masked series moved on to its next kept episode (dropped when none is left).
/// One episode request per masked series in the list, none otherwise — resolved concurrently while preserving order.
Future<List<ItemBaseModel>> skipHiddenNextUp(Ref ref, List<ItemBaseModel> nextUp) async {
  if (nextUp.isEmpty) return const [];
  if (!ref.read(offlineStateProvider)) {
    final masked = await ref
        .read(hiddenFillerSeriesProvider.future)
        .timeout(const Duration(seconds: 3), onTimeout: () => null);
    if (masked == null || masked.isEmpty) return nextUp;
  }
  final resolved = await Future.wait(
    nextUp.map((item) async {
      final seriesId = item is EpisodeModel ? item.parentId : null;
      final hidden = seriesId == null ? const <String>{} : await hiddenEpisodesNow(ref, seriesId);
      if (!hidden.contains(markerKey(item.id))) {
        return item;
      }
      try {
        // ponytail: one page of 100 from the hidden episode; a filler run longer than that drops the series.
        final response = await ref
            .read(jellyApiProvider)
            .showsSeriesIdEpisodesGet(seriesId: seriesId, startItemId: item.id, limit: 100, isMissing: false);
        final episodes = EpisodeModel.episodesFromDto(response.body?.items, ref);
        return nextKept(episodes.where((e) => !e.userData.played).toList(), hidden);
      } catch (e) {
        log('Next kept episode unavailable for $seriesId: $e');
        return item;
      }
    }),
  );
  return [for (final item in resolved) ?item];
}
