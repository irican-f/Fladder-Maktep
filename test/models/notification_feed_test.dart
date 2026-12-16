import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/notifications/notification_feed.dart';

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final fr = lookupAppLocalizations(const Locale('fr'));

  group('feed item -> text', () {
    test('parses the plugin JSON and writes JellyBot episodes in the user language', () {
      final item = FeedItem.fromJson({
        'Id': 'a',
        'Type': 'jellybot.ready',
        'Date': '2026-12-16T10:42:13.1143186Z',
        'ItemId': 'ep',
        'SeriesId': 'show',
        'Name': 'The Office',
        'Kind': 'NewEpisodes',
        'SeasonNumber': 2,
        'EpisodeNumbers': [3, 4],
      });
      expect(item.read, isFalse);
      expect(feedItemText(item, en), (title: 'The Office', body: en.jellybotKindEpisodes(2, '3–4')));
      expect(feedItemText(item, fr).body, fr.jellybotKindEpisodes(2, '3–4'));
    });

    test('library.new: movie, summary, and messages keep the admin text', () {
      const movie = FeedItem(id: 'm', type: 'library.new', name: 'Heat', kind: 'Movie');
      expect(feedItemText(movie, fr), (title: 'Heat', body: fr.notificationNewInLibrary));
      const summary = FeedItem(id: 's', type: 'library.new', kind: 'Summary', count: 7);
      expect(feedItemText(summary, en).title, en.notificationNewItems(7));
      const message = FeedItem(id: 'x', type: 'message', title: 'Maintenance', body: 'Tonight **22:00**');
      expect(feedItemText(message, fr), (title: 'Maintenance', body: 'Tonight **22:00**'));
      const untitled = FeedItem(id: 'y', type: 'message', body: 'Hi');
      expect(feedItemText(untitled, en).title, en.notifications);
    });
  });

  test('Markdown preview is one plain line', () {
    expect(
      markdownPreview('# Maintenance\nServeur **indisponible de 22h à 23h**.\n\n- voir [le blog](https://x.y/) _vite_'),
      'Maintenance Serveur indisponible de 22h à 23h. voir le blog vite',
    );
  });

  group('popup once', () {
    const popup = FeedItem(id: 'p', type: 'message', delivery: 'popup');
    test('only unread popup messages, once per session', () {
      expect(popupToShow([popup], {}), popup);
      expect(popupToShow([popup], {'p'}), isNull);
      expect(popupToShow([const FeedItem(id: 'p', type: 'message', delivery: 'popup', read: true)], {}), isNull);
      expect(popupToShow([const FeedItem(id: 'i', type: 'message', delivery: 'inbox')], {}), isNull);
      expect(popupToShow([const FeedItem(id: 'j', type: 'jellybot.ready', delivery: 'popup')], {}), isNull);
    });
  });

  group('home banner', () {
    test('the newest unread banner not closed in this session', () {
      final page = FeedPage.fromJson({
        'Items': [
          {'Id': 'p', 'Type': 'message', 'Delivery': 'popup'},
          {'Id': 'b2', 'Type': 'message', 'Delivery': 'banner', 'ItemId': 'abc'},
          {'Id': 'b1', 'Type': 'message', 'Delivery': 'banner'},
          {'Id': 'b0', 'Type': 'message', 'Delivery': 'banner', 'Read': true},
        ],
      });
      expect(bannerToShow(page.items, {})?.id, 'b2');
      expect(bannerToShow(page.items, {})?.itemId, 'abc');
      expect(bannerToShow(page.items, {'b2'})?.id, 'b1');
      expect(bannerToShow(page.items, {'b2', 'b1'}), isNull);
    });

    test('the admin list order wins over the date', () {
      final page = FeedPage.fromJson({
        'Items': [
          {'Id': 'new', 'Type': 'message', 'Delivery': 'banner', 'Order': 2},
          {'Id': 'top', 'Type': 'message', 'Delivery': 'banner', 'Order': 0},
          {'Id': 'pop', 'Type': 'message', 'Delivery': 'popup', 'Order': 1},
          {'Id': 'pop0', 'Type': 'message', 'Delivery': 'popup', 'Order': 3},
        ],
      });
      expect(bannerToShow(page.items, {})?.id, 'top');
      expect(bannerToShow(page.items, {'top'})?.id, 'new');
      expect(popupToShow(page.items, {})?.id, 'pop');
    });

    test('a title replaces the web link on save', () {
      final message = ServerMessage.fromJson({
        'Delivery': 'banner',
        'ItemId': 'abc',
        'ItemName': 'Dune',
        'ActionUrl': 'https://example.com/',
      });
      expect(message.itemName, 'Dune');
      expect(message.toJson()['ItemId'], 'abc');
      expect(message.toJson()['ActionUrl'], isNull);
      expect(message.asFeedItem.isUnreadBanner, isTrue);
    });
  });

  group('cursor migration', () {
    final lastCheck = DateTime.utc(2026, 12, 16, 10);
    final page = FeedPage(
      cursor: 'c2',
      items: [
        FeedItem(id: 'new', type: 'jellybot.ready', date: lastCheck.add(const Duration(minutes: 5))),
        FeedItem(
          id: 'readElsewhere',
          type: 'jellybot.ready',
          date: lastCheck.add(const Duration(minutes: 4)),
          read: true,
        ),
        FeedItem(id: 'old', type: 'library.new', date: lastCheck.subtract(const Duration(days: 2))),
      ],
    );

    test('first contact announces only what came after the last check of the old sources', () {
      final result = newFeedItems(null, page, since: lastCheck);
      expect(result.items.map((i) => i.id), ['new']);
      expect(result.cursor, 'c2');
    });

    test('first contact on a fresh install announces nothing', () {
      expect(newFeedItems(null, page).items, isEmpty);
    });

    test('later checks announce every unread row past the cursor and keep it on an empty page', () {
      expect(newFeedItems('c1', page, since: lastCheck).items.map((i) => i.id), ['new', 'old']);
      expect(newFeedItems('c1', const FeedPage()).cursor, 'c1');
    });
  });

  test('ServerMessage reads the plugin JSON and writes it back', () {
    final message = ServerMessage.fromJson({
      'Id': 'm1',
      'Title': 'Maintenance',
      'Body': 'Tonight',
      'Color': 'red',
      'Delivery': 'popup',
      'Audience': 'users',
      'TargetUserIds': ['u1'],
      'StartUtc': '2026-12-16T20:00:00Z',
    });
    final json = message.toJson();
    expect(json['Id'], 'm1');
    expect(json['Color'], 'red');
    expect(json['TargetUserIds'], ['u1']);
    expect(json['StartUtc'], '2026-12-16T20:00:00.000Z');
    expect(json['EndUtc'], isNull);
    expect(const ServerMessage(targetUserIds: ['u1']).toJson()['TargetUserIds'], isEmpty);
    expect(ServerMessage.fromJson({}).delivery, 'inbox');
  });
}
