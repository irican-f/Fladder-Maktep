import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';

AddSeasonDto _season(int n) => AddSeasonDto(
  season: n,
  best: AddReleaseDto(releaseRef: 'r1.s$n'),
);

void main() {
  group('addCardActionsOf', () {
    test('a film not on the server: Ajouter only', () {
      const film = AddTitleDto(title: 'Dune', type: AddTitleType.movie, onServer: false);
      expect(addCardActionsOf(film), const AddCardActions(canAdd: true, canWatch: false, available: false));
    });

    test('a film on the server: badge and Regarder, no Ajouter', () {
      const film = AddTitleDto(title: 'Dune', type: AddTitleType.movie, onServer: true, jellyfinItemId: 'abc');
      expect(addCardActionsOf(film), const AddCardActions(canAdd: false, canWatch: true, available: true));
    });

    test('on the server without an item id: badge only, nothing to open', () {
      const film = AddTitleDto(title: 'Dune', type: AddTitleType.movie, onServer: true);
      expect(addCardActionsOf(film), const AddCardActions(canAdd: false, canWatch: false, available: true));
    });

    test('a series partly on the server: Ajouter and Regarder', () {
      final series = AddTitleDto(
        title: 'Prophecy',
        type: AddTitleType.series,
        onServer: true,
        jellyfinItemId: 'abc',
        onServerSeasons: const [1],
        seasons: [_season(1), _season(2)],
      );
      expect(addCardActionsOf(series), const AddCardActions(canAdd: true, canWatch: true, available: true));
      expect(missingSeasonsOf(series), [2]);
    });

    test('a series with every season on the server: Regarder only', () {
      final series = AddTitleDto(
        title: 'Prophecy',
        type: AddTitleType.anime,
        onServer: true,
        jellyfinItemId: 'abc',
        onServerSeasons: const [1, 2],
        seasons: [_season(2), _season(1)],
      );
      expect(addCardActionsOf(series), const AddCardActions(canAdd: false, canWatch: true, available: true));
    });

    test('a series on the server without a season list keeps Ajouter', () {
      const series = AddTitleDto(title: 'X', type: AddTitleType.series, onServer: true, jellyfinItemId: 'abc');
      expect(addCardActionsOf(series).canAdd, isTrue);
    });
  });

  group('admin gating', () {
    test('Administration is for admins only', () {
      expect(canSeeJellybotAdministration(isAdministrator: true), isTrue);
      expect(canSeeJellybotAdministration(isAdministrator: false), isFalse);
      expect(canSeeJellybotAdministration(isAdministrator: null), isFalse);
    });

    test('Autres versions only for admins, and only when there are versions', () {
      const withVersions = AddTitleDto(
        versions: [
          AddReleaseDto(releaseRef: 'a'),
          AddReleaseDto(releaseRef: 'b'),
        ],
      );
      expect(showOtherVersions(withVersions, isAdmin: true), isTrue);
      expect(showOtherVersions(withVersions, isAdmin: false), isFalse);
      expect(showOtherVersions(const AddTitleDto(), isAdmin: true), isFalse);
    });
  });

  test('releaseRefFor picks the season release, else the title best', () {
    final series = AddTitleDto(
      best: const AddReleaseDto(releaseRef: 'r1.best'),
      seasons: [_season(1), _season(3)],
    );
    expect(releaseRefFor(series, season: 3), 'r1.s3');
    expect(releaseRefFor(series, season: 2), 'r1.best');
    expect(releaseRefFor(series), 'r1.best');
  });

  group('group add flow (no HTTP)', () {
    test('startGroup opens the summary confirm on the first missing season', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final series = AddTitleDto(
        title: 'Prophecy',
        type: AddTitleType.series,
        posterUrl: 'https://img/p.jpg',
        onServerSeasons: const [1],
        seasons: [_season(1), _season(2), _season(3)],
      );
      container.read(jellybotAddFlowProvider.notifier).startGroup(series);
      final state = container.read(jellybotAddFlowProvider)!;
      expect(state.step, AddFlowStep.confirming);
      expect(state.selectedSeason, 2);
      expect(state.posterUrl, 'https://img/p.jpg');
      expect(state.category, MediaCategory.show);
    });

    test('a season already on the server cannot be picked', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(jellybotAddFlowProvider.notifier);
      notifier.startGroup(
        AddTitleDto(type: AddTitleType.series, onServerSeasons: const [1], seasons: [_season(1), _season(2)]),
      );
      notifier.pickSeason(1);
      expect(container.read(jellybotAddFlowProvider)?.selectedSeason, 2);
    });
  });
}
