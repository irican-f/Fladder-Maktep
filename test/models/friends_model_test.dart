import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/friends/friends_model.dart';
import 'package:fladder/models/notifications/notification_feed.dart';

void main() {
  test('each relationship state offers its actions', () {
    expect(friendActions(FriendState.none), [FriendAction.request]);
    expect(friendActions(FriendState.received), [FriendAction.accept, FriendAction.decline]);
    expect(friendActions(FriendState.sent), [FriendAction.cancel]);
    expect(friendActions(FriendState.friend), [FriendAction.remove]);
  });

  test('parses the overview, search states and profile', () {
    final overview = FriendsOverview.fromJson({
      'Friends': [
        {'UserId': 'a', 'Name': 'Léa', 'PrimaryImageTag': 't', 'Since': '2026-12-01T10:00:00Z'},
      ],
      'Received': [
        {'UserId': 'b', 'Name': 'Tom'},
      ],
      'sent': [
        {'userId': 'c', 'name': 'Max'},
      ],
    });
    expect(overview.friends.single.state, FriendState.friend);
    expect(overview.friends.single.since, DateTime.utc(2026, 12, 1, 10));
    expect(overview.received.single.state, FriendState.received);
    expect(overview.sent.single.name, 'Max');

    expect(FriendUser.fromJson({'UserId': 'd', 'Name': 'X', 'State': 'Received'}).state, FriendState.received);
    expect(FriendUser.fromJson({'UserId': 'd', 'Name': 'X', 'State': 'odd'}).state, FriendState.none);

    final profile = FriendUser.fromJson({
      'UserId': 'a',
      'Name': 'Léa',
      'RatingCount': 12,
      'FriendsSince': '2026-12-01',
    });
    expect(profile.ratingCount, 12);
    expect(profile.since, DateTime(2026, 12, 1));
  });

  test('parses the live server answers', () {
    // Captured from the 8097 test server (friends-api.md).
    final overview = FriendsOverview.fromJson({
      'Friends': [
        {'UserId': 'd8ddba1c711f45cb8c2630203c63ae80', 'Name': 'fladder2', 'Since': '2026-12-16T11:48:10.1758905Z'},
      ],
      'Received': [],
      'Sent': [],
    });
    expect(overview.friends.single.since, isNotNull);
    expect(FriendUser.fromJson({'UserId': 'd8dd', 'Name': 'fladder2', 'State': 'sent'}).state, FriendState.sent);
    final own = FriendUser.fromJson({'UserId': 'e3b2', 'Name': 'fladder', 'RatingCount': 3});
    expect((own.ratingCount, own.since, own.imageTag), (3, null, null));
    final reviews = reviewsByItem([
      {
        'ItemId': '2b9dd96aeb28bda2952015670111f9d5',
        'Score': 9,
        'Comment': 'Toujours aussi tendu, la fin est parfaite.',
        'CreatedAt': '2026-12-15T23:28:22.5371496Z',
        'UpdatedAt': '2026-12-15T23:28:22.5371496Z',
      },
      {'ItemId': '97852caa3a20ac5b3efa02d1dcb46c7d', 'Score': 5, 'CreatedAt': '2026-12-15T23:28:36.8232414Z'},
    ]);
    expect(reviews['2b9dd96aeb28bda2952015670111f9d5']!.score, 9);
    expect(reviews['97852caa3a20ac5b3efa02d1dcb46c7d']!.comment, isNull);
    final feed = FeedItem.fromJson({
      'Id': '0c95',
      'Type': 'friend.accepted',
      'Date': '2026-12-16T11:45:36.037257Z',
      'Read': false,
      'Name': 'fladder2',
      'UserId': 'd8ddba1c711f45cb8c2630203c63ae80',
    });
    expect((feed.isFriend, feed.userId, feed.name), (true, 'd8ddba1c711f45cb8c2630203c63ae80', 'fladder2'));
  });

  test('the direction button names each ratings sort like the library', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    String label(RatingsSort sort) => ratingsDirectionLabel(sort, descending: sort.descendingByDefault, l10n: fr);
    expect(label(RatingsSort.theirScore), fr.sortBestRated);
    expect(label(RatingsSort.dateRated), fr.sortNewest);
    expect(label(RatingsSort.productionYear), fr.sortNewest);
    expect(label(RatingsSort.sortName), fr.sortAtoZ);
    expect(ratingsDirectionLabel(RatingsSort.theirScore, descending: false, l10n: fr), fr.sortWorstRated);
    expect(ratingsDirectionLabel(RatingsSort.sortName, descending: true, l10n: fr), fr.sortZtoA);
  });

  test('reviews lookup is keyed by item id', () {
    final reviews = reviewsByItem([
      {'ItemId': 'x', 'Score': 9, 'Comment': 'Génial'},
      {'ItemId': '', 'Score': 3},
    ]);
    expect(reviews.keys, ['x']);
    expect(reviews['x']!.comment, 'Génial');
  });

  test('friend notifications read the other user, flat or under Data', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    final request = FeedItem.fromJson({'Id': '1', 'Type': 'friend.request', 'UserId': 'u', 'Name': 'Tom'});
    expect(request.isFriend, isTrue);
    expect(request.userId, 'u');
    expect(feedItemText(request, fr).title, 'Tom veut être votre ami');

    final accepted = FeedItem.fromJson({
      'Id': '2',
      'Type': 'friend.accepted',
      'Data': {'UserId': 'v', 'UserName': 'Léa'},
    });
    expect(accepted.userId, 'v');
    expect(feedItemText(accepted, fr).title, "Léa a accepté votre demande d'ami");
  });
}
