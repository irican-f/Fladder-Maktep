import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/books/book_unit.dart';
import 'package:fladder/models/books/epub_position.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/items/watched_state.dart';
import 'package:fladder/screens/library_search/widgets/library_views.dart';
import 'package:fladder/util/books/book_labels.dart';

BookModel book(String? path, {String name = 'Item name', List<String> tags = const [], int ticks = 0}) => BookModel(
  name: name,
  id: path ?? name,
  path: path,
  parentName: null,
  overview: OverviewModel(tags: tags),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: UserData(playbackPositionTicks: ticks, progress: ticks > 0 ? 1 : 0),
  canDownload: false,
  canDelete: false,
);

void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));

  test('titles outside the series screen', () {
    expect(book('/data/books/Goze Hotaru/Goze Hotaru T05.cbz').displayTitle(fr), 'Goze Hotaru · Tome 5');
    expect(book('/data/books/One Piece/One Piece Ch 0043.5.cbz').displayTitle(fr), 'One Piece · Chapitre 43,5');
    expect(book(r'D:\Books\Tower Dungeon - Tome 04.cbz').displayTitle(fr), 'Tower Dungeon · Tome 4');
    expect(book('/data/books/À tes côtés.epub', name: 'À tes côtés').displayTitle(fr), 'À tes côtés');
    expect(book(null, name: 'Goze Hotaru T05').displayTitle(fr), 'Goze Hotaru T05');
  });

  test('decimal chapters follow the language, thousands are not grouped', () {
    final en = lookupAppLocalizations(const Locale('en'));
    expect(const BookUnit.chapter(43, 5).numberText(fr), '43,5');
    expect(const BookUnit.chapter(43, 5).numberText(en), '43.5');
    expect(const BookUnit.chapter(1096).numberText(fr), '1096');
    expect(const BookUnit.tome(5).numberText(fr), '5');
    for (final locale in AppLocalizations.supportedLocales) {
      expect(const BookUnit.chapter(7).numberText(lookupAppLocalizations(locale)), isNotEmpty);
    }
  });

  test('chapters of a tome', () {
    expect(book('/a T05.cbz', tags: ['chapters:36-44']).rangeLabel(fr), 'ch. 36 à 44');
    expect(book('/a T05.cbz', tags: ['chapters:7-7']).rangeLabel(fr), 'ch. 7');
    expect(book('/a T05.cbz').rangeLabel(fr), isNull);
    expect(book('/a T05.cbz', tags: ['chapters:36-44']).rangeLabel(fr, short: true), 'ch. 36 à 44');
    BookModel holes(List<String> ranges) => book('/a T05.cbz', tags: [for (final range in ranges) 'chapters:$range']);
    expect(holes(['51-59', '61-62']).rangeLabel(fr), 'ch. 51 à 59, 61 et 62');
    expect(holes(['51-59', '61-61']).rangeLabel(fr), 'ch. 51 à 59 et 61');
    expect(holes(['0-3', '5-5', '7-9']).rangeLabel(fr), 'ch. 0 à 3, 5 et 7 à 9');
    expect(holes(['51-59', '61-62']).rangeLabel(fr, short: true), 'ch. 51 à 62 sauf 60');
    expect(holes(['51-55', '61-62']).rangeLabel(fr, short: true), 'ch. 51 à 62, incomplet');
  });

  test('a percentage in an EPUB, a page elsewhere', () {
    final epub = book('/a T01.epub', ticks: EpubPosition.toTicks(0.42));
    expect(epub.positionLabel(fr), '42 %');
    expect(epub.playButtonLabel(fr), 'Continuer - 42 %');
    expect((epub.watchedState(fr) as PartiallyPlayed).label, '42 %');
    expect(book('/a T01.cbz', ticks: 120000).positionLabel(fr), 'Page 12');
  });

  test('on a tile the number has its own line', () {
    final chapter = book('/data/books/One Piece/One Piece Ch 1096.cbz');
    expect(chapter.tileTitle(fr), 'One Piece');
    expect(chapter.tileSubText(fr), 'Chapitre 1096');
    final novel = book('/data/books/À tes côtés.epub', name: 'À tes côtés');
    expect(novel.tileTitle(fr), 'À tes côtés');
    expect(novel.tileSubText(fr), isNull);
  });

  test('formats the app can\'t open', () {
    expect(book('/a T01.cbr').unsupportedLabel(fr), 'Format CBR non pris en charge');
    expect(book('/a T01.pdf').unsupportedLabel(fr), isNull);
    expect(book(null).unsupportedLabel(fr), isNull);
  });

  testWidgets('chapter ranges are not a tag to group by', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final books = [
      book('/a T01.cbz', tags: ['chapters:1-9', 'Seinen']),
      book('/a T02.cbz', tags: ['Seinen', 'chapters:10-18']),
    ];
    expect(groupByList(context, books, true).keys, ['Seinen']);
  });
}
