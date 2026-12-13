import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/video_player/components/video_player_options_sheet.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/track_label.dart';

/// "Audio : Japonais" and "Sous-titres : Français | Désactivés", each opening its track list.
class VideoPlayerTrackChips extends ConsumerWidget {
  final VoidCallback? onOpened;

  const VideoPlayerTrackChips({this.onOpened, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streams = ref.watch(playBackModel.select((value) => value?.mediaStreams));
    if (streams == null) {
      return const SizedBox.shrink();
    }
    final locale = Localizations.localeOf(context).languageCode;
    String languageOf(String language, String title, int index, String off) {
      if (index == -1) {
        return off;
      }
      return trackLanguageName(language, locale, fallback: title.trim().isNotEmpty ? title.trim() : null) ??
          context.localized.unknown;
    }

    final audio = streams.currentAudioStream;
    final sub = streams.currentSubStream;
    final hasAudio = streams.audioStreams.any((stream) => stream.index != -1);
    final hasSubs = streams.subStreams.any((stream) => stream.index != -1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        if (hasAudio && audio != null)
          Flexible(
            child: _TrackChip(
              label: context.localized.playerAudioChip(
                languageOf(audio.language, audio.name, audio.index, context.localized.off),
              ),
              onPressed: () {
                onOpened?.call();
                showAudioSelection(context);
              },
            ),
          ),
        if (hasSubs)
          Flexible(
            child: _TrackChip(
              label: context.localized.playerSubtitlesChip(
                sub == null
                    ? context.localized.subtitlesOff
                    : languageOf(sub.language, sub.title, sub.index, context.localized.subtitlesOff),
              ),
              onPressed: () {
                onOpened?.call();
                showSubSelection(context);
              },
            ),
          ),
      ],
    );
  }
}

class _TrackChip extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;

  const _TrackChip({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.black38,
        side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.35)),
      ),
      onPressed: onPressed,
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
