import 'dart:convert';

/// The `type` of the `<source>` for [url] on webOS: HLS for `.m3u8` playlists, MP4 otherwise (webOS sniffs the real
/// container), plus `;mediaOption=` asking the media pipeline to start at [startPosition], which avoids a visible
/// seek after load. A live stream ([isLive]) is HLS too, though few of its addresses say so, unless it names a file.
String webOsSourceType(String url, Duration startPosition, {bool isLive = false}) {
  final path = Uri.tryParse(url)?.path ?? url;
  final mime =
      path.toLowerCase().endsWith('.m3u8') || isLive && !RegExp(r'\.(ts|mp4|mkv|flv)$').hasMatch(path.toLowerCase())
      ? 'application/vnd.apple.mpegurl'
      : 'video/mp4';
  if (startPosition <= Duration.zero) {
    return mime;
  }
  final option = {
    'option': {
      'transmission': {
        'playTime': {'start': startPosition.inMilliseconds},
      },
    },
  };
  // Uri.encodeFull is JS encodeURI, which is what webOS's mediaOption expects.
  return '$mime;mediaOption=${Uri.encodeFull(jsonEncode(option))}';
}
