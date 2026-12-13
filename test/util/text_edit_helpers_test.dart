import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/text_edit_helpers.dart';

void main() {
  group('truncatedBody', () {
    test('expanded returns the whole text', () {
      expect(truncatedBody('abcdef', expanded: true, maxLength: 3), 'abcdef');
    });

    test('collapsed cuts and appends a single ellipsis', () {
      expect(truncatedBody('abcdef', expanded: false, maxLength: 3), 'abc…');
    });

    test('collapsed short text is untouched', () {
      expect(truncatedBody('ab', expanded: false, maxLength: 3), 'ab');
    });
  });

  group('removeLastCharacter', () {
    test('empty stays empty', () {
      expect(removeLastCharacter(''), '');
    });

    test('removes the last letter', () {
      expect(removeLastCharacter('Café'), 'Caf');
    });

    test('removes a whole emoji grapheme', () {
      expect(removeLastCharacter('a👍'), 'a');
    });
  });
}
