import 'dart:convert';

import 'package:html/dom.dart';

import 'package:fladder/models/books/epub/epub_markup.dart';
import 'package:fladder/models/books/epub/epub_styles.dart';

/// The family bundled with the app: letters in a font the device doesn't have may not show at all.
const _font = 'Rubik';
const _dropped = {'script', 'style', 'foreignobject', 'image', 'iframe', 'video', 'audio', 'metadata'};
const _positions = {'x', 'y', 'dx', 'dy'};
final _separators = RegExp(r'[\s,]+');
final _size = RegExp(r'^\s*([\d.]+)\s*(px|pt|mm|cm|in)?\s*$', caseSensitive: false);

/// An SVG drawing as an image that stands on its own: nothing active or remote, and rewritten where the renderer fails
/// on valid files (style classes, one position per letter).
({String url, int? width, int? height, String text}) drawingImage(Element svg) {
  final styles = EpubStyles(
    elementsNamed(svg, 'style').map((e) => e.text.replaceAll('<![CDATA[', '').replaceAll(']]>', '')),
  );
  final text = cleanText(elementsNamed(svg, 'text').map((e) => e.text).join(' '));

  void clean(Element element) {
    final declarations = styles.declarationsFor(localName(element), attribute(element, 'class'));
    if (declarations.isNotEmpty) {
      element.attributes['style'] = '$declarations${element.attributes['style'] ?? ''}';
    }
    final isText = const {'text', 'tspan'}.contains(localName(element));
    for (final key in element.attributes.keys.toList()) {
      final name = '$key'.toLowerCase();
      final value = element.attributes[key]!;
      if (name.startsWith('on') ||
          name == 'class' ||
          name == 'font-family' ||
          (name.endsWith('href') && !value.startsWith('#')) ||
          (isText && name == 'rotate')) {
        element.attributes.remove(key);
      } else if (name == 'style') {
        element.attributes[key] = value
            .split(';')
            .where((e) => !_isRemote(e) && e.trim().isNotEmpty && !e.trimLeft().toLowerCase().startsWith('font-family'))
            .join(';');
      } else if (_isRemote(value)) {
        element.attributes.remove(key);
      } else if (isText && _positions.contains(name)) {
        element.attributes[key] = value.trim().split(_separators).first;
      }
    }
    for (final child in element.children.toList()) {
      if (_dropped.contains(localName(child))) {
        child.remove();
      } else {
        clean(child);
      }
    }
  }

  clean(svg);
  svg.attributes['font-family'] = _font;
  // Some keys are not strings, so a plain lookup would miss them.
  final names = {for (final key in svg.attributes.keys) '$key'};
  for (final (name, value) in const [
    ('xmlns', 'http://www.w3.org/2000/svg'),
    ('xmlns:xlink', 'http://www.w3.org/1999/xlink'),
  ]) {
    if (!names.contains(name)) {
      svg.attributes[name] = value;
    }
  }
  final (width, height) = _sizeOf(svg);
  final source = svg.outerHtml.replaceAll('&nbsp;', '&#160;');
  return (
    url: 'data:image/svg+xml;base64,${base64.encode(utf8.encode(source))}',
    width: width,
    height: height,
    text: text,
  );
}

bool _isRemote(String value) => value.contains('url(') && !value.contains('url(#');

(int?, int?) _sizeOf(Element svg) {
  int? read(String name) {
    final match = _size.firstMatch(attribute(svg, name) ?? '');
    final scale = switch (match?[2]?.toLowerCase()) {
      'pt' => 4 / 3,
      'mm' => 3.78,
      'cm' => 37.8,
      'in' => 96.0,
      _ => 1.0,
    };
    final size = match == null ? null : double.tryParse(match[1]!);
    return size == null || size < 1 ? null : (size * scale).round();
  }

  final (width, height) = (read('width'), read('height'));
  if (width != null && height != null) {
    return (width, height);
  }
  final box = (attribute(svg, 'viewbox') ?? '').trim().split(_separators).map(double.tryParse).toList();
  return switch (box) {
    [_, _, final double width, final double height] when width >= 1 && height >= 1 => (width.round(), height.round()),
    _ => (null, null),
  };
}
