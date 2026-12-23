import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/util/books/recent_books.dart';

final _now = DateTime(2026, 12, 23);

/// `Naruto T03`, added [daysAgo], in its series' folder or in the library itself.
BookModel _file(String name, {int daysAgo = 1, bool read = false, String? folder}) => BookModel(
  name: name,
  id: name,
  path: '/data/books/$name.cbz',
  parentName: null,
  overview: OverviewModel(dateAdded: _now.subtract(Duration(days: daysAgo))),
  parentId: folder ?? name.split(' ').first,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: UserData(played: read),
  canDownload: true,
  canDelete: false,
);

void main() {
  test('one entry per series, in the order of the newest file; a lone book stands alone', () {
    final recent = groupRecentBooks(
      [
        _file('Naruto T04'),
        _file('Candide', folder: 'library'),
        _file('Naruto T03'),
        _file('Spirou T09', daysAgo: 2),
        _file('Horla', folder: 'library', daysAgo: 3),
        _file('Naruto T02', daysAgo: 40),
      ],
      rootId: 'library',
      now: _now,
    );
    expect(recent.map((e) => (e.folderId, e.newest.name, e.news)), [
      ('Naruto', 'Naruto T04', const NewBooks(tomes: 2)),
      (null, 'Candide', const NewBooks(others: 1)),
      ('Spirou', 'Spirou T09', const NewBooks(tomes: 1)),
      (null, 'Horla', const NewBooks(others: 1)),
    ]);
  });

  test('what was read, or is old, is not new', () {
    final recent = groupRecentBooks(
      [_file('Naruto T04', read: true), _file('Naruto Ch 0030'), _file('Spirou T01', daysAgo: 15)],
      rootId: 'library',
      now: _now,
    );
    expect(recent.map((e) => e.news), [const NewBooks(chapters: 1), const NewBooks()]);
  });

  test('a whole new series, only when none of its files is missing or old', () {
    NewBooks news(List<BookModel> files, int? childCount) => newsOf(
      groupRecentBooks(files, rootId: 'library', now: _now).single,
      childCount: childCount,
      now: _now,
    );
    final two = [_file('Naruto T02'), _file('Naruto T01', read: true)];
    // Read ones count: it is the size of the series.
    expect(news(two, 2), const NewBooks(tomes: 2, wholeSeries: true));
    // Older tomes exist, not loaded or loaded.
    expect(news(two, 72), const NewBooks(tomes: 1));
    expect(news([...two, _file('Naruto T00', daysAgo: 40)], 3), const NewBooks(tomes: 1));
    expect(news(two, null), const NewBooks(tomes: 1));
    // All read: nothing to say.
    expect(news([_file('Naruto T01', read: true)], 1).total, 0);
  });

  test('texts', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(const NewBooks().text(fr), isNull);
    expect(const NewBooks(tomes: 2).text(fr), '2 nouveaux tomes');
    expect(const NewBooks(chapters: 1).text(fr), '1 nouveau chapitre');
    expect(const NewBooks(tomes: 2, chapters: 3).text(fr), '5 nouveautés');
    expect(const NewBooks(tomes: 72, chapters: 3, wholeSeries: true).text(fr), 'Nouvelle série · 72 tomes');
    expect(const NewBooks(chapters: 12, wholeSeries: true).text(fr), 'Nouvelle série · 12 chapitres');
    expect(const NewBooks(others: 2, wholeSeries: true).text(fr), 'Nouvelle série');
  });
}
