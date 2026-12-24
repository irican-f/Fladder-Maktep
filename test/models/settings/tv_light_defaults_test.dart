import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/settings/client_settings_model.dart';
import 'package:fladder/util/tv_platform.dart';

void main() {
  tearDown(() => tvPlatformOverride = null);

  test('Samsung and LG start with the light effects, as Android TV; other devices do not', () {
    for (final platform in [TvPlatform.tizen, TvPlatform.webOs]) {
      tvPlatformOverride = platform;
      final settings = ClientSettingsModel.defaultModel();
      expect(settings.backgroundImage, BackgroundType.disabled);
      expect(settings.enableBlurEffects || settings.blurPlaceHolders || settings.dynamicPosterColors, isFalse);
    }
    tvPlatformOverride = TvPlatform.none;
    final settings = ClientSettingsModel.defaultModel();
    expect(settings.backgroundImage, BackgroundType.blurred);
    expect(settings.enableBlurEffects && settings.blurPlaceHolders && settings.dynamicPosterColors, isTrue);
  });

  test('settings saved with the old defaults turn light, chosen ones stay', () {
    tvPlatformOverride = TvPlatform.none;
    final old = ClientSettingsModel.defaultModel().copyWith(posterSize: 1.5);
    tvPlatformOverride = TvPlatform.tizen;
    final light = old.withLightEffectsIfUntouched();
    expect(light.backgroundImage, BackgroundType.disabled);
    expect(light.enableBlurEffects || light.blurPlaceHolders || light.dynamicPosterColors, isFalse);
    expect(light.posterSize, 1.5);
    final chosen = old.copyWith(backgroundImage: BackgroundType.enabled);
    expect(chosen.withLightEffectsIfUntouched(), chosen);
  });
}
