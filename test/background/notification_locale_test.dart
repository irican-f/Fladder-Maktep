import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/background/update_notifications_worker.dart';

void main() {
  test("the app's language, else the phone's, else English", () {
    expect(notificationLocale(const Locale('de'), device: const Locale('fr', 'FR')).languageCode, 'de');
    expect(notificationLocale(null, device: const Locale('fr', 'FR')).languageCode, 'fr');
    expect(notificationLocale(null, device: const Locale('und')), const Locale('en'));
  });

  testWidgets('asked of the system', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('fr', 'CA');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    expect(notificationLocale(null, device: tester.platformDispatcher.locale).languageCode, 'fr');
  });
}
