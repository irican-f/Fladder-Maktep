import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/wrappers/players/rtx_super_resolution.dart';

void main() {
  const screen4k = Size(3840, 2160);

  ({String filter, int width, int height})? enlarge(Size video, [Size screen = screen4k]) =>
      rtxSuperResolution(video: video, screen: screen);

  test('a small video is enlarged to the screen, without a forced pixel format', () {
    expect(enlarge(const Size(1280, 720)), (
      filter: 'd3d11vpp=scale=3.0000:scaling-mode=nvidia',
      width: 3840,
      height: 2160,
    ));
  });

  test('a wide film stops at the width of the screen', () {
    expect(enlarge(const Size(1920, 800)), (
      filter: 'd3d11vpp=scale=2.0000:scaling-mode=nvidia',
      width: 3840,
      height: 1600,
    ));
  });

  test('a video as large as the screen, or larger, is left alone', () {
    expect(enlarge(screen4k), isNull);
    expect(enlarge(screen4k, const Size(1920, 1080)), isNull);
  });

  test('an unknown size is left alone', () {
    expect(enlarge(Size.zero), isNull);
    expect(enlarge(const Size(1280, 720), Size.zero), isNull);
  });

  test('is off by default, and changing it makes a new player', () {
    final settings = VideoPlayerSettingsModel.fromJson({});
    expect(settings.rtxSuperResolution, isFalse);
    expect(settings.playerSame(settings.copyWith(rtxSuperResolution: true)), isFalse);
  });
}
