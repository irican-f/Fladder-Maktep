import 'dart:typed_data';

import 'package:html/dom.dart';

import 'package:fladder/models/books/epub/epub_archive.dart';
import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_content.dart';
import 'package:fladder/models/books/epub/epub_markup.dart';

/// Reads an EPUB. Tolerant: whatever can be read is kept, and [EpubException] is thrown only when nothing can.
///
/// Meant for `compute`. On the web that runs on the interface's thread, so the work also pauses every few milliseconds.
Future<EpubBook> parseEpub(Uint8List bytes) async {
  final archive = EpubArchive.open(bytes);
  if (_isProtected(archive)) {
    throw const EpubException(EpubProblem.protected);
  }

  final package = _Package.read(archive);
  final pages = <EpubContentBuilder>[];
  final watch = Stopwatch()..start();
  for (final path in package.spine) {
    final page = EpubContentBuilder(path: path, resolve: (href) => archive.resolve(path, href));
    pages.add(page);
    if (_isImage(path)) {
      page.add(parseLenient('<img src="${epubUrl(path)}">'));
      continue;
    }
    final body = bodyOf(archive.text(path) ?? '');
    if (body.id != null) {
      page.anchor(body.id!);
    }
    for (final piece in splitMarkup(body.markup)) {
      page.add(parseLenient(flattenIfTooDeep(piece)));
      if (watch.elapsedMilliseconds > 12) {
        await Future<void>.delayed(Duration.zero);
        watch.reset();
      }
    }
  }
  return _assemble(package, pages);
}

final _imageName = RegExp(r'\.(?:jpe?g|png|gif|webp|bmp|svg)$', caseSensitive: false);
final _pageName = RegExp(r'\.x?html?$', caseSensitive: false);
bool _isImage(String path) => _imageName.hasMatch(path);

/// Fonts may be scrambled in a DRM-free book; anything else encrypted can't be read.
bool _isProtected(EpubArchive archive) {
  final encryption = archive.text('META-INF/encryption.xml');
  if (encryption == null) {
    return false;
  }
  const fonts = {'http://www.idpf.org/2008/embedding', 'http://ns.adobe.com/pdf/enc#RC'};
  return elementsNamed(parseLenient(encryption), 'encrypteddata').any((data) {
    final method = elementsNamed(data, 'encryptionmethod').firstOrNull;
    return !fonts.contains(method == null ? null : attribute(method, 'algorithm'));
  });
}

typedef _RawTocEntry = ({String title, int depth, String? path, String? anchor});

/// What the package file says, with real file names.
class _Package {
  final String title;
  final List<String> spine;
  final List<_RawTocEntry> toc;
  const _Package(this.title, this.spine, this.toc);

  factory _Package.read(EpubArchive archive) {
    final container = archive.text('META-INF/container.xml');
    final declared = container == null
        ? null
        : elementsNamed(
            parseLenient(container),
            'rootfile',
          ).map((e) => attribute(e, 'full-path')).nonNulls.map((e) => archive.resolve('', e)).nonNulls.firstOrNull;
    final path = declared ?? archive.names.where((e) => e.toLowerCase().endsWith('.opf')).firstOrNull;
    if (path == null) {
      return _Package('', _allPages(archive), const []);
    }

    final package = parseLenient(archive.text(path) ?? '');
    final manifest = <String, ({String path, Element item})>{};
    for (final item in elementsNamed(package, 'item')) {
      final id = attribute(item, 'id');
      final file = archive.resolve(path, attribute(item, 'href') ?? '');
      if (id != null && file != null) {
        manifest[id] = (path: file, item: item);
      }
    }
    final spine = {
      for (final reference in elementsNamed(package, 'itemref')) ?manifest[attribute(reference, 'idref')]?.path,
    }.where((e) => _pageName.hasMatch(e) || _isImage(e) || !e.contains('.') || e.endsWith('.xml')).toList();

    final nav = manifest.values
        .where((e) => (attribute(e.item, 'properties') ?? '').split(' ').contains('nav'))
        .firstOrNull
        ?.path;
    final spineElement = elementsNamed(package, 'spine').firstOrNull;
    final ncx =
        manifest[spineElement == null ? null : attribute(spineElement, 'toc')]?.path ??
        manifest.values.map((e) => e.path).where((e) => e.toLowerCase().endsWith('.ncx')).firstOrNull;
    var toc = nav == null ? <_RawTocEntry>[] : _readNav(archive, nav);
    if (toc.isEmpty && ncx != null) {
      toc = _readNcx(archive, ncx);
    }
    final title = elementsNamed(package, 'title').firstOrNull?.text ?? '';
    return _Package(cleanText(title), spine.isEmpty ? _allPages(archive) : spine, toc);
  }

  static List<String> _allPages(EpubArchive archive) =>
      archive.names.where((e) => _pageName.hasMatch(e)).toList()..sort(_naturalOrder);
}

final _number = RegExp(r'\d+');

/// 2 before 10.
int _naturalOrder(String a, String b) {
  String pad(String text) => text.toLowerCase().replaceAllMapped(_number, (match) => match[0]!.padLeft(12, '0'));
  return pad(a).compareTo(pad(b));
}

({String? path, String? anchor}) _target(EpubArchive archive, String from, String? href) {
  if (href == null || href.isEmpty) {
    return (path: null, anchor: null);
  }
  final hash = href.indexOf('#');
  return (
    path: hash == 0 ? from : archive.resolve(from, href),
    anchor: hash < 0 ? null : decodePercent(href.substring(hash + 1)),
  );
}

List<_RawTocEntry> _readNav(EpubArchive archive, String path) {
  final navs = elementsNamed(parseLenient(bodyOf(archive.text(path) ?? '').markup), 'nav').toList();
  final nav =
      navs.where((e) => (attribute(e, 'type') ?? '').split(' ').contains('toc')).firstOrNull ?? navs.firstOrNull;
  final entries = <_RawTocEntry>[];
  void read(Element list, int depth) {
    for (final item in list.children.where((e) => localName(e) == 'li')) {
      final label = item.children.where((e) => localName(e) != 'ol').firstOrNull;
      if (label != null) {
        final link = localName(label) == 'a' ? label : elementsNamed(label, 'a').firstOrNull;
        final target = _target(archive, path, link == null ? null : attribute(link, 'href'));
        entries.add((title: cleanText(label.text), depth: depth, path: target.path, anchor: target.anchor));
      }
      for (final child in item.children.where((e) => localName(e) == 'ol')) {
        read(child, depth + 1);
      }
    }
  }

  final list = nav == null ? null : elementsNamed(nav, 'ol').firstOrNull;
  if (list != null) {
    read(list, 0);
  }
  return entries;
}

List<_RawTocEntry> _readNcx(EpubArchive archive, String path) {
  final map = elementsNamed(parseLenient(archive.text(path) ?? ''), 'navmap').firstOrNull;
  final entries = <_RawTocEntry>[];
  void read(Element parent, int depth) {
    for (final point in parent.children.where((e) => localName(e) == 'navpoint')) {
      final label = point.children.where((e) => localName(e) == 'navlabel').firstOrNull;
      final content = point.children.where((e) => localName(e) == 'content').firstOrNull;
      final target = _target(archive, path, content == null ? null : attribute(content, 'src'));
      entries.add((title: cleanText(label?.text ?? ''), depth: depth, path: target.path, anchor: target.anchor));
      read(point, depth + 1);
    }
  }

  if (map != null) {
    read(map, 0);
  }
  return entries;
}

/// Pages longer than this are cut at the entries of the table of contents: about ten printed pages.
const _splitLength = 20000;

EpubBook _assemble(_Package package, List<EpubContentBuilder> pages) {
  final sections = <EpubSection>[];
  final files = <String, EpubLocation>{};
  for (final page in pages) {
    files[page.path] = EpubLocation(sections.length, 0);
    if (page.blocks.isEmpty) {
      continue;
    }
    final whole = EpubSection(page.path, page.blocks, page.anchors);
    final cuts = {0};
    if (whole.length > _splitLength) {
      for (final entry in package.toc.where((e) => e.path == page.path)) {
        final offset = page.anchors[entry.anchor];
        if (offset != null && offset < whole.length) {
          cuts.add(whole.blockAt(offset));
        }
      }
    }
    final starts = cuts.toList()..sort();
    for (var i = 0; i < starts.length; i++) {
      final last = i == starts.length - 1;
      final from = whole.startOf(starts[i]);
      final to = last ? whole.length : whole.startOf(starts[i + 1]);
      sections.add(
        EpubSection(page.path, page.blocks.sublist(starts[i], last ? null : starts[i + 1]), {
          for (final MapEntry(:key, :value) in page.anchors.entries)
            if (value >= from && (value < to || last)) key: value - from,
        }),
      );
    }
  }
  if (sections.isEmpty) {
    throw const EpubException(EpubProblem.broken);
  }
  // Links to a blank last page.
  files.updateAll(
    (_, location) => location.section < sections.length ? location : EpubLocation(sections.length - 1, 0),
  );

  final plain = EpubBook(title: package.title, sections: sections, toc: const [], files: files);
  var toc = <EpubTocEntry>[
    for (final (i, entry) in package.toc.indexed)
      if (_locate(plain, package.toc, i) case final target? when entry.title.isNotEmpty)
        EpubTocEntry(entry.title, entry.depth, target),
  ];
  if (toc.isEmpty) {
    toc = _tocFromHeadings(plain, pages);
  }
  return EpubBook(title: package.title, sections: sections, toc: toc, files: files);
}

/// A part title without a link leads to its first chapter.
EpubLocation? _locate(EpubBook book, List<_RawTocEntry> toc, int index) {
  for (var i = index; i < toc.length && (i == index || toc[i].depth > toc[index].depth); i++) {
    final path = toc[i].path;
    final target = path == null ? null : book.resolve(path, toc[i].anchor);
    if (target != null) {
      return target;
    }
  }
  return null;
}

List<EpubTocEntry> _tocFromHeadings(EpubBook book, List<EpubContentBuilder> pages) {
  final headings = [for (final page in pages) ...page.headings.map((e) => (page: page, heading: e))];
  if (headings.isEmpty) {
    return const [];
  }
  final top = headings.map((e) => e.heading.depth).reduce((a, b) => a < b ? a : b);
  // Without a table of contents pages are not cut: one page, one section.
  return [
    for (final (:page, :heading) in headings)
      if (heading.depth <= top + 2)
        EpubTocEntry(
          heading.text,
          heading.depth - top,
          EpubLocation(book.resolve(page.path, null)!.section, heading.offset),
        ),
  ];
}
