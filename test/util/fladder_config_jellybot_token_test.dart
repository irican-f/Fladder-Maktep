import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/util/fladder_config.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FladderConfig.fromJson({});
  });

  test('a saved token is stored trimmed and applied at once', () async {
    final prefs = await SharedPreferences.getInstance();
    await FladderConfig.saveJellybotToken(prefs, key: FladderConfig.jellybotAccessTokenIdKey, value: ' id-1 ');
    await FladderConfig.saveJellybotToken(prefs, key: FladderConfig.jellybotAccessTokenKey, value: 'secret');

    expect(prefs.getString(FladderConfig.jellybotAccessTokenIdKey), 'id-1');
    expect(FladderConfig.jellybotAccessTokenId, 'id-1');
    expect(FladderConfig.jellybotAccessToken, 'secret');
  });

  test('an empty value clears the saved token', () async {
    final prefs = await SharedPreferences.getInstance();
    await FladderConfig.saveJellybotToken(prefs, key: FladderConfig.jellybotAccessTokenKey, value: 'secret');
    await FladderConfig.saveJellybotToken(prefs, key: FladderConfig.jellybotAccessTokenKey, value: '  ');

    expect(prefs.containsKey(FladderConfig.jellybotAccessTokenKey), isFalse);
    expect(FladderConfig.jellybotAccessToken, isNull);
  });
}
