import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/util/fladder_config.dart';

part 'live_tv_opening_provider.g.dart';

enum LiveTvOpened {
  playing,

  /// No source plays the channel for now.
  unavailable,

  /// JellyBot did not answer.
  unreachable,

  /// Another channel was chosen, or the player was left: nothing to say.
  superseded;

  String? message(AppLocalizations l10n) => switch (this) {
    unavailable => l10n.liveTvChannelUnavailable,
    unreachable => l10n.liveTvChannelUnreachable,
    playing || superseded => null,
  };
}

/// Servers that want a Referer refuse the names mpv and MDK give themselves too.
const _browserUserAgent =
    'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36';

typedef _Link = ({String url, String? referer});

/// Opens channels: asks JellyBot for the link, then plays it. The state is the id of the channel being opened. Only the
/// last one chosen plays, however late the answers come.
@Riverpod(keepAlive: true)
class LiveTvOpening extends _$LiveTvOpening {
  int _turn = 0;
  Future<void> _loading = Future.value();

  /// What JellyBot calls the stream it gave last, by channel.
  final _served = <String?, String?>{};

  @override
  String? build() => null;

  /// [stillWanted] is asked once the link is there: the page may be gone.
  /// [died]: its stream stopped while it played, and JellyBot looks for another.
  Future<LiveTvOpened> open(LiveTvChannelDto channel, {bool Function()? stillWanted, bool died = false}) async {
    // OK pressed twice.
    if (state != null && state == channel.id) return LiveTvOpened.superseded;
    final turn = ++_turn;
    bool isLast() => ref.mounted && turn == _turn && (stillWanted?.call() ?? true);
    state = channel.id;
    try {
      final (link, failure) = await _link(channel, died: died ? _served[channel.id] : null);
      if (!isLast()) return LiveTvOpened.superseded;
      if (link == null) return failure;
      // Two loads at once would end in either order.
      await _loading;
      if (!isLast()) return LiveTvOpened.superseded;
      final load = ref
          .read(videoPlayerProvider.notifier)
          .playLiveTvChannel(
            channel.copyWith(streamUrl: link.url),
            headers: {
              if (link.referer case final referer?) ...{'Referer': referer, 'User-Agent': _browserUserAgent},
            },
          );
      _loading = load.then((_) {}, onError: (_) {});
      final isPlaying = await load;
      if (!isLast()) {
        // The page was left while it loaded: no player will show it.
        if (ref.mounted && turn == _turn) {
          await ref.read(videoPlayerProvider.notifier).stopAndClosePlayer();
        }
        return LiveTvOpened.superseded;
      }
      if (!isPlaying) return LiveTvOpened.unavailable;
      if (channel.id case final id?) {
        ref.read(liveTvMemoriesProvider.notifier).watched(id);
      }
      return LiveTvOpened.playing;
    } finally {
      if (ref.mounted && turn == _turn) {
        state = null;
      }
    }
  }

  /// The player was left: what is on its way must not start it again.
  void cancel() {
    _turn++;
    state = null;
  }

  Future<(_Link?, LiveTvOpened)> _link(LiveTvChannelDto channel, {String? died}) async {
    // An older JellyBot has no such address: the link came with the list.
    (_Link?, LiveTvOpened) fromList() => (_filled(channel.streamUrl, null), LiveTvOpened.unavailable);
    try {
      final response = await ref
          .read(jellybotApiProvider)
          .apiLiveTvChannelsIdStreamGet(
            id: channel.id,
            // Without it JellyBot leaves out the streams this player could not open.
            canSendReferer: ref.read(videoPlayerProvider).canSendHeaders ? true : null,
            relay: ref.read(videoPlayerProvider).wantsRelay ? true : null,
            died: died,
            xJellyfinToken: ref.read(userProvider)?.credentials.token,
          )
          .timeout(FladderConfig.liveTvLinkPatience);
      if (response.body?.id case final id?) {
        _served[channel.id] = id;
      }
      return switch (response.statusCode) {
        404 => fromList(),
        503 => (null, LiveTvOpened.unavailable),
        _ when response.isSuccessful => (_filled(response.body?.url, response.body?.referer), LiveTvOpened.unavailable),
        _ => (null, LiveTvOpened.unreachable),
      };
    } catch (e) {
      log('Live TV link of ${channel.id} not received: ${e.runtimeType}');
      return switch (e) {
        http.ClientException() ||
        IOException() ||
        TimeoutException() ||
        JellybotNotSetUp() => (null, LiveTvOpened.unreachable),
        // An older JellyBot answers an address it does not know with its web page.
        _ => fromList(),
      };
    }
  }

  static _Link? _filled(String? url, String? referer) =>
      url == null || url.isEmpty ? null : (url: url, referer: referer);
}
