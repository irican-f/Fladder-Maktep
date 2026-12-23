import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

const containerXml =
    '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
    '<rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>';

/// Zips [files] (path to text or bytes) as an EPUB. The container is added unless [container] is false.
Uint8List zipEpub(Map<String, Object> files, {bool container = true}) {
  final archive = Archive();
  void add(String name, Object data) =>
      archive.add(ArchiveFile.bytes(name, data is String ? utf8.encode(data) : data as List<int>));
  add('mimetype', 'application/epub+zip');
  if (container) {
    add('META-INF/container.xml', containerXml);
  }
  files.forEach(add);
  return ZipEncoder().encodeBytes(archive);
}

/// A package file listing [items] (id to href), all in the spine unless [spine] says otherwise.
String opf(Map<String, String> items, {List<String>? spine, String extra = '', String spineAttributes = ''}) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'
    '<dc:title>À tes côtés</dc:title><meta name="cover" content="c"/></metadata><manifest>'
    '${items.entries.map((e) => '<item id="${e.key}" href="${e.value}" media-type="application/xhtml+xml"/>').join()}'
    '$extra</manifest><spine $spineAttributes>'
    '${(spine ?? items.keys).map((id) => '<itemref idref="$id"/>').join()}</spine></package>';

String page(String body, {String head = '<title>x</title>'}) =>
    '<?xml version="1.0" encoding="utf-8"?><!DOCTYPE html><html xmlns="http://www.w3.org/1999/xhtml">'
    '<head>$head</head><body>$body</body></html>';
