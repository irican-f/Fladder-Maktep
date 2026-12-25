import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/wrappers/players/tv/webos/webos_source.dart';

void main() {
  test('HLS playlists get the HLS type, everything else mp4', () {
    expect(webOsSourceType('http://s/videos/1/master.m3u8?ApiKey=x', Duration.zero), 'application/vnd.apple.mpegurl');
    expect(webOsSourceType('http://s/Videos/1/stream?Static=true', Duration.zero), 'video/mp4');
  });

  test('a live stream is HLS, whatever its address, unless it names a file', () {
    String type(String url) => webOsSourceType(url, Duration.zero, isLive: true);
    expect(type('http://s/api/hls?token=x'), 'application/vnd.apple.mpegurl');
    expect(type('http://s/live/1.ts'), 'video/mp4');
  });

  test('a start position adds an encoded mediaOption', () {
    final type = webOsSourceType('http://s/Videos/1/stream', const Duration(seconds: 90));
    expect(
      type,
      'video/mp4;mediaOption=%7B%22option%22:%7B%22transmission%22:%7B%22playTime%22:%7B%22start%22:90000%7D%7D%7D%7D',
    );
    expect(
      Uri.decodeFull(type.split(';mediaOption=').last),
      '{"option":{"transmission":{"playTime":{"start":90000}}}}',
    );
  });
}
