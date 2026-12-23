import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/loaded_image.dart';
import 'package:fladder/util/books/pdf_pages.dart';

/// Two pages: A5, then a strip 100 wide and 900 tall.
String _pdf() {
  final buffer = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final object in [
    '<</Type/Catalog/Pages 2 0 R>>',
    '<</Type/Pages/Count 2/Kids[3 0 R 4 0 R]>>',
    '<</Type/Page/Parent 2 0 R/MediaBox[0 0 420 595]>>',
    '<</Type/Page/Parent 2 0 R/MediaBox[0 0 100 900]>>',
  ]) {
    offsets.add(buffer.length);
    buffer.write('${offsets.length} 0 obj\n$object\nendobj\n');
  }
  final xref = buffer.length;
  buffer.write('xref\n0 5\n0000000000 65535 f \n');
  for (final offset in offsets) {
    buffer.write('${'$offset'.padLeft(10, '0')} 00000 n \n');
  }
  buffer.write('trailer<</Size 5/Root 1 0 R>>\nstartxref\n$xref\n%%EOF');
  return buffer.toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // No plugin in tests.
    Pdfrx.cacheDirectoryPath = '.';
  });

  test('pages are drawn at the size of the screen, sharper when zoomed, within the limit', () async {
    final source = await openPdf(() => PdfDocument.openData(utf8.encode(_pdf())));
    addTearDown(source.dispose);
    expect(source.pages.map((page) => (page.width, page.height)), [(420.0, 595.0), (100.0, 900.0)]);

    Future<Size> draw(ImageProvider provider) async {
      final image = await (provider as LoadedImage).load();
      final size = Size(image.width.toDouble(), image.height.toDouble());
      image.dispose();
      return size;
    }

    final page = source.pages.first;
    expect(await draw(page.tileImage(0, viewWidth: 840)), const Size(840, 1190));
    expect(await draw(page.tileImage(0, viewWidth: 840, zoom: 2)), const Size(1680, 2380));
    expect((await draw(page.tileImage(0, viewWidth: 3000, zoom: 5))).height, BookPage.maxSide);
    expect((await draw(page.image(const Size(840, 5000)))).width, 1680);

    final strip = source.pages.last;
    expect(strip.tileCount, 5);
    expect(await draw(strip.tileImage(4, viewWidth: 200)), const Size(200, 200));
  });

  test('a damaged PDF says so', () async {
    await expectLater(
      openPdf(() => PdfDocument.openData(utf8.encode('%PDF-1.4 broken'))),
      throwsA(isA<BookOpenException>().having((e) => e.failure, 'failure', BookFailure.unreadable)),
    );
  });
}
