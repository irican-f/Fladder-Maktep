import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/books/epub/epub_archive.dart';
import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_parser.dart';
import 'package:fladder/models/books/epub_position.dart';

import 'epub_builder.dart';

String _html(EpubSection section) => section.blocks.map((e) => e.html).join('\n');

/// The one section of a book whose only page has this body.
Future<EpubSection> _section(String body, {Map<String, Object> files = const {}}) async => (await parseEpub(
  zipEpub({
    'OEBPS/content.opf': opf({'a': 'text/a.xhtml'}),
    'OEBPS/text/a.xhtml': page(body),
    ...files,
  }),
)).sections.single;

Matcher _fails(EpubProblem problem) => throwsA(isA<EpubException>().having((e) => e.problem, 'problem', problem));

void main() {
  group('structure', () {
    test('spine order, title and nested EPUB 3 table of contents', () async {
      final book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf(
            {'b': 'b.xhtml', 'a': 'a.xhtml'},
            spine: ['a', 'b'],
            extra: '<item id="nav" href="nav/nav.xhtml" properties="nav" media-type="application/xhtml+xml"/>',
          ),
          'OEBPS/a.xhtml': page('<h1>Un</h1><p>premier</p>'),
          'OEBPS/b.xhtml': page('<h1>Deux</h1><p>second</p><p id="fin">fin</p>'),
          'OEBPS/nav/nav.xhtml': page(
            '<nav epub:type="landmarks"><ol><li><a href="../b.xhtml">Non</a></li></ol></nav>'
            '<nav epub:type="toc"><ol><li><a href="../a.xhtml">Un</a></li>'
            '<li><span>Partie</span><ol><li><a href="../b.xhtml#fin">La\n fin</a></li></ol></li></ol></nav>',
          ),
        }),
      );
      expect(book.title, 'À tes côtés');
      expect(book.sections.map((e) => e.path), ['OEBPS/a.xhtml', 'OEBPS/b.xhtml']);
      expect(book.toc.map((e) => (e.title, e.depth, e.target.section)), [
        ('Un', 0, 0),
        ('Partie', 0, 1),
        ('La fin', 1, 1),
      ]);
      final target = book.toc.last.target;
      expect(book.sections[1].blocks[book.sections[1].blockAt(target.offset)].html, contains('fin'));
    });

    test('EPUB 2 NCX', () async {
      final book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf(
            {'a': 'a.xhtml', 'b': 'b.xhtml'},
            extra: '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>',
            spineAttributes: 'toc="ncx"',
          ),
          'OEBPS/a.xhtml': page('<p>a</p>'),
          'OEBPS/b.xhtml': page('<p>b</p>'),
          'OEBPS/toc.ncx':
              '<?xml version="1.0"?><ncx><head><meta name="x" content="y"/></head><docTitle><text>T</text></docTitle><navMap>'
              '<navPoint id="1"><navLabel><text>Un</text></navLabel><content src="a.xhtml"/>'
              '<navPoint id="2"><navLabel><text>Un bis</text></navLabel><content src="b.xhtml"/></navPoint></navPoint>'
              '<navPoint id="3"><navLabel><text>Perdu</text></navLabel><content src="absent.xhtml"/></navPoint></navMap></ncx>',
        }),
      );
      expect(book.toc.map((e) => (e.title, e.depth, e.target.section)), [('Un', 0, 0), ('Un bis', 1, 1)]);
    });

    test('no table of contents: the headings', () async {
      final book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({'a': 'a.xhtml', 'b': 'b.xhtml'}),
          'OEBPS/a.xhtml': page('<p>rien</p>'),
          'OEBPS/b.xhtml': page('<h2>Chapitre <i>1</i></h2><p>b</p>'),
        }),
      );
      expect(book.toc.map((e) => (e.title, e.target.section)), [('Chapitre 1', 1)]);
    });

    test('missing container, then missing package', () async {
      final noContainer = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({'a': 'a.xhtml'}),
          'OEBPS/a.xhtml': page('<p>a</p>'),
        }, container: false),
      );
      expect(noContainer.sections.single.path, 'OEBPS/a.xhtml');

      final noPackage = await parseEpub(zipEpub({'p10.html': page('<p>dix</p>'), 'p2.html': page('<p>deux</p>')}));
      expect(noPackage.sections.map((e) => e.path), ['p2.html', 'p10.html']);
    });

    test('spine entries without a file are skipped', () async {
      final book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({'a': 'a.xhtml', 'z': 'z.xhtml'}, spine: ['z', 'nope', 'a']),
          'OEBPS/a.xhtml': page('<p>a</p>'),
        }),
      );
      expect(book.sections.single.path, 'OEBPS/a.xhtml');
    });

    test('percent-encoded names, wrong case, relative images', () async {
      final book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({'a': 'Text/chapitre%20n%C2%B01.xhtml', 'b': 'text/100%25.xhtml'}),
          'OEBPS/Text/chapitre n°1.xhtml': page(
            '<p><img src="../Images/une%20image.JPG" alt="i"/><img src="/OEBPS/Images/deux.png"/></p>',
          ),
          'OEBPS/Text/100%.xhtml': page('<p>cent</p>'),
          'OEBPS/images/une image.jpg': [1, 2, 3],
          'OEBPS/Images/deux.png': [4],
        }),
      );
      expect(book.sections, hasLength(2));
      expect(_html(book.sections.first), contains('src="epub:${Uri.encodeComponent('OEBPS/images/une image.jpg')}"'));
      expect(_html(book.sections.first), contains('src="epub:${Uri.encodeComponent('OEBPS/Images/deux.png')}"'));
    });

    test('text encodings', () async {
      final latin = latin1.encode('<?xml version="1.0" encoding="windows-1252"?><html><body><p>été</p></body></html>');
      final text = page('<p>été</p>');
      final utf16 = [
        0xFF,
        0xFE,
        for (final unit in text.codeUnits) ...[unit & 0xFF, unit >> 8],
      ];
      final book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({'a': 'a.xhtml', 'b': 'b.xhtml'}),
          'OEBPS/a.xhtml': latin,
          'OEBPS/b.xhtml': utf16,
        }),
      );
      expect(book.sections.map(_html), everyElement(contains('été')));
    });

    test('broken files', () async {
      expect(parseEpub(Uint8List.fromList(utf8.encode('not a zip'))), _fails(EpubProblem.broken));
      expect(parseEpub(Uint8List(0)), _fails(EpubProblem.broken));
      expect(parseEpub(zipEpub({'readme.txt': 'x'})), _fails(EpubProblem.broken));
      expect(
        parseEpub(
          zipEpub({
            'OEBPS/content.opf': opf({'a': 'a.xhtml'}),
            'OEBPS/a.xhtml': page(''),
          }),
        ),
        _fails(EpubProblem.broken),
      );
    });

    test('DRM is refused, hidden fonts are not DRM', () async {
      String encryption(String algorithm) =>
          '<encryption xmlns:enc="http://www.w3.org/2001/04/xmlenc#"><enc:EncryptedData>'
          '<enc:EncryptionMethod Algorithm="$algorithm"/><enc:CipherData><enc:CipherReference URI="OEBPS/a.xhtml"/>'
          '</enc:CipherData></enc:EncryptedData></encryption>';
      Uint8List build(String algorithm) => zipEpub({
        'META-INF/encryption.xml': encryption(algorithm),
        'OEBPS/content.opf': opf({'a': 'a.xhtml'}),
        'OEBPS/a.xhtml': page('<p>a</p>'),
      });
      expect(parseEpub(build('http://www.w3.org/2001/04/xmlenc#aes256-cbc')), _fails(EpubProblem.protected));
      expect((await parseEpub(build('http://www.idpf.org/2008/embedding'))).sections, hasLength(1));
    });
  });

  group('content', () {
    test('malformed XHTML keeps its text', () async {
      final section = await _section(
        '<p>un <b>gras<p>deux &eacute; & <a id="x"/>trois<div>quatre</p></section><p/>cinq',
      );
      final text = _html(section).replaceAll(RegExp('<[^>]*>'), '');
      for (final word in ['un', 'gras', 'deux é &amp;', 'trois', 'quatre', 'cinq']) {
        expect(text, contains(word));
      }
      expect(section.anchors, contains('x'));
    });

    test('self-closed title and script do not swallow the page', () async {
      final book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({'a': 'a.xhtml'}),
          'OEBPS/a.xhtml': page('<script src="x.js"/><p>visible</p>', head: '<title/><script src="y.js"/>'),
        }),
      );
      expect(_html(book.sections.single), contains('visible'));
    });

    test('nothing active or remote survives', () async {
      final html = _html(
        await _section(
          '<script>alert(1)</script><style>p{background:url(http://x/s.png)}</style>'
          '<link rel="stylesheet" href="http://x/a.css"/><iframe src="http://x/f"></iframe>'
          '<video src="http://x/v"></video><audio src="http://x/a"></audio><object data="http://x/o">secours</object>'
          '<p onclick="x()" style="color:red;background-image:url(http://x/b.png);text-align:center">a'
          '<img src="http://x/i.png" alt="photo"/><img src="//x/i.png" srcset="http://x/j.png"/></p>'
          '<svg><image xlink:href="http://x/k.png"/></svg><table background="http://x/t.png"><tr><td>c</td></tr></table>',
        ),
      );
      expect(html, isNot(contains('//x/')));
      expect(html, isNot(contains('alert')));
      expect(html, isNot(contains('onclick')));
      expect(html, isNot(contains('color')));
      expect(html, contains('text-align:center'));
      expect(html, contains('photo'));
      expect(html, contains('secours'));
    });

    test('links: inside the book, outside, dangerous', () async {
      final html = _html(
        await _section(
          '<p id="n1"><a href="#n1">note</a><a href="b.xhtml#p%C3%A9">autre</a><a href="https://x.org/?a=1&amp;b=2">web</a>'
          '<a href="javascript:x()">js</a><a href="absent.xhtml">absent</a></p>',
          files: {'OEBPS/text/b.xhtml': page('')},
        ),
      );
      String link(String path, String anchor) =>
          'href="epub:${Uri.encodeComponent(path)}#${Uri.encodeComponent(anchor)}"';
      expect(html, contains(link('OEBPS/text/a.xhtml', 'n1')));
      expect(html, contains(link('OEBPS/text/b.xhtml', 'pé')));
      expect(html, contains('href="https://x.org/?a=1&amp;b=2"'));
      expect('href'.allMatches(html), hasLength(3));
    });

    test('thousands of tags never closed', () async {
      final section = await _section('${'<div>' * 60000}fond${'<b>' * 5000}<p>suite</p>');
      expect(_html(section), allOf(contains('fond'), contains('suite')));
    });

    test('an SVG cover becomes a plain image', () async {
      final section = await _section(
        '<svg viewBox="0 0 10 10"><image width="10" height="10" xlink:href="../c.jpg"/></svg>',
        files: {
          'OEBPS/c.jpg': [1],
        },
      );
      expect(_html(section), contains('<img src="epub:${Uri.encodeComponent('OEBPS/c.jpg')}"'));
    });

    test('relative font sizes stay, absolute ones go', () async {
      final html = _html(
        await _section('<p style="font-size:9px">a</p><p style="font-size: 1.5em; font-style:italic">b</p>'),
      );
      expect(html, isNot(contains('9px')));
      expect(html, contains('font-size:1.5em;font-style:italic'));
    });

    test('normal size font tags don\'t shrink the text', () async {
      final html = _html(await _section('<p><font size="3">normal</font><font size="5">grand</font></p>'));
      expect(html, '<p><font>normal</font><font size="5">grand</font></p>');
    });

    test('a long list keeps its numbers when split', () async {
      final section = await _section('<ol>${[for (var i = 1; i <= 80; i++) '<li>${'mot ' * 20}$i</li>'].join()}</ol>');
      expect(section.blocks.length, greaterThan(1));
      expect(section.blocks.last.html, contains('<ol start="80">'));
    });
  });

  test('a file can be read again', () {
    final archive = EpubArchive.open(zipEpub({'i.jpg': List.filled(5000, 7)}));
    expect(archive.bytes('i.jpg'), hasLength(5000));
    expect(archive.bytes('i.jpg'), hasLength(5000));
  });

  group('one huge page, as converted from MOBI', () {
    late EpubBook book;
    const chapters = 40;

    setUpAll(() async {
      final body = StringBuffer('<div><font size="3">');
      for (var c = 0; c < chapters; c++) {
        // Unclosed paragraphs, anchors between them, line breaks instead of paragraphs, raw page breaks.
        body.write('<mbp:pagebreak><a id="filepos$c"/><h2>Chapitre $c</h2>');
        for (var p = 0; p < 60; p++) {
          body.write('<p width="0">Chapitre $c paragraphe $p ${'lorem ipsum ' * 30}');
        }
        body.write('<p><a id="note$c"></a>${'ligne<br/>' * 1500}');
      }
      book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({
            'a': 'a.html',
          }, extra: '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>'),
          'OEBPS/a.html': '<html><head><guide></guide></head><body>$body</body></html>',
          'OEBPS/toc.ncx':
              '<ncx><navMap>${[for (var c = 0; c < chapters; c++) '<navPoint><navLabel><text>Chapitre $c</text></navLabel><content src="a.html#filepos$c"/></navPoint>'].join()}</navMap></ncx>',
        }),
      );
    });

    test('small blocks, no text lost or repeated', () {
      final blocks = book.sections.expand((e) => e.blocks).toList();
      expect(blocks.every((e) => e.html.length < 8000), isTrue);
      final all = blocks.map((e) => e.html).join();
      expect('paragraphe'.allMatches(all).length, chapters * 60);
      expect('ligne'.allMatches(all).length, chapters * 1500);
    });

    test('one section per chapter, anchors at the right paragraph', () {
      expect(book.sections, hasLength(chapters));
      expect(book.toc.map((e) => e.target.section), List.generate(chapters, (i) => i));
      final note = book.resolve('OEBPS/a.html', 'note7')!;
      final section = book.sections[note.section];
      expect(note.section, 7);
      expect(section.blocks[section.blockAt(note.offset)].html, contains('ligne'));
    });
  });

  group('position', () {
    late EpubBook book;

    setUpAll(() async {
      book = await parseEpub(
        zipEpub({
          'OEBPS/content.opf': opf({'a': 'a.xhtml', 'b': 'b.xhtml'}),
          'OEBPS/a.xhtml': page('<p>${'a' * 100}</p>'),
          'OEBPS/b.xhtml': page([for (var i = 0; i < 90; i++) '<p>${'b' * 100}</p>'].join()),
        }),
      );
    });

    test('sections weigh their text', () {
      expect(book.fractionOf(const EpubLocation(1, 0)), closeTo(100 / 9100, 1e-9));
      expect(book.fractionOf(const EpubLocation(0, 0)), 0);
      expect(book.fractionOf(book.end), 1);
    });

    test('every paragraph survives a round trip through the server ticks', () {
      for (var i = 0; i < book.sections[1].blocks.length; i++) {
        final location = EpubLocation(1, book.sections[1].startOf(i));
        final restored = book.locationAt(EpubPosition.fromTicks(EpubPosition.toTicks(book.fractionOf(location))));
        expect((restored.section, book.sections[1].blockAt(restored.offset)), (1, i));
      }
    });

    test('a short title is not skipped in a very long book', () {
      final long = EpubSection('a', [for (var i = 0; i < 2000; i++) EpubBlock('', i.isEven ? 5 : 4000, 0)]);
      final book = EpubBook(title: '', sections: [long], toc: const [], files: const {});
      for (var i = 0; i < 2000; i += 2) {
        final fraction = book.fractionOf(EpubLocation(0, long.startOf(i)));
        final restored = book.locationAt(EpubPosition.fromTicks(EpubPosition.toTicks(fraction)));
        expect(restored.offset, long.startOf(i));
      }
    });

    test('odd fractions stay inside the book', () {
      expect(book.locationAt(0), const EpubLocation(0, 0));
      expect(book.locationAt(1).section, 1);
      expect(book.locationAt(double.nan), const EpubLocation(0, 0));
      expect(book.resolve('OEBPS/b.xhtml', 'unknown'), const EpubLocation(1, 0));
      expect(book.resolve('OEBPS/zzz.xhtml', null), isNull);
    });
  });
}
