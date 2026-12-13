import 'package:flutter/widgets.dart';

/// Whole [text] when [expanded], else the first [maxLength] characters plus "…" when cut.
String truncatedBody(String text, {required bool expanded, required int maxLength}) {
  if (expanded || text.length <= maxLength) {
    return text;
  }
  return '${text.substring(0, maxLength)}…';
}

/// Removes the last grapheme (so emoji and accented letters go in one press); empty stays empty.
String removeLastCharacter(String text) => text.characters.skipLast(1).toString();
