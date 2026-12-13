import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/profiles/default_profile.dart';
import 'package:fladder/profiles/tizen_profile.dart';
import 'package:fladder/profiles/web_profile.dart';
import 'package:fladder/profiles/webos_profile.dart';

void main() {
  test('the TV backends get their TV profile', () {
    expect(defaultProfile(PlayerOptions.tizenAvPlay), same(tizenProfile));
    expect(defaultProfile(PlayerOptions.webOsVideo), same(webOsProfile));
  });

  test('other backends keep the native profile off the web', () {
    for (final player in [PlayerOptions.libMPV, PlayerOptions.libMDK, PlayerOptions.nativePlayer]) {
      final profile = defaultProfile(player);
      expect(profile, isNot(same(webProfile)));
      expect(profile, isNot(same(tizenProfile)));
      expect(profile, isNot(same(webOsProfile)));
    }
  });

  test('web and TV profiles deliver every text subtitle externally and burn in image subtitles', () {
    for (final profile in [webProfile, tizenProfile, webOsProfile]) {
      final methods = {for (final sub in profile.subtitleProfiles!) sub.format: sub.method};
      expect(methods, {
        'vtt': SubtitleDeliveryMethod.$external,
        'webvtt': SubtitleDeliveryMethod.$external,
        'srt': SubtitleDeliveryMethod.$external,
        'subrip': SubtitleDeliveryMethod.$external,
        'ass': SubtitleDeliveryMethod.$external,
        'ssa': SubtitleDeliveryMethod.$external,
        'pgssub': SubtitleDeliveryMethod.encode,
        'dvdsub': SubtitleDeliveryMethod.encode,
      });
    }
  });

  test('TV profiles keep the web audio profiles for music', () {
    final webAudio = webProfile.directPlayProfiles!.where((p) => p.type == DlnaProfileType.audio).toList();
    for (final profile in [tizenProfile, webOsProfile]) {
      expect(profile.directPlayProfiles!.where((p) => p.type == DlnaProfileType.audio).toList(), webAudio);
    }
  });
}
