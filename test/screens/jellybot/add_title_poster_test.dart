import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';

void main() {
  test('posterInitials takes the first letter or digit of up to two words', () {
    expect(posterInitials('I Want To Eat Your Pancreas'), 'IW');
    expect(posterInitials('Rocky IV'), 'RI');
    expect(posterInitials('  dune  '), 'D');
    expect(posterInitials('(500) Days of Summer'), '5D');
    expect(posterInitials('Élite - saison 2'), 'ÉS');
    expect(posterInitials(''), '');
  });
}
