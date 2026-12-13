import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/util/tv_platform.dart';

void main() {
  tearDown(() => tvPlatformOverride = null);

  test('Samsung offers AVPlay and MPV, defaulting to AVPlay', () {
    tvPlatformOverride = TvPlatform.tizen;
    expect(PlayerOptions.available, {PlayerOptions.tizenAvPlay, PlayerOptions.libMPV});
    expect(PlayerOptions.platformDefaults, PlayerOptions.tizenAvPlay);
  });

  test('LG offers MPV and webOS, defaulting to MPV', () {
    tvPlatformOverride = TvPlatform.webOs;
    expect(PlayerOptions.available, {PlayerOptions.libMPV, PlayerOptions.webOsVideo});
    expect(PlayerOptions.platformDefaults, PlayerOptions.libMPV);
  });

  test('outside a TV the TV backends are never offered (the VM test host is Android)', () {
    expect(tvPlatform, TvPlatform.none);
    expect(PlayerOptions.available, {PlayerOptions.libMDK, PlayerOptions.libMPV, PlayerOptions.nativePlayer});
    expect(PlayerOptions.platformDefaults, PlayerOptions.libMPV);
  });

  test('a stored TV backend unknown to this build reads as null, keeping the other settings', () {
    final settings = VideoPlayerSettingsModel.fromJson({'playerOptions': 'someFutureBackend', 'bufferSize': 64});
    expect(settings.playerOptions, isNull);
    expect(settings.bufferSize, 64);
  });
}
