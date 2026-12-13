const _named = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'hellip': '…',
  'laquo': '«',
  'raquo': '»',
  'lsquo': '‘',
  'rsquo': '’',
  'ldquo': '“',
  'rdquo': '”',
  'ndash': '–',
  'mdash': '—',
};

final _entity = RegExp(r'&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z]+);');

/// Decodes HTML entities (`&#039;`, `&#x27;`, `&amp;`, `&hellip;`…) in one pass; unknown ones stay as written.
// ponytail: named entities limited to the common ones providers send; add to _named when another shows up.
String decodeHtmlEntities(String text) => text.replaceAllMapped(_entity, (match) {
  final entity = match[1]!;
  if (entity.startsWith('#')) {
    final hex = entity[1] == 'x' || entity[1] == 'X';
    final code = int.tryParse(entity.substring(hex ? 2 : 1), radix: hex ? 16 : 10);
    return code != null && code <= 0x10FFFF ? String.fromCharCode(code) : match[0]!;
  }
  return _named[entity] ?? match[0]!;
});
