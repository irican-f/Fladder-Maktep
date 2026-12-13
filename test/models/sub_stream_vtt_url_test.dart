import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/items/media_streams_model.dart';

SubStreamModel _sub(String? url) => SubStreamModel(
  name: 'French',
  id: '1',
  title: 'French',
  displayTitle: 'French',
  language: 'fre',
  url: url,
  codec: 'ass',
  isDefault: false,
  isExternal: false,
  index: 2,
);

void main() {
  const base = 'http://server/Videos/abc/abc/Subtitles/2/0';

  test('every text delivery URL asks the server for its WebVTT conversion, query kept', () {
    for (final ext in ['ass', 'ssa', 'srt', 'subrip', 'vtt']) {
      expect(_sub('$base/Stream.$ext?ApiKey=k').vttUrl, '$base/Stream.vtt?ApiKey=k', reason: ext);
    }
  });

  test('URLs without a Stream.<ext> ending are left alone', () {
    expect(_sub(null).vttUrl, isNull);
    expect(_sub('').vttUrl, '');
    expect(_sub('http://server/').vttUrl, 'http://server/');
  });
}
