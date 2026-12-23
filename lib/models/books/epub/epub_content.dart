import 'dart:convert';

import 'package:html/dom.dart';

import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_drawing.dart';
import 'package:fladder/models/books/epub/epub_formula.dart';
import 'package:fladder/models/books/epub/epub_markup.dart';
import 'package:fladder/models/books/epub/epub_styles.dart';

/// Links and images inside the book are written `epub:<path>#<anchor>`, both parts encoded. A third part marks the link
/// of a note.
const epubScheme = 'epub:';
const _noteMark = 'note';

String epubUrl(String path, [String? anchor, bool isNote = false]) =>
    '$epubScheme${Uri.encodeComponent(path)}${anchor == null ? '' : '#${Uri.encodeComponent(anchor)}'}'
    '${isNote && anchor != null ? '#$_noteMark' : ''}';

({String path, String? anchor, bool isNote})? parseEpubUrl(String url) {
  if (!url.startsWith(epubScheme)) {
    return null;
  }
  final parts = url.substring(epubScheme.length).split('#');
  return (
    path: Uri.decodeComponent(parts.first),
    anchor: parts.length > 1 ? Uri.decodeComponent(parts[1]) : null,
    isNote: parts.length > 2,
  );
}

/// Dropped with everything inside.
const _dropped = {
  'script',
  'style',
  'link',
  'meta',
  'title',
  'head',
  'base',
  'iframe',
  'frame',
  'frameset',
  'embed',
  'video',
  'audio', //
  'source', 'track', 'canvas', 'input', 'button', 'select', 'textarea', 'template', 'noscript', 'param', 'map',
};
const _blocks = {
  'address', 'article', 'aside', 'blockquote', 'center', 'dd', 'div', 'dl', 'dt', 'figcaption', 'figure', 'footer', //
  'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'header', 'hr', 'li', 'main', 'nav', 'ol', 'p', 'pre', 'section', 'table', 'ul',
};

/// The only tags written, with the attributes of [_attributes]. Others give way to their content.
const _kept = {
  ..._blocks,
  'a',
  'abbr',
  'b',
  'bdi',
  'bdo',
  'big',
  'br',
  'caption',
  'cite',
  'code',
  'del',
  'dfn',
  'em',
  'font',
  'i', //
  'ins', 'kbd', 'mark', 'q', 'rp', 'rt', 'ruby', 's', 'samp', 'small', 'span', 'strike', 'strong', 'sub', 'sup',
  'tbody', 'td', 'tfoot', 'th', 'thead', 'tr', 'tt', 'u', 'var',
};
const _attributes = {
  'align',
  'valign',
  'dir',
  'lang',
  'colspan',
  'rowspan',
  'size',
  'start',
  'type',
  'reversed',
  'value',
};

/// Inline styles kept as they are, besides those of [EpubStyle]. The reader decides on colours, fonts and margins; the book
/// keeps what carries meaning.
const _styles = {
  'font-size',
  'text-decoration',
  'text-decoration-line',
  'vertical-align', //
  'white-space', 'direction', 'list-style-type',
};
final _absoluteSize = RegExp(r'\d\s*(?:px|pt|pc|cm|mm|in|vw|vh)', caseSensitive: false);
final _digits = RegExp(r'^\d+$');
final _spaces = RegExp(r'\s+');
final _visible = RegExp(r'[^ \t\r\n\f]');
final _heading = RegExp(r'^h[1-6]$');

String _cleanStyle(String style) {
  final kept = <String>[];
  for (final declaration in style.split(';')) {
    final colon = declaration.indexOf(':');
    if (colon < 0) {
      continue;
    }
    final name = declaration.substring(0, colon).trim().toLowerCase();
    final value = declaration.substring(colon + 1).trim();
    if (_styles.contains(name) && !value.contains('(') && !(name == 'font-size' && _absoluteSize.hasMatch(value))) {
      kept.add('$name:$value');
    }
  }
  return kept.join(';');
}

final _pageNumberClass = RegExp(r'(?:^|\s)(?:page-?(?:num|no|number|break)|pb)[\w-]*(?:\s|$)', caseSensitive: false);

/// `{2}`, `[a]`, `*`, `(3)`: a note mark, unlike a bare number that can be a chapter in a table of contents.
final _noteText = RegExp(r'^\s*(?:[\[({]\s*[\w*†‡]{1,5}\s*[\])}]|[*†‡§]{1,3})\s*$');
final _smallLetters = RegExp(r'[a-zà-öø-ÿœ]+');

/// How heavy a subtree is to lay out, and what cutting it would involve.
class _Measure {
  int cost = 0;
  bool hasBlock = false;
  bool hasBreak = false;
}

/// Turns the nodes of one page into clean blocks, piece after piece.
class EpubContentBuilder {
  /// Finds a file of the book from a link in this page.
  final String? Function(String href) resolve;
  final String path;
  final EpubStyles styles;

  /// Reads another file of the book.
  final String? Function(String path) read;

  /// The body tag, as an empty element: its styles hold for the whole page.
  final Element? body;

  EpubContentBuilder({required this.path, required this.resolve, required this.styles, required this.read, this.body}) {
    if (body != null) {
      _anchorsOf(body!);
      final style = _styleText(_styleOf(body!), null);
      if (style.isNotEmpty) {
        _pageWrapper.add((tag: '<div style="$style">', name: 'div'));
      }
    }
  }

  final _pageWrapper = <({String tag, String name})>[];

  static const _maxCost = 2500;

  /// Cutting a table misaligns its columns, so only when it is really a page layout.
  static const _maxTableCost = 20000;
  static const _imageCost = 1500;

  final blocks = <EpubBlock>[];
  final anchors = <String, int>{};
  final headings = <({String text, int depth, int offset})>[];

  /// Places the note marks of this page lead to.
  final notes = <({int offset, String path, String anchor})>[];

  /// The page says it holds notes, a licence or credits.
  bool isBackMatter = false;
  int length = 0;

  /// Elements that are shown. Dropped and hidden ones are missing.
  final _measures = Map<Element, _Measure>.identity();

  // Block being written.
  var _html = StringBuffer();
  int _text = 0;
  bool _filled = false;
  bool _continues = false;
  bool _breaks = false;
  final _computed = Map<Element, EpubStyle>.identity();

  void add(DocumentFragment piece) {
    _measures.clear();
    _measureAll(piece.nodes);
    _walk(piece.nodes, _pageWrapper);
    _measures.clear();
    _computed.clear();
  }

  EpubStyle _styleOf(Element element) => _computed.putIfAbsent(element, () {
    final own = styles.declarationsFor(element.localName ?? '', element.attributes['class']);
    return readEpubStyle('$own${element.attributes['style'] ?? ''}');
  });

  /// Value of an inherited property around [element].
  T? _inherited<T>(Node? element, T? Function(EpubStyle style) read) {
    for (var node = element; node != null; node = node.parent) {
      final value = node is Element ? read(_styleOf(node)) : null;
      if (value != null) {
        return value;
      }
    }
    return body == null ? null : read(_styleOf(body!));
  }

  String _styleText(EpubStyle style, Element? element) {
    var align = style.align;
    // Said of every paragraph in most books: only worth writing when it undoes something.
    if (align == 'start' && (element == null || (_inherited(element.parent, (e) => e.align) ?? 'start') == 'start')) {
      align = null;
    }
    return [
      if (align != null) 'text-align:$align',
      if (style.italic != null) 'font-style:${style.italic! ? 'italic' : 'normal'}',
      if (style.bold != null) 'font-weight:${style.bold! ? 'bold' : 'normal'}',
    ].join(';');
  }

  /// Printed page numbers and what the book hides, except notes kept for a pop-up.
  bool _isSkipped(Element element) {
    final type = '${attribute(element, 'type') ?? ''} ${element.attributes['role'] ?? ''}'.toLowerCase();
    if ((type.contains('pagebreak') || _pageNumberClass.hasMatch(element.attributes['class'] ?? '')) &&
        cleanText(element.text).length <= 12 &&
        elementsNamed(element, 'img').isEmpty) {
      return true;
    }
    return _styleOf(element).hidden && element.localName != 'aside' && !type.contains('note');
  }

  /// Links can lead to something that isn't shown.
  void _anchorsInside(Element element) {
    _anchorsOf(element);
    element.children.forEach(_anchorsInside);
  }

  static const _backMatter = {
    'footnotes', 'endnotes', 'rearnotes', 'colophon', 'copyright-page', 'index', 'bibliography', 'glossary', //
    'doc-endnotes', 'doc-colophon', 'doc-index', 'doc-bibliography', 'doc-glossary',
  };

  void _readPurpose(Element element) {
    final types = '${attribute(element, 'type') ?? ''} ${element.attributes['role'] ?? ''}'.toLowerCase().split(' ');
    isBackMatter |= types.any(_backMatter.contains) || element.attributes['id'] == 'pg-footer';
  }

  void anchor(String id) => anchors.putIfAbsent(id, () => length + _text);

  _Measure _measureAll(Iterable<Node> nodes) {
    final total = _Measure();
    for (final node in nodes) {
      if (node is Text) {
        total.cost += node.data.length;
      } else if (node is Element && !_dropped.contains(node.localName) && !_isSkipped(node)) {
        final measure = _measureAll(node.nodes);
        _measures[node] = measure;
        if (const {'img', 'image', 'svg'}.contains(node.localName)) {
          measure.cost += _imageCost;
        }
        total.cost += measure.cost;
        total.hasBlock |= measure.hasBlock || _blocks.contains(node.localName);
        total.hasBreak |= measure.hasBreak || node.localName == 'br';
      }
    }
    return total;
  }

  bool _mustSplit(Element element, _Measure measure) =>
      measure.cost > (element.localName == 'table' ? _maxTableCost : _maxCost) &&
      (measure.hasBlock || measure.hasBreak || element.localName == 'table' || element.localName == 'tr') &&
      element.localName != 'svg';

  /// [wrappers] are the opening tags of the elements being split, repeated around each of their blocks.
  void _walk(List<Node> nodes, List<({String tag, String name})> wrappers, {int? listStart}) {
    final run = <Node>[];
    var runCost = 0;
    void flush() {
      if (run.isNotEmpty) {
        _emit(run, wrappers);
        run.clear();
        runCost = 0;
      }
    }

    var number = listStart;
    for (final node in nodes) {
      if (node is Text) {
        run.add(node);
        runCost += node.data.length;
        continue;
      }
      if (node is! Element) {
        continue;
      }
      final name = node.localName!;
      final measure = _measures[node];
      if (measure == null) {
        if (!_dropped.contains(name)) {
          // Among the text before it: its anchors belong there.
          run.add(node);
        }
        continue;
      }
      final style = _styleOf(node);
      _breaks |= style.breakBefore;
      if (wrappers == _pageWrapper && blocks.isEmpty) {
        _readPurpose(node);
      }
      var around = wrappers;
      if (number != null && name == 'li') {
        around = [...wrappers.take(wrappers.length - 1), (tag: '<ol start="$number">', name: 'ol')];
        number++;
      }
      if (_mustSplit(node, measure) || (measure.hasBlock && !_kept.contains(name))) {
        flush();
        _anchorsOf(node);
        if (_heading.hasMatch(name)) {
          _addHeading(node);
        }
        _walk(
          node.nodes,
          _kept.contains(name) ? [...around, (tag: _wrapperTag(node), name: name)] : around,
          listStart: name == 'ol' ? int.tryParse(node.attributes['start'] ?? '') ?? 1 : null,
        );
        _continues = false;
        _breaks |= style.breakAfter;
      } else if (_blocks.contains(name) || measure.hasBlock) {
        flush();
        _emit([node], around);
        _breaks |= style.breakAfter;
      } else {
        run.add(node);
        runCost += measure.cost;
        if (name == 'br' && runCost >= _maxCost ~/ 2) {
          flush();
          _continues = true;
        }
      }
    }
    flush();
  }

  String _wrapperTag(Element element) {
    // The marker of a list item cut in several blocks would be repeated.
    if (element.localName == 'li') {
      return '<li style="list-style-type:none">';
    }
    return _openTag(element);
  }

  void _emit(List<Node> nodes, List<({String tag, String name})> wrappers) {
    _html = StringBuffer();
    _text = 0;
    _filled = false;
    _html.writeAll(wrappers.map((e) => e.tag));
    nodes.forEach(_write);
    _html.writeAll(wrappers.reversed.map((e) => '</${e.name}>'));
    if (_filled) {
      final first = nodes.whereType<Element>().firstOrNull;
      final isHeading = first != null && _heading.hasMatch(first.localName ?? '');
      final size = _text < 1 ? 1 : _text;
      final gap = switch (null) {
        // A new page of the printed book.
        _ when _breaks && blocks.isNotEmpty => 4.0,
        _ when _continues => 0.0,
        _ => isHeading ? 1.8 : 0.8,
      };
      blocks.add(EpubBlock(_html.toString(), size, gap));
      _continues = false;
      _breaks = false;
      length += size;
    }
    _text = 0;
  }

  void _anchorsOf(Element element) {
    for (final name in const ['id', 'name']) {
      final id = element.attributes[name];
      if (id != null && id.isNotEmpty) {
        anchor(id);
      }
    }
  }

  void _addHeading(Element element) {
    final text = cleanText(element.text);
    if (text.isNotEmpty) {
      headings.add((text: text, depth: int.parse(element.localName!.substring(1)), offset: length + _text));
    }
  }

  void _write(Node node) {
    if (node is Text) {
      final text = node.data;
      if (_inherited(node.parent, (style) => style.smallCaps) ?? false) {
        // The renderer has no small capitals.
        text.splitMapJoin(
          _smallLetters,
          onMatch: (match) {
            _html.write('<span style="font-size:0.8em">${htmlEscape.convert(match[0]!.toUpperCase())}</span>');
            return '';
          },
          onNonMatch: (other) {
            _html.write(htmlEscape.convert(other));
            return '';
          },
        );
      } else {
        _html.write(htmlEscape.convert(text));
      }
      _text += text.replaceAll(_spaces, ' ').length;
      _filled |= _visible.hasMatch(text);
      return;
    }
    if (node is! Element) {
      return;
    }
    if (!_measures.containsKey(node)) {
      if (!_dropped.contains(node.localName)) {
        _anchorsInside(node);
      }
      return;
    }
    final name = node.localName!;
    _anchorsOf(node);
    if (_heading.hasMatch(name)) {
      _addHeading(node);
    }
    switch (name) {
      case 'img' || 'image':
        _writeImage(node);
      case 'svg':
        _writeSvg(node);
      case 'math':
        _html.write(formulaHtml(node));
        _text += cleanText(node.text).length;
        _filled = true;
      case 'br' || 'hr':
        _html.write('<$name>');
        _filled |= name == 'hr';
      case _ when _kept.contains(name):
        _html.write(_openTag(node));
        node.nodes.forEach(_write);
        _html.write('</$name>');
      default:
        node.nodes.forEach(_write);
    }
  }

  String _openTag(Element element) {
    final tag = StringBuffer('<${element.localName}');
    void write(String name, String value) => tag.write(' $name="${htmlEscape.convert(value)}"');
    for (final MapEntry(:key, :value) in element.attributes.entries) {
      // Size 3 is the normal one, but the renderer shrinks it; old MOBI files put the whole book in it.
      if (_attributes.contains(key) && !(key == 'size' && value.trim() == '3')) {
        write('$key', value);
      }
    }
    final style = [
      _styleText(_styleOf(element), element),
      _cleanStyle(element.attributes['style'] ?? ''),
    ].where((e) => e.isNotEmpty).join(';');
    if (style.isNotEmpty) {
      write('style', style);
    }
    final href = element.localName == 'a' ? _link(element) : null;
    if (href != null) {
      tag.write(' href="${const HtmlEscape(HtmlEscapeMode.attribute).convert(href)}"');
    }
    tag.write('>');
    return tag.toString();
  }

  String? _link(Element element) {
    final href = element.attributes['href'];
    if (href == null || href.trim().isEmpty) {
      return null;
    }
    final link = href.trim();
    final scheme = Uri.tryParse(link)?.scheme.toLowerCase() ?? '';
    if (scheme == 'http' || scheme == 'https' || scheme == 'mailto') {
      return link;
    }
    final hash = link.indexOf('#');
    final target = hash == 0 ? path : resolve(link);
    if (target == null) {
      return null;
    }
    final anchor = hash < 0 ? null : _decode(link.substring(hash + 1));
    final isNote = anchor != null && _isNoteMark(element);
    if (isNote) {
      notes.add((offset: length + _text, path: target, anchor: anchor));
    }
    return epubUrl(target, anchor, isNote);
  }

  static bool _isNoteMark(Element link) {
    final type = '${attribute(link, 'type') ?? ''} ${link.attributes['role'] ?? ''}'.toLowerCase();
    final text = cleanText(link.text);
    return type.contains('noteref') ||
        _noteText.hasMatch(text) ||
        (text.length <= 5 && (link.parent?.localName == 'sup' || elementsNamed(link, 'sup').isNotEmpty));
  }

  static String _decode(String text) {
    try {
      return Uri.decodeComponent(text);
    } catch (_) {
      return text;
    }
  }

  void _writeImage(Element element) {
    final source = (attribute(element, 'src') ?? attribute(element, 'href') ?? '').trim();
    final file = source.startsWith('data:image/') ? null : resolve(source);
    final alt = element.attributes['alt'] ?? '';
    if (file != null && file.toLowerCase().endsWith('.svg')) {
      final drawing = elementsNamed(parseLenient(dropComments(read(file) ?? '', '<!--', '-->')), 'svg').firstOrNull;
      if (drawing != null) {
        _writeSvg(drawing);
        return;
      }
    }
    if (file == null && !source.startsWith('data:image/')) {
      _html.write(htmlEscape.convert(alt));
      _text += alt.length;
      _filled |= alt.isNotEmpty;
      return;
    }
    _html.write('<img src="${file == null ? htmlEscape.convert(source) : epubUrl(file)}"');
    for (final name in const ['width', 'height']) {
      final value = element.attributes[name]?.trim() ?? '';
      if (element.localName == 'img' && _digits.hasMatch(value)) {
        _html.write(' $name="$value"');
      }
    }
    if (alt.isNotEmpty) {
      _html.write(' alt="${htmlEscape.convert(alt)}"');
    }
    _html.write('>');
    _filled = true;
  }

  void _writeSvg(Element svg) {
    // Mostly covers: a picture wrapped in SVG to fill the page.
    final images = elementsNamed(svg, 'image').toList();
    if (images.isNotEmpty) {
      images.forEach(_writeImage);
      final text = cleanText(elementsNamed(svg, 'text').map((e) => e.text).join(' '));
      if (text.isNotEmpty) {
        _html.write('<br>${htmlEscape.convert(text)}');
        _text += text.length;
      }
      return;
    }
    final drawing = drawingImage(svg);
    _html.write('<img src="${drawing.url}"');
    if (drawing.width != null) {
      _html.write(' width="${drawing.width}" height="${drawing.height}"');
    }
    if (drawing.text.isNotEmpty) {
      _html.write(' alt="${htmlEscape.convert(drawing.text)}"');
      _text += drawing.text.length;
    }
    _html.write('>');
    _filled = true;
  }
}
