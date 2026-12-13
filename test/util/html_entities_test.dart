import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/html_entities.dart';

void main() {
  test('decodes numeric and named entities', () {
    expect(decodeHtmlEntities('l&#039;Union &amp; Fate/Zero.&hellip;'), "l'Union & Fate/Zero.…");
    expect(decodeHtmlEntities('&#x27;a&#X27; &laquo;b&raquo;'), "'a' «b»");
  });

  test('decodes once, leaves unknown entities and plain text alone', () {
    expect(decodeHtmlEntities('&amp;#039;'), '&#039;');
    expect(decodeHtmlEntities('&foo; & 100%'), '&foo; & 100%');
    expect(decodeHtmlEntities(''), '');
  });
}
