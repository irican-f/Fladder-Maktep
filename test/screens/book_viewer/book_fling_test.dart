import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/screens/book_viewer/book_vertical_reader.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/util/books/archive_page.dart';
import 'package:fladder/util/books/book_ranges.dart';
import 'package:fladder/util/books/book_source.dart';
import 'package:fladder/util/books/page_stream.dart';
import 'package:fladder/util/books/zip_index.dart';

import '../../util/books/support/range_server.dart';

late ui.Image _pixel;

class _Loaded extends ImageProvider<_Loaded> {
  const _Loaded();

  @override
  Future<_Loaded> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Loaded key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: _pixel.clone())));
}

class _Shown extends ArchivePage {
  _Shown(PixelSize size) : super(width: size.width.toDouble(), height: size.height.toDouble());

  @override
  ImageProvider get source => const _Loaded();

  @override
  ImageProvider strip(int tile) => const _Loaded();
}

class _Memory implements PageStore {
  @override
  Map<int, ArchivePage> get kept => const {};

  @override
  int? get room => null;

  @override
  bool isLost(ArchivePage content) => false;

  @override
  Future<({ArchivePage content, int length})> put(int page, Uint8List packed, int method, int limit) async {
    final (page: checked, :length) = unpackAndCheck(packed, method, limit);
    return (content: _Shown(checked.size), length: length);
  }

  @override
  void drop(int page, ArchivePage content) {}

  @override
  Future<void> dispose() async {}
}

/// A line that answers when the test says so.
class _Line extends BookRanges {
  _Line(this.file) : super(Uri(), const {});

  final Uint8List file;
  final List<int> asked = [];
  final Completer<void> opens = Completer();

  @override
  Future<Stream<List<int>>> open(int from, int end, Completer<void> abort) async {
    asked.add(from);
    await Future.any([opens.future, abort.future]);
    return abort.isCompleted ? const Stream.empty() : Stream.value(Uint8List.sublistView(file, from, end));
  }
}

void main() {
  setUpAll(() async => _pixel = await createTestImage(width: 1, height: 1));

  testWidgets('a fling over pages that are not there asks for where it lands, and nothing jumps', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    const width = 1080 / 2.625;
    // Taller than the guess, all of them.
    final file = comicFile([for (var i = 1; i <= 80; i++) pageImage(i, width: 20, height: 60)]);
    final end = findZipEnd(file, file.length)!;
    final entries = readZipIndex(Uint8List.sublistView(file, end.offset, end.offset + end.length), end)!;
    final line = _Line(file);
    final stream = PageStream(
      entries: entries,
      ranges: line,
      store: _Memory(),
      limits: const BookLoadingLimits(wholeBook: WholeBook.never),
    );
    addTearDown(stream.stop);
    final controller = BookViewController();
    addTearDown(controller.dispose);
    BookSpot? last;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: FladderLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BookVerticalReader(
          pages: stream.pages,
          initialPage: 1,
          viewController: controller,
          onScrolled: (spot) => last = spot,
          onShown: (first, last) => stream.focus(first - 1, last: last - 1),
          onPageChanged: (_) {},
          onZoomChanged: (_) {},
          onEndVisible: (_) {},
          endPage: const SizedBox(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    int pageOf(int from) => entries.indexWhere((entry) => entry.start == from) + 1;
    expect(line.asked.map(pageOf), [1]);
    line.asked.clear();

    double offset() => tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
    controller.fling!(-9000);
    await tester.pump();
    final offsets = [offset()];
    while (tester.hasRunningAnimations && offsets.length < 400) {
      await tester.pump(const Duration(milliseconds: 16));
      offsets.add(offset());
      // The spinners always turn: over once it stands still.
      if (offsets.length > 20 && offsets.last == offsets[offsets.length - 10]) {
        break;
      }
    }
    await tester.pump(const Duration(milliseconds: 300));
    final landed = last!.page;
    expect(landed, greaterThan(8), reason: 'far enough to pass pages by');
    // Always forward, and slower and slower.
    final steps = [for (var i = 1; i < offsets.length; i++) offsets[i] - offsets[i - 1]];
    for (var i = 1; i < steps.length; i++) {
      expect(steps[i], inInclusiveRange(-0.01, steps[i - 1] + 0.5), reason: 'frame $i');
    }
    final asked = line.asked.map(pageOf).toList();
    // The last pages go by slowly enough to be read, and a request brings the next ones too. Those passed at speed are
    // never asked for.
    expect(asked, isNotEmpty);
    expect(asked.every((page) => page >= landed - 4 && page <= landed), isTrue, reason: '$asked, landed on $landed');
    expect(asked.length, lessThanOrEqualTo(3), reason: '$asked, landed on $landed');

    // Nothing the user sees moves when the pages come: the same page, at the same part of it.
    final before = last!;
    line.opens.complete();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(stream.pages[landed - 1].arrival, PageArrival.there);
    expect(stream.pages[landed - 1].aspect, 3);
    expect(last!.page, before.page);
    expect(last!.fraction, closeTo(before.fraction, 0.001));
    expect(offset(), closeTo(StripLayout(stream.pages).offsetOf(landed, width) + before.fraction * 3 * width, 1));
    expect(stream.pages[landed ~/ 2].arrival, PageArrival.awaited);
    expect(tester.takeException(), isNull);
  });
}
