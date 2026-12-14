import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/library_search/sort_direction_label.dart';

ItemBaseModel rated(String id, double? criticRating) => ItemBaseModel(
  name: id,
  id: id,
  overview: OverviewModel(criticRating: criticRating),
  parentId: null,
  playlistId: null,
  images: null,
  childCount: null,
  primaryRatio: null,
  userData: const UserData(),
  canDownload: false,
  canDelete: false,
  jellyType: null,
);

void main() {
  group('startSort', () {
    test('no sort asked: the user default', () {
      expect(startSort(defaultOption: SortingOptions.dateAdded, defaultOrder: SortingOrder.descending), (
        SortingOptions.dateAdded,
        SortingOrder.descending,
      ));
    });

    test('a sort asked: the caller wins over the user default', () {
      expect(
        startSort(
          option: SortingOptions.dateLastContentAdded,
          order: SortingOrder.descending,
          defaultOption: SortingOptions.communityRating,
          defaultOrder: SortingOrder.ascending,
        ),
        (SortingOptions.dateLastContentAdded, SortingOrder.descending),
      );
    });

    test('half a sort asked: the missing half is name / ascending, as before', () {
      expect(
        startSort(
          option: SortingOptions.runTime,
          defaultOption: SortingOptions.dateAdded,
          defaultOrder: SortingOrder.descending,
        ),
        (SortingOptions.runTime, SortingOrder.ascending),
      );
    });
  });

  group('UserSettings default sort', () {
    test('missing: name ascending (the old behaviour)', () {
      final settings = UserSettings.fromJson({});
      expect(settings.defaultSortOption, SortingOptions.sortName);
      expect(settings.defaultSortOrder, SortingOrder.ascending);
    });

    test('unknown saved values fall back to name ascending', () {
      final settings = UserSettings.fromJson({'defaultSortOption': 'removedOption', 'defaultSortOrder': 3});
      expect(settings.defaultSortOption, SortingOptions.sortName);
      expect(settings.defaultSortOrder, SortingOrder.ascending);
    });

    test('saved by name and read back', () {
      final json = UserSettings(
        defaultSortOption: SortingOptions.criticRating,
        defaultSortOrder: SortingOrder.descending,
      ).toJson();
      expect(json['defaultSortOption'], 'criticRating');
      expect(json['defaultSortOrder'], 'descending');

      final settings = UserSettings.fromJson(json);
      expect(settings.defaultSortOption, SortingOptions.criticRating);
      expect(settings.defaultSortOrder, SortingOrder.descending);
    });
  });

  group('criticRating', () {
    final fr = lookupAppLocalizations(const Locale('fr'));

    test('starts best first with the community rating labels', () {
      expect(naturalOrder(SortingOptions.criticRating), SortingOrder.descending);
      expect(sortDirectionLabel(SortingOptions.criticRating, SortingOrder.descending, fr), 'Mieux notés');
      expect(sortDirectionLabel(SortingOptions.criticRating, SortingOrder.ascending, fr), 'Moins bien notés');
    });

    test('sorts by critic rating with unrated items last in both directions', () {
      final items = [rated('none', null), rated('low', 40), rated('high', 90)];
      List<String> sorted(SortingOrder order) =>
          ([...items]..sort((a, b) => sortItems(a, b, SortingOptions.criticRating, order))).map((e) => e.id).toList();

      expect(sorted(SortingOrder.descending), ['high', 'low', 'none']);
      expect(sorted(SortingOrder.ascending), ['low', 'high', 'none']);
    });
  });
}
