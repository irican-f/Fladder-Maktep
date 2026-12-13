import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/items/media_segments_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';

void main() {
  group('"Pour tout" media-segment setting', () {
    test('every type the same: shows that value', () {
      expect(VideoPlayerSettingsModel().segmentSkipForAll, SegmentSkip.askToSkip);
    });

    test('types differ: null, shown as "Personnalisé"', () {
      final settings = VideoPlayerSettingsModel(
        segmentSkipSettings: {...defaultSegmentSkipValues, MediaSegmentType.intro: SegmentSkip.skip},
      );
      expect(settings.segmentSkipForAll, isNull);
    });

    test('setting it updates every type', () {
      final mixed = VideoPlayerSettingsModel(
        segmentSkipSettings: {...defaultSegmentSkipValues, MediaSegmentType.recap: SegmentSkip.none},
      );
      final updated = mixed.withSegmentSkipForAll(SegmentSkip.skip);
      expect(updated.segmentSkipSettings.keys, unorderedEquals(defaultSegmentSkipValues.keys));
      expect(updated.segmentSkipSettings.values, everyElement(SegmentSkip.skip));
      expect(updated.segmentSkipForAll, SegmentSkip.skip);
    });

    test('technical info is off by default', () {
      expect(VideoPlayerSettingsModel().showTechnicalInfo, isFalse);
    });
  });
}
