import 'package:html/dom.dart';
import 'package:html/parser.dart';

const _tagBody = r'''(?:"[^"<]*"|'[^'<]*'|[^'"<>])*''';
final _selfClosed = RegExp('<([A-Za-z][\\w:.-]*)((?:"[^"<]*"|\'[^\'<]*\'|[^\'"<>])*?)/>');
final _tag = RegExp('<(/?)([A-Za-z][\\w:.-]*)($_tagBody)>');
final _mobiTag = RegExp(r'</?mbp:[^>]*>', caseSensitive: false);
final _id = RegExp(r'''\s(?:id|name)\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)''', caseSensitive: false);

const _void = {
  'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta', 'param', 'source', 'track', 'wbr', //
};

/// Parses XHTML the lenient way. HTML has no self-closed `<a/>` or `<title/>`: left as is, they would swallow what
/// follows.
DocumentFragment parseLenient(String markup) => parseFragment(
  markup.replaceAll(_mobiTag, '').replaceAllMapped(_selfClosed, (match) {
    final name = match[1]!;
    return _void.contains(name.toLowerCase()) ? '<$name${match[2]}>' : '<$name${match[2]}></$name>';
  }),
);

/// Name without its prefix: `opf:item` is an `item`.
String localName(Element element) => (element.localName ?? '').split(':').last.toLowerCase();

/// Descendants of [root] called [name], in document order.
Iterable<Element> elementsNamed(Node root, String name) sync* {
  for (final child in root.nodes) {
    if (child is Element) {
      if (localName(child) == name) {
        yield child;
      }
      yield* elementsNamed(child, name);
    }
  }
}

String? attribute(Element element, String name) {
  for (final entry in element.attributes.entries) {
    if (entry.key.toString().toLowerCase().split(':').last == name) {
      return entry.value;
    }
  }
  return null;
}

final _spaces = RegExp(r'\s+');
String cleanText(String text) => text.replaceAll(_spaces, ' ').trim();

/// Without its comments, in one pass whatever they look like. One that never ends only loses its mark: what follows is
/// more likely text than comment.
String dropComments(String text, String open, String close) {
  var start = text.indexOf(open);
  if (start < 0) {
    return text;
  }
  final kept = StringBuffer();
  var from = 0;
  while (start >= 0) {
    final end = text.indexOf(close, start + open.length);
    if (end < 0) {
      break;
    }
    kept.write(text.substring(from, start));
    from = end + close.length;
    start = text.indexOf(open, from);
  }
  kept.write(text.substring(from).replaceAll(open, ''));
  return kept.toString();
}

final _bodyStart = RegExp('<body($_tagBody)>', caseSensitive: false);
final _headEnd = RegExp(r'</head\s*>', caseSensitive: false);

/// The inside of the body, the tag that opens it, and what comes before it.
({String head, String tag, String markup}) bodyOf(String source) {
  final page = dropComments(source, '<!--', '-->');
  final body = _bodyStart.firstMatch(page);
  final headEnd = body?.start ?? _headEnd.firstMatch(page)?.end ?? 0;
  final start = body?.end ?? headEnd;
  final end = page.lastIndexOf('</body');
  return (
    head: page.substring(0, headEnd),
    tag: body == null ? '' : '<div${body[1]}></div>',
    markup: page.substring(start, end > start ? end : page.length),
  );
}

const _cutBefore = {
  'p',
  'div',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'ul',
  'ol',
  'dl',
  'table',
  'blockquote',
  'section',
  'article',
  'hr', //
};
const _neverCut = {'ul', 'ol', 'dl', 'table', 'pre', 'svg', 'script', 'style', 'ruby', 'figure'};

/// Cuts a page into pieces of about [size] characters, between paragraphs, so that a book in one page is never parsed in
/// one go. Tags open at a cut are opened again in the next piece, without their ids.
Iterable<String> splitMarkup(String markup, {int size = 60000}) sync* {
  final open = <({String name, String tag})>[];
  var start = 0;
  var prefix = '';
  for (final match in _tag.allMatches(markup)) {
    final name = match[2]?.toLowerCase();
    if (name == null) {
      continue;
    }
    if (match[1]!.isNotEmpty) {
      final index = open.lastIndexWhere((e) => e.name == name);
      if (index >= 0) {
        open.removeRange(index, open.length);
      }
      continue;
    }

    final isBlock = _cutBefore.contains(name);
    if (isBlock) {
      // A paragraph ends where the next block starts, closed or not.
      final paragraph = open.lastIndexWhere((e) => e.name == 'p');
      if (paragraph >= 0) {
        open.removeAt(paragraph);
      }
    }
    final length = match.start - start;
    if ((isBlock && length >= size || name == 'br' && length >= size * 2) &&
        !open.any((e) => _neverCut.contains(e.name))) {
      yield prefix + markup.substring(start, match.start);
      start = match.start;
      prefix = open.map((e) => e.tag).join();
    }
    if (!_void.contains(name) && !name.startsWith('mbp:') && !match[3]!.endsWith('/')) {
      open.add((name: name, tag: match[0]!.replaceAll(_id, '')));
      if (open.length > 50) {
        open.removeAt(0);
      }
    }
  }
  yield prefix + markup.substring(start);
}

const _maxDepth = 200;
const _closedByNext = {'p', 'li', 'dt', 'dd', 'tr', 'td', 'th'};
const _flat = {'p', 'br', 'hr', 'img', 'a', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6'};

/// A damaged page can open thousands of tags without closing them, too deep to be walked through or drawn. Such a piece
/// only keeps its paragraphs, titles, links and images.
String flattenIfTooDeep(String markup) {
  var depth = 0;
  for (final match in _tag.allMatches(markup)) {
    final name = match[2]?.toLowerCase();
    if (name == null || _void.contains(name) || _closedByNext.contains(name) || match[3]!.endsWith('/')) {
      continue;
    }
    if (match[1]!.isNotEmpty) {
      depth = depth > 0 ? depth - 1 : 0;
    } else if (++depth > _maxDepth) {
      return markup.replaceAllMapped(_tag, (tag) => _flat.contains(tag[2]?.toLowerCase()) ? tag[0]! : '');
    }
  }
  return markup;
}
