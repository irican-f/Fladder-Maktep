import 'package:flutter_test/flutter_test.dart';

import '../../tools/release_manager.dart';

void main() {
  test('TV packages are uploaded under stable names, the webOS path carries the version', () {
    final artifacts = releaseArtifacts('0.13.0');
    expect(artifacts['tizen'], (path: 'build/tv/CineMaktep.wgt', filename: 'CineMaktep-Tizen.wgt'));
    expect(artifacts['webos'], (path: 'build/tv/com.maktep.cine_0.13.0_all.ipk', filename: 'CineMaktep-webOS.ipk'));
  });

  test('existing download keys keep their names, which the in-app updater reads', () {
    final artifacts = releaseArtifacts('0.13.0');
    expect(artifacts['android']!.filename, 'CineMaktep-Android.apk');
    expect(artifacts['windows_installer']!.filename, 'CineMaktep-Windows-Setup.exe');
  });
}
