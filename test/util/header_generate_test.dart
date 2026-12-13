import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/header_generate.dart';

void main() {
  test('the app name is ASCII-only in request headers (Jellyfin answers 400 to "Ciné")', () {
    final value = sanitizeHeaderValue('Ciné Maktep');
    expect(value, 'Cine_Maktep');
    expect(RegExp(r'^[\x20-\x7E]*$').hasMatch(value), isTrue);
  });
}
