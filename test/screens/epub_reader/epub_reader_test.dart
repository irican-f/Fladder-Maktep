import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/epub/epub_archive.dart';
import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_parser.dart';
import 'package:fladder/models/books/epub/epub_progress.dart';
import 'package:fladder/models/books/epub/epub_reader_settings.dart';
import 'package:fladder/models/books/epub_position.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/epub_reader_provider.dart';
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/screens/epub_reader/epub_reader_controls.dart';
import 'package:fladder/screens/epub_reader/epub_reader_screen.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/util/poster_defaults.dart';
import 'package:fladder/util/themes_data.dart';
import 'package:fladder/widgets/shared/focus_row.dart';

import '../../models/books/epub/epub_builder.dart';

BookModel _book(int volume, {double at = 0, bool played = false}) => BookModel(
  parentName: null,
  path: '/books/Roman/Roman T0$volume.epub',
  name: 'Roman',
  id: 'book$volume',
  overview: const OverviewModel(),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: UserData(playbackPositionTicks: EpubPosition.toTicks(at), played: played),
  canDownload: false,
  canDelete: false,
);

class _Series extends BookDetailsProviderNotifier {
  _Series(super.ref, List<BookModel> books) {
    state = BookProviderModel(chapters: books);
  }
}

/// Three sections of forty numbered paragraphs, and notes.
Uint8List _novel() => zipEpub({
  'OEBPS/content.opf': opf({'a': 'a.xhtml', 'b': 'b.xhtml', 'c': 'c.xhtml', 'n': 'n.xhtml'}),
  for (final name in ['a', 'b', 'c'])
    'OEBPS/$name.xhtml': page(
      '<h1>Partie $name</h1><p id="top"><a href="n.xhtml#n2">appel-$name</a></p>'
      '${[for (var i = 0; i < 40; i++) '<p>[$name$i] ${'un mot ' * 30}</p>'].join()}',
    ),
  'OEBPS/n.xhtml': page('<h1>Notes</h1><p id="n1">premiere note</p><p id="n2">seconde note</p>'),
});

void main() {
  late List<String> reports;
  late SharedPreferences preferences;
  late FocusNode behind;

  setUp(() async {
    reports = [];
    behind = FocusNode();
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
      'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
      (_) async => const StandardMessageCodec().encodeMessage(<Object?>[null]),
    );
  });

  Future<void> open(
    WidgetTester tester, {
    required BookModel book,
    List<BookModel>? series,
    Uint8List? bytes,
    InputDevice input = InputDevice.pointer,
    Size size = const Size(800, 600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = bytes ?? _novel();
    final file = await tester.runAsync(() async {
      try {
        return EpubFile(await parseEpub(data), EpubArchive.open(data));
      } on EpubException catch (e) {
        return e;
      }
    });
    final books = series ?? [book];
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          bookDetailsProvider.overrideWith((ref, id) => _Series(ref, books)),
          for (final book in books) ...[
            epubFileProvider(book.id).overrideWith((ref) async => file is EpubFile ? file : throw file!),
            epubProgressProvider(book.id, book.isReread).overrideWith((ref) {
              final progress = EpubProgress(
                isReread: book.isReread,
                savePosition: (fraction) async => reports.add('${book.id} save'),
                markRead: () async => reports.add('${book.id} read'),
              );
              ref.onDispose(progress.flush);
              return progress;
            }),
          ],
        ],
        child: AdaptiveLayout(
          data: AdaptiveLayoutModel(
            viewSize: input == InputDevice.dPad ? ViewSize.television : ViewSize.desktop,
            layoutMode: LayoutMode.single,
            inputDevice: input,
            platform: TargetPlatform.android,
            isDesktop: false,
            posterDefaults: const PosterDefaults(size: 100, ratio: 1),
            controller: const {},
            sideBarWidth: 0,
            topBarHeight: 0,
            statusBarHeight: 0,
          ),
          child: ThemesData(
            light: ThemeData(colorSchemeSeed: Colors.green),
            dark: ThemeData.dark(),
            child: MaterialApp(
              locale: const Locale('fr'),
              localizationsDelegates: FladderLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Builder(
                builder: (context) => Center(
                  child: FocusRow(
                    child: TextButton(
                      focusNode: behind,
                      onPressed: () => openEpubReader(context, book: book, provider: bookDetailsProvider('series')),
                      child: const Text('accueil'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('accueil'));
    await tester.pumpAndSettle();
  }

  Finder text(String text) => find.textContaining(text, findRichText: true);

  /// The numbered paragraph at the top of the screen.
  String topParagraph(WidgetTester tester) {
    final tops = <String, double>{};
    for (final element in text('[').evaluate()) {
      final label = RegExp(r'\[(\w+)\]').firstMatch((element.widget as RichText).text.toPlainText())?[1];
      final box = element.renderObject! as RenderBox;
      if (label != null && box.localToGlobal(Offset(0, box.size.height)).dy > 1) {
        tops[label] = box.localToGlobal(Offset.zero).dy;
      }
    }
    return tops.entries.reduce((a, b) => a.value < b.value ? a : b).key;
  }

  Future<double> fractionOf(WidgetTester tester, String paragraph) async {
    final book = (await tester.runAsync(() => parseEpub(_novel())))!;
    for (final (index, section) in book.sections.indexed) {
      for (final (i, block) in section.blocks.indexed) {
        if (block.html.contains('[$paragraph]')) {
          return book.fractionOf(EpubLocation(index, section.startOf(i)));
        }
      }
    }
    throw StateError(paragraph);
  }

  testWidgets('opens at the saved paragraph, whatever the screen', (tester) async {
    final at = await fractionOf(tester, 'b17');
    for (final size in const [Size(360, 640), Size(1600, 900)]) {
      await open(
        tester,
        book: _book(1, at: at),
        size: size,
      );
      expect(topParagraph(tester), 'b17', reason: '$size');
      expect(reports, isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('another text size or window width keeps the paragraph', (tester) async {
    await open(tester, book: _book(1, at: await fractionOf(tester, 'b17')));
    tester.view.physicalSize = const Size(420, 700);
    await tester.pumpAndSettle();
    expect(topParagraph(tester), 'b17');
    final container = ProviderScope.containerOf(tester.element(find.byType(EpubReaderScreen)));
    final settings = container.read(epubReaderPreferencesProvider);
    container.read(epubReaderPreferencesProvider.notifier).change(settings.copyWith(fontSize: 30));
    await tester.pumpAndSettle();
    expect(topParagraph(tester), 'b17');
    expect(preferences.getString('epubReaderSettings'), contains('30'));
  });

  testWidgets('only lays out what is near the screen', (tester) async {
    await open(tester, book: _book(1, at: await fractionOf(tester, 'b20')));
    expect(text('[b').evaluate().length, lessThan(25));
    expect(text('[a'), findsNothing);
  });

  testWidgets('keyboard: scroll, sections, position saved on leaving', (tester) async {
    await open(tester, book: _book(1));
    expect(topParagraph(tester), 'a0');
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    expect(topParagraph(tester), isNot('a0'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(topParagraph(tester), 'b0');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(topParagraph(tester), 'a0');
    expect(reports, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(EpubReaderScreen), findsNothing);
    expect(reports, ['book1 save']);
  });

  testWidgets('scrolling down at the end of a section goes on to the next one', (tester) async {
    await open(tester, book: _book(1));
    for (var i = 0; i < 60 && text('[b0]').evaluate().isEmpty; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
    }
    expect(topParagraph(tester), 'b0');
  });

  testWidgets('remote: OK shows the controls, Back hides them then closes', (tester) async {
    await open(tester, book: _book(1), input: InputDevice.dPad);
    AnimatedOpacity controls() =>
        tester.widget(find.ancestor(of: find.byType(EpubReaderControls), matching: find.byType(AnimatedOpacity)).first);
    expect(controls().opacity, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(controls().opacity, 1);
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(focused.findAncestorWidgetOfExactType<EpubReaderControls>(), isNotNull);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(controls().opacity, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(topParagraph(tester), 'b0');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EpubReaderScreen), findsNothing);
  });

  testWidgets('remote: the end marks as read and leads to the next book, which closes to the start', (tester) async {
    final books = [_book(1), _book(2)];
    await open(tester, book: books.first, series: books, input: InputDevice.dPad);
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
    }
    // The notes are short: the end shows as soon as they are reached.
    expect(reports, ['book1 save', 'book1 read']);
    // To the bottom, then onto the button.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Lire la suite : Roman · Tome 2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(EpubReaderScreen), findsOneWidget);
    expect(tester.widget<EpubReaderScreen>(find.byType(EpubReaderScreen)).book.id, 'book2');
    expect(topParagraph(tester), 'a0');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EpubReaderScreen), findsNothing);
    expect(find.text('accueil'), findsOneWidget);
    expect(reports, ['book1 save', 'book1 read']);
  });

  testWidgets('keyboard, bars shown at first: the end leads to the next book too', (tester) async {
    final books = [_book(1), _book(2)];
    await open(tester, book: books.first, series: books, size: const Size(1000, 800));
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
    }
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(tester.widget<EpubReaderScreen>(find.byType(EpubReaderScreen)).book.id, 'book2');
  });

  testWidgets('the page behind cannot keep the focus', (tester) async {
    await open(tester, book: _book(1), input: InputDevice.dPad);
    var changes = 0;
    void count() => changes++;
    FocusManager.instance.addListener(count);
    behind.requestFocus();
    await tester.pumpAndSettle();
    FocusManager.instance.removeListener(count);
    expect(changes, lessThan(4));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(topParagraph(tester), 'b0');
  });

  testWidgets('links take the colour of the page', (tester) async {
    await open(tester, book: _book(1));
    final container = ProviderScope.containerOf(tester.element(find.byType(EpubReaderScreen)));
    container
        .read(epubReaderPreferencesProvider.notifier)
        .change(container.read(epubReaderPreferencesProvider).copyWith(colors: EpubColors.sepia));
    await tester.pumpAndSettle();
    final colors = <Color?>{};
    (tester.widget<RichText>(text('appel-a')).text as TextSpan).visitChildren((span) {
      if (span is TextSpan && (span.text ?? '').contains('appel')) {
        colors.add(span.style?.color);
      }
      return true;
    });
    expect(colors, {ThemeData(colorSchemeSeed: Colors.green).colorScheme.primary});
  });

  testWidgets('a note opens and leads back, without marking the book as read', (tester) async {
    await open(tester, book: _book(1, at: await fractionOf(tester, 'b0')));
    // The link sits just above the first numbered paragraph.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring('appel-b'));
    await tester.pumpAndSettle();
    expect(text('seconde note'), findsOneWidget);
    await tester.tap(find.text("Revenir où j'en étais"));
    await tester.pumpAndSettle();
    expect(text('appel-b'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(reports, ['book1 save']);
  });

  testWidgets('a small picture keeps its size', (tester) async {
    final icon = File('web/favicon.png').readAsBytesSync();
    await open(
      tester,
      book: _book(1),
      bytes: zipEpub({
        'OEBPS/content.opf': opf({'a': 'a.xhtml'}),
        'OEBPS/a.xhtml': page('<p>texte</p><p><img src="i.png"/></p>'),
        'OEBPS/i.png': icon,
      }),
    );
    await tester.runAsync(
      () => precacheImage(tester.widget<Image>(find.byType(Image)).image, tester.element(find.byType(Image))),
    );
    await tester.pumpAndSettle();
    final size = tester.getSize(find.byType(RawImage));
    expect(size.width, inInclusiveRange(1, 200));
    expect(tester.getCenter(find.byType(RawImage)).dx, closeTo(400, 1));
  });

  testWidgets('the bars go away while reading, a tap brings them back', (tester) async {
    await open(tester, book: _book(1));
    double opacity() => tester
        .widget<AnimatedOpacity>(
          find.ancestor(of: find.byType(EpubReaderControls), matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;
    expect(opacity(), 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(opacity(), 0);
    await tester.tapAt(const Offset(400, 300));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
  });

  testWidgets('read stays read', (tester) async {
    await open(tester, book: _book(1, played: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(reports, isEmpty);
  });

  testWidgets('a broken file says so and closes', (tester) async {
    await open(tester, book: _book(1), bytes: Uint8List(10), input: InputDevice.dPad);
    expect(find.text('Ce fichier EPUB est abîmé, il ne peut pas être lu.'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(EpubReaderScreen), findsNothing);
  });

  testWidgets('table of contents and display settings open with the remote', (tester) async {
    await open(tester, book: _book(1), input: InputDevice.dPad);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(topParagraph(tester), 'b0');

    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Taille du texte'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('16'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
