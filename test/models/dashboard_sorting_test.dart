import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';

void main() {
  const values = DashboardSorting.values;

  test('dashboardSorting keeps enum order for saves without a user reorder and fills missing sections with true', () {
    // Written in another order by an older build: still shown in enum order.
    final settings = UserSettings.fromJson({
      'pDashboardSorting': '{"liveTV":false,"recentlyAdded":true,"nextUp":false}',
    });

    final sorting = settings.dashboardSorting;

    expect(sorting.keys.toList(), values);
    expect(sorting[DashboardSorting.nextUp], isFalse);
    expect(sorting[DashboardSorting.liveTV], isFalse);
    expect(sorting[DashboardSorting.recentlyAdded], isTrue);
    expect(sorting[DashboardSorting.popular], isTrue);
  });

  test('dashboardSorting follows the saved order once the user reordered, and survives a JSON round trip', () {
    final settings = UserSettings(
      pDashboardSorting: {DashboardSorting.filters: true, DashboardSorting.nextUp: false},
      customDashboardOrder: true,
    );

    final reloaded = UserSettings.fromJson(settings.toJson());

    for (final s in [settings, reloaded]) {
      expect(s.dashboardSorting.keys.toList(), [
        DashboardSorting.filters,
        DashboardSorting.nextUp,
        ...values.where((v) => v != DashboardSorting.filters && v != DashboardSorting.nextUp),
      ]);
      expect(s.dashboardSorting[DashboardSorting.nextUp], isFalse);
    }
  });

  group('orderedSections', () {
    test('null or empty save gives enum order', () {
      expect(orderedSections(null), values);
      expect(orderedSections({}), values);
    });

    test('old save written in enum order keeps it', () {
      expect(orderedSections({for (final v in values) v: true}), values);
    });

    test('partial save: saved keys first, missing ones appended in enum order', () {
      expect(orderedSections({DashboardSorting.liveTV: true, DashboardSorting.genres: false}), [
        DashboardSorting.liveTV,
        DashboardSorting.genres,
        ...values.where((v) => v != DashboardSorting.liveTV && v != DashboardSorting.genres),
      ]);
    });

    test('reordered save keeps its order', () {
      final reversed = values.reversed.toList();
      expect(orderedSections({for (final v in reversed) v: true}), reversed);
    });

    test('unknown names in the stored JSON are dropped before ordering', () {
      final saved = const DashboardSortingConverter().fromJson('{"gone":true,"topRated":true,"nextUp":false}');
      expect(orderedSections(saved).take(2), [DashboardSorting.topRated, DashboardSorting.nextUp]);
      expect(orderedSections(saved), hasLength(values.length));
    });
  });
}
