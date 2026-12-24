import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide ConnectionState;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/playback/direct_playback_model.dart';
import 'package:fladder/models/playback/offline_playback_model.dart';
import 'package:fladder/models/playback/playback_error.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/wrappers/media_control_wrapper.dart';
import 'package:fladder/wrappers/players/base_player.dart';
import 'package:fladder/wrappers/players/player_states.dart';

import '../../regressions/support/fake_jellyfin_server.dart';
import '../../regressions/support/harness.dart';

/// Takes a moment to set up, as mpv does. Asked before that, it plays nothing and says nothing: so did mpv.
class _Player extends BasePlayer {
  final _states = StreamController<PlayerState>.broadcast();
  bool isReady = false;

  /// How long a stream of the server takes to start. Null: it never does.
  Duration? streamStartsAfter;
  String? playing;

  @override
  Stream<PlayerState> get stateStream => _states.stream;

  @override
  Future<void> init(VideoPlayerSettingsModel settings, {bool lowResourceMode = false}) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    isReady = true;
  }

  @override
  Future<void> loadVideo(
    String url,
    bool play, {
    Duration startPosition = Duration.zero,
    bool isLiveStream = false,
  }) async {
    if (isReady) {
      playing = url;
      final startsAfter = url.startsWith('http') ? streamStartsAfter : const Duration(milliseconds: 20);
      if (startsAfter == null) {
        // What Android's player says while it waits: no duration, and a place a hair past the start.
        final place = startPosition + const Duration(milliseconds: 1);
        lastState = lastState.update(playing: false, buffering: true, position: place, buffer: place);
        _states.add(lastState);
        return;
      }
      unawaited(
        Future<void>.delayed(startsAfter, () {
          lastState = lastState.update(playing: true, buffering: false, duration: const Duration(hours: 1));
          _states.add(lastState);
        }),
      );
    }
  }

  @override
  Future<int> setAudioTrack(AudioStreamModel? model, PlaybackModel playbackModel) async => -1;
  @override
  Future<int> setSubtitleTrack(SubStreamModel? model, PlaybackModel playbackModel) async => -1;
  @override
  Widget? videoWidget(Key key, BoxFit fit) => null;
  @override
  Widget? subtitles(bool showOverlay, {GlobalKey? controlsKey}) => null;
  @override
  Future<Uint8List?> takeScreenshot() async => null;
  @override
  Future<void> dispose() async {}
  @override
  Future<void> open(BuildContext context) async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> playOrPause() async {}
  @override
  Future<void> loop(bool loop) async {}
}

class _Network extends ConnectivityStatus {
  _Network(this.initial, {this.isServerThere = true});
  final ConnectionState initial;

  /// What asking the server says.
  final bool isServerThere;

  @override
  ConnectionState build() => initial;
  @override
  Future<void> checkConnectivity({bool immediate = false}) async {
    if (ref.mounted) {
      state = isServerThere ? initial : ConnectionState.offline;
    }
  }

  @override
  Future<void> checkConnectivityThrottled() async {}
}

/// What is on the device.
class _Downloads extends NoSync {
  _Downloads(this.items);
  final List<SyncedItem> items;

  @override
  Future<SyncedItem?> getSyncedItem(String? id) async => items.where((item) => item.id == id).firstOrNull;

  @override
  Future<List<SyncedItem>> getSiblings(SyncedItem syncedItem) async =>
      syncedItem.parentId == null ? [] : items.where((item) => item.parentId == syncedItem.parentId).toList();

  @override
  Future<int> updateItem(SyncedItem syncedItem) async => 1;
}

const serverPatience = Duration(seconds: 3);

void main() {
  setUpBench();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
    'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
    (_) async => const StandardMessageCodec().encodeMessage([null]),
  );

  late Directory disk;
  late ProviderContainer container;

  SyncedItem downloaded(String id, String type, {String? parent}) {
    final folder = Directory('${disk.path}/$id')..createSync();
    final dto = {
      'Id': id,
      'Name': id,
      'Type': type,
      if (type == 'Episode') ...{'SeriesId': 'serie', 'SeriesName': 'Serie', 'ParentIndexNumber': 1, 'IndexNumber': 1},
    };
    final item = SyncedItem(
      id: id,
      parentId: parent,
      userId: 'user',
      path: folder.path,
      videoFileName: '$id.mp4',
      itemModel: ItemBaseModel.fromBaseDto(BaseItemDto.fromJson(jsonDecode(jsonEncode(dto))), null),
    );
    item.videoFile.writeAsStringSync('video');
    return item;
  }

  Future<List<SyncedItem>> start(String url, ConnectionState network, {bool isServerThere = true}) async {
    disk = Directory.systemTemp.createTempSync('offline_playback_test');
    final items = [
      downloaded('film', 'Movie'),
      downloaded('e1', 'Episode', parent: 'saison'),
      downloaded('e2', 'Episode', parent: 'saison'),
      downloaded('titre', 'Audio', parent: 'album'),
    ];
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        syncProvider.overrideWith((ref) => _Downloads(items)),
        connectivityStatusProvider.overrideWith(() => _Network(network, isServerThere: isServerThere)),
      ],
    );
    container.read(userProvider.notifier).loginUser(benchAccount(url));
    container.listen(serverUrlProvider, (_, _) {});
    return items;
  }

  tearDown(() {
    MediaControlsWrapper.playerForTest = null;
    container.dispose();
    disk.deleteSync(recursive: true);
  });

  test('offline, a downloaded film loads into a player that is ready, and is shown', () async {
    final film = (await start('http://127.0.0.1:1', ConnectionState.offline)).first;
    final player = _Player();
    MediaControlsWrapper.playerForTest = () => player;
    // What the play button does.
    await container.read(videoPlayerProvider.notifier).init();
    final model = await container.read(playbackModelHelper).createPlaybackModel(null, film.itemModel);
    expect(model, isA<OfflinePlaybackModel>());
    expect(await container.read(videoPlayerProvider.notifier).loadPlaybackItem(model!, Duration.zero), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(player.playing, film.videoFile.path);
    expect(container.read(mediaPlaybackProvider).preparing, isFalse);
  });

  ItemBaseModel elsewhere(String id) =>
      ItemBaseModel.fromBaseDto(BaseItemDto.fromJson({'Id': id, 'Name': id, 'Type': 'Movie'}), null);

  DirectPlaybackModel streamed(ItemBaseModel item) => DirectPlaybackModel(
    item: item,
    media: Media(url: 'http://server/${item.id}'),
    playbackInfo: const PlaybackInfoResponse(),
    queue: [item],
  );

  /// Plays the stream of [item], as "Direct" does, and waits for what becomes of it.
  Future<_Player> playStreamed(ItemBaseModel item, {Duration? startsAfter}) async {
    final player = _Player()..streamStartsAfter = startsAfter;
    MediaControlsWrapper.playerForTest = () => player;
    await container.read(videoPlayerProvider.notifier).init();
    await container.read(videoPlayerProvider.notifier).loadPlaybackItem(streamed(item), Duration.zero);
    expect(player.playing, 'http://server/${item.id}');
    await Future<void>.delayed(serverPatience + const Duration(seconds: 2));
    return player;
  }

  test('"Direct", then a silent server: the copy on the device takes over', () async {
    final film = (await start('http://127.0.0.1:1', ConnectionState.wifi, isServerThere: false)).first;
    final player = await playStreamed(film.itemModel!);
    expect(player.playing, film.videoFile.path);
    expect(container.read(playBackModel), isA<OfflinePlaybackModel>());
    expect(container.read(mediaPlaybackProvider).errorPlaying, isFalse);
  });

  test('a silent server and nothing on the device: the error card, not an endless wait', () async {
    await start('http://127.0.0.1:1', ConnectionState.wifi, isServerThere: false);
    await playStreamed(elsewhere('ailleurs'));
    final state = container.read(mediaPlaybackProvider);
    expect((state.errorPlaying, state.errorReason, state.preparing), (true, PlaybackErrorReason.network, false));
  });

  test('a stream that is only slow to start is left alone', () async {
    final film = (await start('http://127.0.0.1:1', ConnectionState.wifi)).first;
    final player = await playStreamed(film.itemModel!, startsAfter: serverPatience + const Duration(milliseconds: 500));
    expect(player.playing, 'http://server/film');
    expect(container.read(mediaPlaybackProvider).errorPlaying, isFalse);
  });

  for (final (part, isOnDevice) in [('/PlaybackInfo', true), ('/PlaybackInfo', false), ('/Items/', false)]) {
    test('no answer to $part, ${isOnDevice ? 'on' : 'not on'} the device: the wait ends', () async {
      final server = await FakeJellyfinServer.start();
      addTearDown(server.stop);
      server
        ..setSilent({part})
        ..setAnswer('/Items/film', {'Id': 'film', 'Name': 'film', 'Type': 'Movie'});
      final film = (await start(server.url, ConnectionState.wifi, isServerThere: false)).first;
      final model = await container
          .read(playbackModelHelper)
          .createPlaybackModel(null, isOnDevice ? film.itemModel : elsewhere('Movie1'))
          .timeout(const Duration(seconds: 12));
      expect(model, isOnDevice ? isA<OfflinePlaybackModel>() : isNull);
    });
  }

  for (final (name, hangs) in [('never answers', true), ('refuses', false)]) {
    test('a server that $name, the network still said to be there: film, episode and music from the device', () async {
      final server = await FakeJellyfinServer.start(hangs: hangs);
      addTearDown(server.stop);
      server.setFailing(['/']);
      final items = await start(server.url, ConnectionState.wifi);
      for (final item in items.where((item) => item.id != 'e2')) {
        final model = await container
            .read(playbackModelHelper)
            .createPlaybackModel(null, item.itemModel)
            .timeout(const Duration(seconds: 20), onTimeout: () => null);
        expect(model, isA<OfflinePlaybackModel>(), reason: item.id);
        expect(model!.media?.url, item.videoFile.path);
        if (item.id == 'e1') {
          expect(model.queue.map((e) => e.id), ['e1', 'e2']);
        }
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
