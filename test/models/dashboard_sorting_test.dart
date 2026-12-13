import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';

void main() {
  test('dashboardSorting returns enum order and fills missing sections with true', () {
    final settings = UserSettings.fromJson({
      'pDashboardSorting': '{"liveTV":false,"recentlyAdded":true,"nextUp":false}',
    });

    final sorting = settings.dashboardSorting;

    expect(sorting.keys.toList(), DashboardSorting.values);
    expect(sorting[DashboardSorting.nextUp], isFalse);
    expect(sorting[DashboardSorting.liveTV], isFalse);
    expect(sorting[DashboardSorting.recentlyAdded], isTrue);
    expect(sorting[DashboardSorting.popular], isTrue);
  });
}
