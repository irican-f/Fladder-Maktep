/// Why playback failed, when the error says so. Drives the one-line reason on the error card.
enum PlaybackErrorReason { server, network, format, unknown }

/// How long an error must go without any progress before the error card shows.
const playbackErrorGrace = Duration(seconds: 3);

/// A buffering player gets longer: a transcode can take several seconds to start.
const playbackErrorBufferingGrace = Duration(seconds: 10);

/// An error is a real failure only when [elapsed] since it reached [grace] and the position has not moved
/// from [positionAtError]. Progress at any time (before or after the card shows) means the player recovered.
bool isPlaybackStuck({
  required Duration positionAtError,
  required Duration position,
  required Duration elapsed,
  Duration grace = playbackErrorGrace,
}) => elapsed >= grace && position == positionAtError;

/// After the card shows, playback recovered only when the position moves forward from [previousPosition] (the
/// last position reported since the error that differs from the error position) while playing and not
/// buffering. A seek reports a single new position, so it never clears the card on its own.
bool hasPlaybackRecovered({
  required Duration? previousPosition,
  required Duration position,
  required bool playing,
  required bool buffering,
}) => playing && !buffering && previousPosition != null && position > previousPosition;

/// Best-effort classification of a backend error message (mpv, browser media error, HTTP client).
PlaybackErrorReason playbackErrorReasonOf(String? message) {
  final text = message?.toLowerCase() ?? '';
  if (text.isEmpty) {
    return PlaybackErrorReason.unknown;
  }
  bool has(List<String> needles) => needles.any(text.contains);
  if (has(['media_err_src_not_supported', 'media_err_decode', 'codec', 'decoder', 'not supported', 'unsupported'])) {
    return PlaybackErrorReason.format;
  }
  if (has([
    'media_err_network',
    'network',
    'timed out',
    'timeout',
    'connection',
    'socket',
    'unreachable',
    'host lookup',
  ])) {
    return PlaybackErrorReason.network;
  }
  if (has(['http error 5', 'server returned 5', 'status code: 5', 'transcod', 'failed to open', 'loading failed'])) {
    return PlaybackErrorReason.server;
  }
  return PlaybackErrorReason.unknown;
}
