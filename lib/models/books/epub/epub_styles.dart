import 'package:fladder/models/books/epub/epub_markup.dart';

/// What a stylesheet may say about an element, once normalised. Everything else is left to the reader.
typedef EpubStyle = ({
  bool? italic,
  bool? bold,

  /// `center`, `right`, or `start` for the ordinary alignments.
  String? align,
  bool? smallCaps,
  bool hidden,
  bool breakBefore,
  bool breakAfter,
});

const noEpubStyle = (
  italic: null,
  bold: null,
  align: null,
  smallCaps: null,
  hidden: false,
  breakBefore: false,
  breakAfter: false,
);

typedef _Rule = ({String tag, String cssClass, String declarations});

final _simpleSelector = RegExp(r'^([A-Za-z][A-Za-z0-9]*|\*)?(?:\.([\w-]+))?$');
final _readMedia = RegExp(r'^@media\s+(?:only\s+)?(?:all|screen)\b(?!.*\bnot\b)', caseSensitive: false);
final _import = RegExp(r'''@import\s+(?:url\(\s*)?["']?([^"')\s;]+)''', caseSensitive: false);

/// Stylesheets this one asks for.
Iterable<String> cssImports(String css) => _import.allMatches(css).map((match) => match[1]!);

/// The rules of a few stylesheets on `tag`, `.class` and `tag.class`. Not a CSS engine: other selectors are ignored.
class EpubStyles {
  final List<_Rule> _rules;
  final _known = <String, String>{};

  EpubStyles(Iterable<String> sheets) : _rules = [for (final sheet in sheets) ..._read(sheet)];

  /// Declarations for an element, the strongest last.
  String declarationsFor(String tag, String? classes) => _known.putIfAbsent('$tag.$classes', () {
    final names = classes == null ? const <String>{} : classes.split(_spaces).toSet();
    final byTag = StringBuffer();
    final byClass = StringBuffer();
    final byBoth = StringBuffer();
    for (final rule in _rules) {
      final anyTag = rule.tag.isEmpty || rule.tag == '*';
      if ((anyTag || rule.tag == tag) && (rule.cssClass.isEmpty || names.contains(rule.cssClass))) {
        (rule.cssClass.isEmpty ? byTag : (anyTag ? byClass : byBoth)).write('${rule.declarations};');
      }
    }
    return '$byTag$byClass$byBoth';
  });

  static final _spaces = RegExp(r'\s+');

  static Iterable<_Rule> _read(String sheet) sync* {
    final css = dropComments(sheet, '/*', '*/');
    var start = 0;
    while (start < css.length) {
      final open = css.indexOf('{', start);
      if (open < 0) {
        return;
      }
      // `@import` and `@charset` end with a semicolon, before the first selector.
      final prelude = css.substring(start, open).split(';').last.trim();
      var depth = 1;
      var end = open + 1;
      while (end < css.length && depth > 0) {
        final char = css.codeUnitAt(end++);
        depth += char == 0x7B ? 1 : (char == 0x7D ? -1 : 0);
      }
      final body = css.substring(open + 1, depth == 0 ? end - 1 : end);
      start = end;
      if (prelude.startsWith('@')) {
        if (_readMedia.hasMatch(prelude)) {
          yield* _read(body);
        }
        continue;
      }
      for (final selector in prelude.split(',')) {
        final match = _simpleSelector.firstMatch(selector.trim());
        if (match != null && match[0]!.isNotEmpty) {
          yield (tag: (match[1] ?? '').toLowerCase(), cssClass: match[2] ?? '', declarations: body);
        }
      }
    }
  }
}

final _boldNumber = RegExp(r'^[6-9]\d\d$');

/// Reads declarations, the last ones winning.
EpubStyle readEpubStyle(String declarations) {
  if (declarations.isEmpty) {
    return noEpubStyle;
  }
  final values = <String, String>{};
  final important = <String, String>{};
  for (final declaration in declarations.split(';')) {
    final colon = declaration.indexOf(':');
    if (colon > 0) {
      final value = declaration.substring(colon + 1).trim().toLowerCase();
      final isImportant = value.contains('!important');
      (isImportant ? important : values)[declaration.substring(0, colon).trim().toLowerCase()] = isImportant
          ? value.replaceAll('!important', '').trim()
          : value;
    }
  }
  values.addAll(important);

  bool isBreak(String side) => const {
    'always',
    'left',
    'right',
    'page',
    'recto',
    'verso',
  }.contains(values['page-break-$side'] ?? values['break-$side']);
  final caps = values['font-variant'] ?? values['font-variant-caps'];
  return (
    italic: switch (values['font-style']) {
      'italic' || 'oblique' => true,
      'normal' => false,
      _ => null,
    },
    bold: switch (values['font-weight']) {
      'bold' || 'bolder' => true,
      'normal' || 'lighter' => false,
      final String weight when int.tryParse(weight) != null => _boldNumber.hasMatch(weight),
      _ => null,
    },
    align: switch (values['text-align']) {
      'center' => 'center',
      'right' || 'end' => 'right',
      'left' || 'start' || 'justify' => 'start',
      _ => null,
    },
    smallCaps: switch (caps) {
      'small-caps' || 'all-small-caps' => true,
      'normal' => false,
      _ => null,
    },
    hidden: values['display'] == 'none' || values['visibility'] == 'hidden',
    breakBefore: isBreak('before'),
    breakAfter: isBreak('after'),
  );
}
