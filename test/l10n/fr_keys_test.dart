import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _loadArb(String path) => jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('every key of app_en.arb exists in app_fr.arb', () {
    final en = _loadArb('lib/l10n/app_en.arb');
    final fr = _loadArb('lib/l10n/app_fr.arb');
    final missing = en.keys.where((key) => !key.startsWith('@') && !fr.containsKey(key)).toList();
    expect(missing, isEmpty, reason: 'missing from app_fr.arb: ${missing.join(', ')}');
  });
}
