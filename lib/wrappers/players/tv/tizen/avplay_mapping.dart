import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/items/media_streams_model.dart';

/// `setDisplayRect` always takes coordinates on a 1920x1080 screen, whatever the page's size.
const avPlayScreenWidth = 1920;
const avPlayScreenHeight = 1080;

/// One entry of AVPlay's `getTotalTrackInfo()`/`getCurrentStreamInfo()`.
typedef AvPlayTrack = ({int index, String type});

/// AVPlay's AUDIO track indexes in file order. AVPlay's `index` isn't guaranteed positional, so the entries are
/// sorted and their order is what maps to Jellyfin's embedded audio streams.
List<int> avPlayAudioIndexes(Iterable<AvPlayTrack> tracks) =>
    tracks.where((track) => track.type == 'AUDIO').map((track) => track.index).toList()..sort();

/// AVPlay track index to `setSelectTrack('AUDIO', ...)` for [wanted], or null when it has no embedded counterpart.
int? avPlayAudioIndexFor(AudioStreamModel wanted, List<AudioStreamModel> audioStreams, List<int> audioIndexes) {
  final position = audioStreams.where((audio) => !audio.isExternal).toList().indexWhere((a) => a.index == wanted.index);
  return position < 0 ? null : audioIndexes.elementAtOrNull(position);
}

/// Jellyfin stream index of the audio stream AVPlay reports as current, or null when it can't be attributed.
int? streamIndexForAvPlayAudio(int avPlayIndex, List<AudioStreamModel> audioStreams, List<int> audioIndexes) {
  final position = audioIndexes.indexOf(avPlayIndex);
  return position < 0 ? null : audioStreams.where((audio) => !audio.isExternal).elementAtOrNull(position)?.index;
}

/// `setDisplayMethod` value for a Flutter [BoxFit].
String avPlayDisplayMethod(BoxFit fit) => switch (fit) {
  BoxFit.cover || BoxFit.fill => 'PLAYER_DISPLAY_MODE_FULL_SCREEN',
  _ => 'PLAYER_DISPLAY_MODE_LETTER_BOX',
};

/// [rect] (CSS pixels on a page [pageWidth] wide) in AVPlay's 1920x1080 coordinates.
({int x, int y, int width, int height}) avPlayDisplayRect(Rect rect, double pageWidth) {
  final scale = avPlayScreenWidth / pageWidth;
  return (
    x: (rect.left * scale).round(),
    y: (rect.top * scale).round(),
    width: (rect.width * scale).round(),
    height: (rect.height * scale).round(),
  );
}
