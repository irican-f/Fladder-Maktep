import 'package:fladder/models/items/media_streams_model.dart';

/// Position, among the `<video>` element's `audioTracks`, of the Jellyfin audio stream [wanted], or null when it
/// can't be switched locally: [wanted] is external (not in the file), not one of [streams], or webOS reports a
/// different number of tracks than the file's own audio streams, so positions can't be trusted.
int? webOsAudioTrackPosition(List<AudioStreamModel> streams, AudioStreamModel wanted, int trackCount) {
  if (wanted.isExternal) {
    return null;
  }
  final embedded = streams.where((stream) => !stream.isExternal && stream.index >= 0).toList();
  if (embedded.length != trackCount) {
    return null;
  }
  final position = embedded.indexWhere((stream) => stream.index == wanted.index);
  return position < 0 ? null : position;
}
