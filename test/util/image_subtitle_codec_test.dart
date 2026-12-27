import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/mpv_track_mapping.dart';

void main() {
  test('picture subtitles are told apart from text ones', () {
    for (final codec in ['hdmv_pgs_subtitle', 'dvd_subtitle', 'dvb_subtitle', 'xsub']) {
      expect(isImageSubtitleCodec(codec), isTrue, reason: codec);
    }
    for (final codec in ['subrip', 'ass', 'ssa', 'webvtt', 'mov_text', '']) {
      expect(isImageSubtitleCodec(codec), isFalse, reason: codec);
    }
  });
}
