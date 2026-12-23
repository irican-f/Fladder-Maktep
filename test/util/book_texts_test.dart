import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/util/book_texts.dart';
import 'package:fladder/util/jellybot_ready_notifications.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final fr = lookupAppLocalizations(const Locale('fr'));

  group('what arrived', () {
    String line(List<String> labels, {int? count}) => bookUnitsLine(labels, fr, count: count);

    test('up to three units are named, in order', () {
      expect(line(['T04']), 'Tome 4 disponible');
      expect(line(['Ch 1097', 'Ch 1096']), 'Chapitres 1096 et 1097 disponibles');
      expect(line(['T10', 'T09', 'T11']), 'Tomes 9, 10 et 11 disponibles');
      expect(line(['Ch 43.5']), 'Chapitre 43,5 disponible');
      expect(line(['Ch 1096', 'T04']), 'Tome 4 et chapitre 1096 disponibles');
      expect(bookUnitsLine(['T04', 'T05'], en), 'Volumes 4 and 5 available');
    });

    test('counts beyond three', () {
      expect(line(['T01', 'T02', 'T03', 'T04']), '4 tomes disponibles');
      expect(line(['T01', 'T02', 'T03', 'Ch 12']), '3 tomes et 1 chapitre disponibles');
    });

    test('labels missing, unreadable or fewer than the count', () {
      expect(line([]), 'Prêt à lire');
      expect(line(['']), 'Prêt à lire');
      expect(line(['Vol. spécial']), 'Prêt à lire');
      expect(line([], count: 5), '5 nouveautés à lire');
      expect(line(['T04'], count: 3), '3 nouveautés à lire');
      expect(line(['T04', '']), '2 nouveautés à lire');
      expect(line(['T04'], count: 1), 'Tome 4 disponible');
    });
  });

  test('a JellyBot event and a JellyMaktep row say the same', () {
    final event = ReadyNotificationDto.fromJson({
      'id': 3,
      'kind': 'NewBooks',
      'title': 'Goze Hotaru',
      'jellyfinItemId': 'book',
      'seriesId': null,
      'episodeNumbers': <int>[],
      'bookUnits': ['T04'],
    });
    final notification = jellybotNotificationModel(event, fr)!;
    expect((notification.title, notification.subtitle), ('Goze Hotaru', 'Tome 4 disponible'));
    expect(notification.payLoad, contains('book'));

    final row = FeedItem.fromJson({
      'Id': 'a',
      'Type': 'jellybot.ready',
      'ItemId': 'book',
      'Name': 'Goze Hotaru',
      'Kind': 'NewBooks',
      'BookUnits': ['T04'],
      'Count': 1,
    });
    expect(feedItemText(row, fr), (title: 'Goze Hotaru', body: 'Tome 4 disponible'));
  });

  test('a row from an older plugin only has the count; an unknown kind stays readable', () {
    const old = FeedItem(id: 'a', type: 'jellybot.ready', name: 'One Piece', kind: 'NewBooks', count: 2);
    expect(feedItemText(old, fr).body, '2 nouveautés à lire');
    const unknown = FeedItem(id: 'b', type: 'jellybot.ready', name: 'One Piece', kind: 'NewComics');
    expect(feedItemText(unknown, fr), (title: 'One Piece', body: fr.jellybotReadyToWatch));
    expect(
      jellybotKindLine(ReadyNotificationDto.fromJson({'id': 1, 'kind': 'NewComics'}), fr),
      fr.jellybotReadyToWatch,
    );
  });

  test('counts: a book without a number is not "0 tome"', () {
    expect(bookCountsText(fr, tomes: 12, chapters: 3), '12 tomes et 3 chapitres');
    expect(bookCountsText(fr, tomes: 1), '1 tome');
    expect(bookCountsText(fr, tomes: 0, chapters: 0), isNull);
    expect(bookCountsText(fr), isNull);
    expect(bookListedText(fr, const AddBookDto(tomes: 12, chapters: 0, atLeast: true)), 'au moins 12 tomes');
    expect(bookListedText(fr, const AddBookDto(tomes: 0, chapters: 0, atLeast: true)), isNull);
    expect(bookOnServerText(fr, const AddBookDto(tomesOnServer: 3)), '3 tomes sur le serveur');
    expect(bookOnServerText(fr, const AddBookDto(tomesOnServer: 0, chaptersOnServer: 0)), isNull);
  });
}
