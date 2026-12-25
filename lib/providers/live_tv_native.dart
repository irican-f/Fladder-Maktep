import 'package:flutter/services.dart';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/jellybot/live_tv_channels.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/live_tv_opening_provider.dart';
import 'package:fladder/src/video_player_helper.g.dart';
import 'package:fladder/util/localization_helper.dart';

/// The channels for Android's own player, on TV. A guide in which no channel has a programme: it shows a plain list
/// (ChannelListOverlay.kt) instead of the timeline.
TVGuideModel liveTvNativeList(List<LiveTvEntry> entries) => TVGuideModel(
  channels: [
    for (final entry in entries)
      GuideChannel(
        channelId: entry.id,
        name: entry.name,
        logoUrl: entry.logoUrl,
        programs: const [],
        programsLoaded: true,
      ),
  ],
  startMs: 0,
  endMs: 0,
  currentProgram: null,
);

/// A channel chosen in the list of [liveTvNativeList]. False: [id] is not one of JellyBot's. What to tell the user goes
/// back as an error, which the list shows.
Future<bool> openLiveTvFromNative(Ref ref, String id) async {
  final channel = ref.read(jellybotLiveTvChannelsProvider).value?.firstWhereOrNull((channel) => channel.id == id);
  if (channel == null) return false;
  final opened = await ref.read(liveTvOpeningProvider.notifier).open(channel);
  final context = ref.read(localizationContextProvider);
  if (context != null && context.mounted) {
    if (opened.message(context.localized) case final message?) {
      throw PlatformException(code: 'error', message: message);
    }
  }
  return true;
}
