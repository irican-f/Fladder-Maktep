import 'dart:convert';

import 'package:html/dom.dart';

import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_markup.dart';

/// Links and images inside the book are written `epub:<path>#<anchor>`, both parts encoded.
const epubScheme = 'epub:';

String epubUrl(String path, [String? anchor]) =>
    '$epubScheme${Uri.encodeComponent(path)}${anchor == null ? '' : '#${Uri.encodeComponent(anchor)}'}';

({String path, String? anchor})? parseEpubUrl(String url) {
  if (!url.startsWith(epubScheme)) {
    return null;
  }
  final parts = url.substring(epubScheme.length).split('#');
  return (path: Uri.decodeComponent(parts.first), anchor: parts.length > 1 ? Uri.decodeComponent(parts[1]) : null);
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

/// The reader decides on colours, fonts and margins; the book keeps what carries meaning.
const _styles = {
  'text-align',
  'font-style',
  'font-weight',
  'font-size',
  'text-decoration',
  'text-decoration-line',
  'vertical-align', //
  'display', 'white-space', 'direction', 'list-style-type',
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

  EpubContentBuilder({required this.path, required this.resolve});

  static const _maxCost = 2500;

  /// Cutting a table misaligns its columns, so only when it is really a page layout.
  static const _maxTableCost = 20000;
  static const _imageCost = 1500;

  final blocks = <EpubBlock>[];
  final anchors = <String, int>{};
  final headings = <({String text, int depth, int offset})>[];
  int length = 0;

  final _measures = Map<Element, _Measure>.identity();

  // Block being written.
  var _html = StringBuffer();
  int _text = 0;
  bool _filled = false;
  bool _continues = false;

  void add(DocumentFragment piece) {
    _measures.clear();
    _measureAll(piece.nodes);
    _walk(piece.nodes, const []);
    _measures.clear();
  }

  void anchor(String id) => anchors.putIfAbsent(id, () => length + _text);

  _Measure _measureAll(Iterable<Node> nodes) {
    final total = _Measure();
    for (final node in nodes) {
      if (node is Text) {
        total.cost += node.data.length;
      } else if (node is Element && !_dropped.contains(node.localName)) {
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
      if (node is! Element || _dropped.contains(node.localName)) {
        continue;
      }
      final name = node.localName!;
      final measure = _measures[node]!;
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
      } else if (_blocks.contains(name) || measure.hasBlock) {
        flush();
        _emit([node], around);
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
      blocks.add(EpubBlock(_html.toString(), size, _continues ? 0 : (isHeading ? 1.8 : 0.8)));
      _continues = false;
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
      _html.write(htmlEscape.convert(text));
      _text += text.replaceAll(_spaces, ' ').length;
      _filled |= _visible.hasMatch(text);
      return;
    }
    if (node is! Element || _dropped.contains(node.localName)) {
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
      } else if (key == 'style') {
        final style = _cleanStyle(value);
        if (style.isNotEmpty) {
          write('style', style);
        }
      }
    }
    final href = element.localName == 'a' ? _link(element.attributes['href']) : null;
    if (href != null) {
      tag.write(' href="${const HtmlEscape(HtmlEscapeMode.attribute).convert(href)}"');
    }
    tag.write('>');
    return tag.toString();
  }

  String? _link(String? href) {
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
    return epubUrl(target, hash < 0 ? null : _decode(link.substring(hash + 1)));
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
      return;
    }
    void clean(Element element) {
      element.attributes.removeWhere(
        (key, value) =>
            '$key'.toLowerCase().startsWith('on') ||
            ('$key'.toLowerCase().endsWith('href') && !value.startsWith('#')) ||
            (value.contains('url(') && !value.contains('url(#')),
      );
      for (final child in element.children.toList()) {
        if (_dropped.contains(localName(child)) || localName(child) == 'foreignobject') {
          child.remove();
        } else {
          clean(child);
        }
      }
    }

    clean(svg);
    _html.write(svg.outerHtml);
    _filled = true;
  }
}
