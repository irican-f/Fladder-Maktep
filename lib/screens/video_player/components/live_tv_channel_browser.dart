import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/jellybot/live_tv_channels.dart';
import 'package:fladder/models/playback/live_tv_playback_model.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/live_tv_opening_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/live_tv/widgets/live_tv_tile.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';

/// The channels of the live TV page, over the video.
Future<void> showLiveTvChannelBrowser(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  clipBehavior: Clip.antiAlias,
  constraints: const BoxConstraints(maxWidth: 1100),
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    minChildSize: 0.3,
    maxChildSize: 0.9,
    builder: (context, scrollController) => LiveTvChannelBrowser(scrollController: scrollController),
  ),
);

/// Same tiles, order and filters as the page, opened on the channel playing. It stays until the one chosen plays.
class LiveTvChannelBrowser extends ConsumerStatefulWidget {
  final ScrollController scrollController;
  const LiveTvChannelBrowser({required this.scrollController, super.key});

  @override
  ConsumerState<LiveTvChannelBrowser> createState() => _LiveTvChannelBrowserState();
}

class _LiveTvChannelBrowserState extends ConsumerState<LiveTvChannelBrowser> {
  static const _padding = 16.0;

  /// Kept while another channel loads: nothing plays for a moment.
  String? _current;
  bool _isPlaced = false;

  Future<void> _open(LiveTvEntry entry) async {
    final opened = await ref.read(liveTvOpeningProvider.notifier).open(entry.channel);
    if (!mounted) return;
    if (opened.message(context.localized) case final message?) {
      FladderSnack.show(message, context: context);
    }
    if (opened == LiveTvOpened.playing) {
      Navigator.of(context).pop();
    }
  }

  void _place(LiveTvGridLayout layout, int index) {
    if (_isPlaced) return;
    _isPlaced = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.scrollController.hasClients) return;
      final row = index ~/ layout.columns;
      final position = widget.scrollController.position;
      position.jumpTo(math.min(math.max(0, row * layout.rowExtent), position.maxScrollExtent));
    });
  }

  @override
  Widget build(BuildContext context) {
    _current =
        ref.watch(playBackModel.select((model) => model is LiveTvPlaybackModel ? model.channel.id : null)) ?? _current;
    final entries = ref.watch(liveTvListedProvider());
    final current = math.max(0, entries.indexWhere((entry) => entry.id == _current));
    final dPad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(_padding, 20, _padding, 12),
          child: Text(context.localized.channelBrowser, style: Theme.of(context).textTheme.titleLarge),
        ),
        Expanded(
          child: entries.isEmpty
              ? Center(child: Text(context.localized.noChannelsAvailable))
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final layout = LiveTvGridLayout.of(context, constraints.maxWidth - _padding * 2);
                    _place(layout, current);
                    return GridView.builder(
                      controller: widget.scrollController,
                      padding: const EdgeInsets.fromLTRB(_padding, 0, _padding, _padding),
                      scrollCacheExtent: dPad ? const ScrollCacheExtent.viewport(1.5) : null,
                      gridDelegate: layout.delegate,
                      itemCount: entries.length,
                      itemBuilder: (context, index) => LiveTvTile(
                        key: ValueKey(entries[index].id),
                        entry: entries[index],
                        layout: layout,
                        isCurrent: entries[index].id == _current,
                        autofocus: dPad && index == current,
                        onOpen: () => _open(entries[index]),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
