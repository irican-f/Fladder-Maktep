import 'dart:convert';

import 'package:html/dom.dart';

import 'package:fladder/models/books/epub/epub_markup.dart';

/// Writes a MathML formula as text: indices, powers, fractions as a/b, and matrices as small tables.
String formulaHtml(Element math) => _children(math).trim();

String _children(Element element) => element.nodes.map(_node).join();

/// One part of a fraction or a root: in brackets when it holds several things.
String _group(Element? element) {
  if (element == null) {
    return '';
  }
  final html = _node(element).trim();
  return element.children.length > 1 ? '($html)' : html;
}

String _table(Element table, String style) => '<table$style>${_children(table)}</table>';

String _node(Node node) {
  if (node is Text) {
    return htmlEscape.convert(cleanText(node.data));
  }
  if (node is! Element) {
    return '';
  }
  final parts = node.children;
  String part(int index) => index < parts.length ? _node(parts[index]) : '';
  switch (localName(node)) {
    case 'mi':
      final name = cleanText(node.text);
      return name.length == 1 ? '<i>${htmlEscape.convert(name)}</i>' : htmlEscape.convert(name);
    case 'mo':
      final sign = cleanText(node.text);
      final isBracket = sign.isEmpty || '()[]{}|,;.!′\u2061\u2062\u2063'.contains(sign);
      // The minus of a negative number stays with it.
      final isFirst = node.parent?.children.first == node;
      return isBracket || isFirst ? htmlEscape.convert(sign) : ' ${htmlEscape.convert(sign)} ';
    case 'mspace':
      return ' ';
    case 'mfrac':
      return '${_group(parts.elementAtOrNull(0))}/${_group(parts.elementAtOrNull(1))}';
    case 'msup' || 'mover':
      return '${part(0)}<sup>${part(1)}</sup>';
    case 'msub' || 'munder':
      return '${part(0)}<sub>${part(1)}</sub>';
    case 'msubsup' || 'munderover':
      return '${part(0)}<sub>${part(1)}</sub><sup>${part(2)}</sup>';
    case 'msqrt':
      return '√(${_children(node)})';
    case 'mroot':
      return '<sup>${part(1)}</sup>√(${part(0)})';
    case 'mfenced'
        when parts.length == 1 &&
            elementsNamed(node, 'mtable').length == 1 &&
            cleanText(node.text) == cleanText(elementsNamed(node, 'mtable').first.text):
      // A matrix: its brackets are as tall as its rows.
      return _table(elementsNamed(node, 'mtable').first, ' style="border-left:1px solid;border-right:1px solid"');
    case 'mfenced':
      final separator = (attribute(node, 'separators') ?? ',').trim();
      final inside = parts.map(_node).join(separator.isEmpty ? ' ' : '${htmlEscape.convert(separator[0])} ');
      return '${htmlEscape.convert(attribute(node, 'open') ?? '(')}$inside${htmlEscape.convert(attribute(node, 'close') ?? ')')}';
    case 'mtable':
      return _table(node, '');
    case 'mtr' || 'mlabeledtr':
      return '<tr>${_children(node)}</tr>';
    case 'mtd':
      return '<td style="padding:2px 8px">${_children(node)}</td>';
    // The same formula in another language.
    case 'annotation' || 'annotation-xml' || 'maction' when parts.isEmpty || localName(node) != 'maction':
      return '';
    default:
      return _children(node);
  }
}
