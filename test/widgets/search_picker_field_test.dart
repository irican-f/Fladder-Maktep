import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/widgets/shared/search_picker_field.dart';

void main() {
  String label(String name) => name;

  test('matches ignoring case and accents', () {
    expect(matchOptions(['Éloïse', 'Bob', 'ÉLODIE'], 'elo', label), ['Éloïse', 'ÉLODIE']);
    expect(matchOptions(['Éloïse'], 'ELOÏSE', label), ['Éloïse']);
    expect(matchOptions(['François'], 'franc', label), ['François']);
  });

  test('empty query matches nothing', () {
    expect(matchOptions(['Bob'], '  ', label), isEmpty);
  });

  test('stops at the limit', () {
    final names = [for (var i = 0; i < 20; i++) 'user $i'];
    expect(matchOptions(names, 'user', label), hasLength(8));
    expect(matchOptions(names, 'user', label, limit: 3), ['user 0', 'user 1', 'user 2']);
  });

  test('keeps already chosen options so the dropdown can flag them', () {
    final chosen = {'Bob'};
    final matches = matchOptions(['Bob', 'Bobby'], 'bob', label);
    expect(matches, ['Bob', 'Bobby']);
    expect(matches.where(chosen.contains), ['Bob']);
  });
}
