import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations_en.dart';
import 'package:fladder/l10n/generated/app_localizations_fr.dart';
import 'package:fladder/models/items/media_streams_model.dart';
import 'package:fladder/models/playback/live_tv_playback_model.dart';
import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/providers/jellybot_admin_provider.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/live_tv_opening_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/wrappers/media_control_wrapper.dart';
import 'package:fladder/wrappers/players/base_player.dart';
import 'package:fladder/wrappers/players/player_states.dart';

import '../../regressions/support/harness.dart';

/// Keeps what it was asked to play.
class _Player extends BasePlayer {
  final _states = StreamController<PlayerState>.broadcast();
  final played = <String>[];
  final headers = <Map<String, String>>[];

  @override
  bool canSendHeaders = false;

  @override
  bool wantsRelay = false;

  @override
  Stream<PlayerState> get stateStream => _states.stream;

  void die() {
    lastState = lastState.update(error: true, playing: false, errorMessage: 'network');
    _states.add(lastState);
  }

  @override
  Future<void> loadVideo(
    String url,
    bool play, {
    Duration startPosition = Duration.zero,
    bool isLiveStream = false,
  }) async {
    played.add(url);
    headers.add(takeHeaders());
    lastState = lastState.update(playing: true, buffering: false, error: false);
    _states.add(lastState);
  }

  @override
  Future<void> init(VideoPlayerSettingsModel settings, {bool lowResourceMode = false}) async {}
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

typedef _Answer = ({int status, String body, String type});

_Answer _link(String url) => (status: 200, body: jsonEncode({'source': 'x', 'url': url}), type: 'application/json');
const _Answer _noSource = (status: 503, body: '{"error":"No playable stream"}', type: 'application/json');

LiveTvChannelDto _channel(String id, {String streamUrl = ''}) =>
    LiveTvChannelDto(id: id, name: id, streamUrl: streamUrl);

void main() {
  setUpBench();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
    'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
    (_) async => const StandardMessageCodec().encodeMessage([null]),
  );

  late HttpServer server;
  late ProviderContainer container;
  late _Player player;
  late List<String> asked;

  /// What `/stream` answers, by channel id. One without an answer waits for good.
  late Map<String, FutureOr<_Answer>> answers;

  LiveTvOpening opening() => container.read(liveTvOpeningProvider.notifier);

  setUp(() async {
    asked = [];
    answers = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      asked.add('${request.uri}');
      final id = request.uri.pathSegments.reversed.skip(1).first;
      final answer = await (answers[id] ?? Completer<_Answer>().future);
      request.response
        ..statusCode = answer.status
        ..headers.set('content-type', answer.type)
        ..write(answer.body);
      await request.response.close();
    });
    SharedPreferences.setMockInitialValues({});
    FladderConfig.fromJson({'jellybotBaseUrl': 'http://127.0.0.1:${server.port}', 'liveTvLinkPatienceSeconds': 1});
    player = _Player();
    MediaControlsWrapper.playerForTest = () => player;
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance()),
        syncProvider.overrideWith((ref) => NoSync()),
      ],
    );
    await container.read(videoPlayerProvider.notifier).init();
  });

  tearDown(() async {
    MediaControlsWrapper.playerForTest = null;
    container.dispose();
    await server.close(force: true);
    FladderConfig.fromJson({});
  });

  test('the link is asked when the channel is opened, and that one plays', () async {
    answers['a'] = _link('http://site/a.m3u8');
    expect(asked, isEmpty);
    final result = opening().open(_channel('a', streamUrl: 'http://old'));
    expect(container.read(liveTvOpeningProvider), 'a');
    expect(await result, LiveTvOpened.playing);
    expect(container.read(liveTvOpeningProvider), isNull);
    expect(asked, ['/api/live-tv/channels/a/stream']);
    expect(player.played, ['http://site/a.m3u8']);
    expect(container.read(liveTvMemoriesProvider).recent, ['a']);
  });

  test('a player that can send headers says so, and sends the Referer of that link only', () async {
    player.canSendHeaders = true;
    answers
      ..['a'] = (
        status: 200,
        body: jsonEncode({'url': 'http://site/a', 'referer': 'http://player/'}),
        type: 'application/json',
      )
      ..['b'] = _link('http://site/b');
    await opening().open(_channel('a'));
    await opening().open(_channel('b'));
    expect(asked.first, '/api/live-tv/channels/a/stream?canSendReferer=true');
    expect(player.headers.first['Referer'], 'http://player/');
    expect(player.headers.first['User-Agent'], startsWith('Mozilla/5.0'));
    expect(player.headers.last, isEmpty);
  });

  test('a browser asks JellyBot to relay what it cannot open', () async {
    player.wantsRelay = true;
    answers['a'] = _link('http://jellybot/relay/a');
    await opening().open(_channel('a'));
    expect(asked, ['/api/live-tv/channels/a/stream?relay=true']);
    expect(player.played, ['http://jellybot/relay/a']);
  });

  test('the player gets the logo of the channel, as it does for a film', () async {
    answers
      ..['a'] = _link('http://site/a')
      ..['b'] = _link('http://site/b');
    await opening().open(const LiveTvChannelDto(id: 'a', name: 'a', iconUrl: 'http://logo/a.png'));
    expect(container.read(playBackModel)?.item.getPosters?.logo?.path, 'http://logo/a.png');
    await opening().open(_channel('b'));
    expect(container.read(playBackModel)?.item.getPosters?.logo, isNull);
  });

  test('a late answer is ignored once another channel is chosen', () async {
    final late = Completer<_Answer>();
    answers
      ..['a'] = late.future
      ..['b'] = _link('http://site/b');
    final first = opening().open(_channel('a'));
    expect(await opening().open(_channel('b')), LiveTvOpened.playing);
    late.complete(_link('http://site/a'));
    expect(await first, LiveTvOpened.superseded);
    expect(player.played, ['http://site/b']);
    expect(container.read(liveTvMemoriesProvider).recent, ['b']);
  });

  test('several in a row while one plays: only the last one plays, whatever was loading', () async {
    for (final id in ['a', 'b', 'c', 'd']) {
      answers[id] = _link('http://site/$id');
    }
    expect(await opening().open(_channel('a')), LiveTvOpened.playing);
    final b = opening().open(_channel('b'));
    // Its link is there, and it is loading.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final c = opening().open(_channel('c'));
    final d = opening().open(_channel('d'));
    expect(await Future.wait([b, c, d]), [LiveTvOpened.superseded, LiveTvOpened.superseded, LiveTvOpened.playing]);
    expect(player.played.last, 'http://site/d');
    expect(player.played, isNot(contains('http://site/c')));
    expect((container.read(playBackModel) as LiveTvPlaybackModel).channel.id, 'd');
  });

  test('the player was left, or the page is gone: nothing starts', () async {
    final late = Completer<_Answer>();
    answers
      ..['a'] = late.future
      ..['b'] = _link('http://site/b');
    final result = opening().open(_channel('a'));
    await container.read(videoPlayerProvider.notifier).userStop();
    late.complete(_link('http://site/a'));
    expect(await result, LiveTvOpened.superseded);
    expect(await opening().open(_channel('b'), stillWanted: () => false), LiveTvOpened.superseded);
    expect(player.played, isEmpty);
    // Left while it loads.
    expect(await opening().open(_channel('b'), stillWanted: () => player.played.isEmpty), LiveTvOpened.superseded);
    expect(player.played, hasLength(1));
    expect(container.read(playBackModel), isNull);
    expect(container.read(liveTvMemoriesProvider).recent, isEmpty);
  });

  test('503: a message in plain words, no crash, and what plays goes on', () async {
    answers
      ..['a'] = _link('http://site/a')
      ..['b'] = _noSource;
    await opening().open(_channel('a'));
    final opened = await opening().open(_channel('b', streamUrl: 'http://old'));
    expect(opened, LiveTvOpened.unavailable);
    expect(opened.message(AppLocalizationsFr()), startsWith("Cette chaîne n'est pas disponible pour le moment."));
    expect(opened.message(AppLocalizationsEn()), startsWith('This channel is not available right now.'));
    expect(player.played, ['http://site/a']);
    expect((container.read(playBackModel) as LiveTvPlaybackModel).channel.id, 'a');
  });

  test('no answer, an error, or no server at all: another message', () async {
    answers['b'] = (status: 500, body: '', type: 'text/plain');
    expect(await opening().open(_channel('a')), LiveTvOpened.unreachable);
    expect(await opening().open(_channel('b')), LiveTvOpened.unreachable);
    await server.close(force: true);
    final opened = await opening().open(_channel('c'));
    expect(opened, LiveTvOpened.unreachable);
    expect(opened.message(AppLocalizationsFr()), startsWith("La chaîne n'a pas pu s'ouvrir."));
    expect(container.read(liveTvOpeningProvider), isNull);
  });

  for (final (name, answer) in <(String, _Answer)>[
    ('404', (status: 404, body: '', type: 'text/plain')),
    ('its web page', (status: 200, body: '<!DOCTYPE html><html></html>', type: 'text/html')),
  ]) {
    test('an older JellyBot answers $name: the link of the list plays, if there is one', () async {
      answers
        ..['a'] = answer
        ..['b'] = answer;
      expect(await opening().open(_channel('a', streamUrl: 'http://list/a')), LiveTvOpened.playing);
      expect(player.played, ['http://list/a']);
      expect(await opening().open(_channel('b')), LiveTvOpened.unavailable);
    });
  }

  test('the page of the TV source is offered only by a JellyBot that has one', () async {
    for (final (answer, hasOne) in <(_Answer, bool)>[
      ((status: 200, body: '{"baseUrl":"http://tv"}', type: 'application/json'), true),
      ((status: 404, body: '', type: 'text/plain'), false),
      ((status: 200, body: '<!DOCTYPE html>', type: 'text/html'), false),
    ]) {
      answers['settings'] = answer;
      expect(await container.refresh(jellybotHasLiveTvSourceProvider.future), hasOne);
    }
  });

  test('a dead link is asked again once; dead again at once, the error shows', () async {
    answers['a'] = (status: 200, body: jsonEncode({'id': 'abc', 'url': 'http://site/1'}), type: 'application/json');
    await opening().open(_channel('a'));
    answers['a'] = _link('http://site/2');
    player.die();
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(player.played, ['http://site/1', 'http://site/2']);
    expect(asked, ['/api/live-tv/channels/a/stream', '/api/live-tv/channels/a/stream?died=abc']);
    expect(container.read(mediaPlaybackProvider).errorPlaying, isFalse);
    player.die();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(player.played, hasLength(2));
    expect(container.read(mediaPlaybackProvider).errorPlaying, isTrue);
  });

  test('a dead link, and no other: the error shows', () async {
    answers['a'] = _link('http://site/1');
    await opening().open(_channel('a'));
    answers['a'] = _noSource;
    player.die();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(player.played, hasLength(1));
    expect(container.read(mediaPlaybackProvider).errorPlaying, isTrue);
  });
}
