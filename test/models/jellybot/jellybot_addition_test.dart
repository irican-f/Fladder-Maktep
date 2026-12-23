import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_addition.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';

void main() {
  final now = DateTime(2026, 12, 13, 12);

  AdditionDto film(AdditionState state, {int? progress, String? problem, bool retrying = false, DateTime? readyAt}) =>
      AdditionDto(
        id: 'f',
        title: 'Heat',
        type: AddTitleType.movie,
        state: state,
        progress: progress,
        problem: problem,
        retrying: retrying,
        readyAt: readyAt,
        jellyfinItemId: state == AdditionState.ready ? 'item' : null,
      );

  AdditionDto series({bool newEpisode = false, DateTime? readyAt, int? ready = 3, int? total = 10}) => AdditionDto(
    id: 's',
    title: 'Shōgun',
    type: AddTitleType.series,
    season: 1,
    state: AdditionState.ready,
    newEpisodeDownloading: newEpisode,
    readyAt: readyAt,
    episodesReady: ready,
    episodesTotal: total,
    jellyfinItemId: 'series',
  );

  group('status label', () {
    test('waiting, retrying, downloading and problem', () {
      expect(additionStatusLabelOf(film(AdditionState.waiting)), AdditionStatusLabel.waiting);
      expect(additionStatusLabelOf(film(AdditionState.waiting, retrying: true)), AdditionStatusLabel.retrying);
      expect(additionStatusLabelOf(film(AdditionState.downloading, progress: 42)), AdditionStatusLabel.downloading);
      expect(additionStatusLabelOf(film(AdditionState.problem)), AdditionStatusLabel.problem);
      expect(additionStatusLabelOf(const AdditionDto()), AdditionStatusLabel.waiting);
    });

    test('a ready film is just ready', () {
      expect(additionStatusLabelOf(film(AdditionState.ready)), AdditionStatusLabel.ready);
    });

    test('a ready series shows its episodes, or the new episode while one downloads', () {
      expect(additionStatusLabelOf(series()), AdditionStatusLabel.readyEpisodes);
      expect(additionStatusLabelOf(series(ready: null)), AdditionStatusLabel.ready);
      expect(additionStatusLabelOf(series(newEpisode: true)), AdditionStatusLabel.newEpisode);
    });

    test('the bar shows while downloading and while a new episode downloads', () {
      expect(additionShowsProgress(film(AdditionState.downloading)), isTrue);
      expect(additionShowsProgress(series(newEpisode: true)), isTrue);
      expect(additionShowsProgress(series()), isFalse);
      expect(additionShowsProgress(film(AdditionState.waiting)), isFalse);
    });

    test('plain problem reasons', () {
      AdditionProblemReason reason(String? problem) =>
          additionProblemReasonOf(film(AdditionState.problem, problem: problem));
      expect(reason('NoUsableLinks'), AdditionProblemReason.noVersion);
      expect(reason('AllLinksDead'), AdditionProblemReason.noVersion);
      expect(reason('RepeatedFailures'), AdditionProblemReason.repeatedFailures);
      expect(reason('Unknown'), AdditionProblemReason.unknown);
      expect(reason(null), AdditionProblemReason.unknown);
    });
  });

  group('Mes ajouts badge', () {
    final recent = now.subtract(const Duration(hours: 47));
    final old = now.subtract(const Duration(days: 2, minutes: 1));

    test('anything not ready counts', () {
      for (final state in [AdditionState.waiting, AdditionState.downloading, AdditionState.problem]) {
        expect(countsInMyAddsBadge(film(state), now), isTrue, reason: '$state');
      }
    });

    test('a ready film leaves the badge', () {
      expect(countsInMyAddsBadge(film(AdditionState.ready, readyAt: recent), now), isFalse);
    });

    test('a ready series counts while an episode downloads or one became ready less than 2 days ago', () {
      expect(countsInMyAddsBadge(series(newEpisode: true, readyAt: old), now), isTrue);
      expect(countsInMyAddsBadge(series(readyAt: recent), now), isTrue);
      expect(countsInMyAddsBadge(series(readyAt: old), now), isFalse);
    });

    test('the badge provider counts the user\'s additions by that rule', () async {
      final container = ProviderContainer(
        overrides: [
          jellybotAdditionsProvider().overrideWith(
            (ref) async => [
              film(AdditionState.waiting),
              film(AdditionState.ready, readyAt: DateTime.now()),
              series(newEpisode: true),
              series(readyAt: DateTime.now().subtract(const Duration(days: 5))),
            ],
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(jellybotMyAddsBadgeProvider, (_, _) {});
      await container.read(jellybotAdditionsProvider().future);
      expect(container.read(jellybotMyAddsBadgeProvider), 2);
    });
  });

  group('row actions', () {
    test('Retirer: own additions waiting or in problem', () {
      expect(canRemoveAddition(film(AdditionState.waiting), showingAll: false), isTrue);
      expect(canRemoveAddition(film(AdditionState.problem), showingAll: false), isTrue);
      expect(canRemoveAddition(film(AdditionState.downloading), showingAll: false), isFalse);
      expect(canRemoveAddition(film(AdditionState.ready), showingAll: false), isFalse);
    });

    test('Retirer with "Tous les ajouts": only rows the server marks as mine', () {
      final mine = film(AdditionState.problem).copyWith(addedByMe: true);
      final theirs = film(AdditionState.problem).copyWith(addedByMe: false, addedByName: 'Alex');
      expect(canRemoveAddition(mine, showingAll: true), isTrue);
      expect(canRemoveAddition(theirs, showingAll: true), isFalse);
    });

    test('Réessayer for admins on problem rows; Lire on ready rows with an item', () {
      expect(canRetryAddition(film(AdditionState.problem), isAdministrator: true), isTrue);
      expect(canRetryAddition(film(AdditionState.problem), isAdministrator: false), isFalse);
      expect(canRetryAddition(film(AdditionState.problem), isAdministrator: null), isFalse);
      expect(canRetryAddition(film(AdditionState.waiting), isAdministrator: true), isFalse);
      expect(canPlayAddition(film(AdditionState.ready)), isTrue);
      expect(canPlayAddition(film(AdditionState.ready).copyWith(jellyfinItemId: '')), isFalse);
      expect(canPlayAddition(film(AdditionState.downloading)), isFalse);
    });
  });

  test('added ago buckets', () {
    expect(addedAgoOf(now.subtract(const Duration(seconds: 20)), now), isA<AddedJustNow>());
    expect((addedAgoOf(now.subtract(const Duration(minutes: 5)), now) as AddedMinutesAgo).minutes, 5);
    expect((addedAgoOf(now.subtract(const Duration(hours: 3)), now) as AddedHoursAgo).hours, 3);
    expect(addedAgoOf(DateTime(2026, 12, 12, 23), now), isA<AddedYesterday>());
    expect((addedAgoOf(DateTime(2026, 12, 9, 12), now) as AddedDaysAgo).days, 4);
  });

  test('no absurd time left', () {
    expect(plausibleEta(300), 300);
    expect(plausibleEta(const Duration(hours: 24).inSeconds), 86400);
    for (final seconds in [null, 0, -5, 86401, 2147483647]) {
      expect(plausibleEta(seconds), isNull, reason: '$seconds');
    }
  });

  test('arrived: no bar, still counted as not ready', () {
    const arrived = AdditionDto(type: AddTitleType.movie, state: AdditionState.downloading, arrived: true);
    expect(additionStatusLabelOf(arrived), AdditionStatusLabel.arrived);
    expect(additionShowsProgress(arrived), isFalse);
    expect(countsInMyAddsBadge(arrived, DateTime(2026)), isTrue);
    const ready = AdditionDto(type: AddTitleType.movie, state: AdditionState.ready, arrived: true);
    expect(additionStatusLabelOf(ready), AdditionStatusLabel.ready);
  });
}
