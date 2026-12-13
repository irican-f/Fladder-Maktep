import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/settings/client_settings_model.dart';
import 'package:fladder/util/tv_platform.dart';

void main() {
  tearDown(() => tvPlatformOverride = null);

  test('desktop and mobile follow the system theme by default', () {
    tvPlatformOverride = TvPlatform.none;
    expect(ClientSettingsModel.defaultModel().themeMode, ThemeMode.system);
  });

  for (final platform in [TvPlatform.tizen, TvPlatform.webOs]) {
    test('$platform defaults to the dark theme', () {
      tvPlatformOverride = platform;
      expect(ClientSettingsModel.defaultModel().themeMode, ThemeMode.dark);
    });
  }
}
