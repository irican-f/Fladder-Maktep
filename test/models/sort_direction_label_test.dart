import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/library_search/sort_direction_label.dart';

void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));

  group('sortDirectionLabel (fr)', () {
    test('sortName', () {
      expect(sortDirectionLabel(SortingOptions.sortName, SortingOrder.ascending, fr), 'A → Z');
      expect(sortDirectionLabel(SortingOptions.sortName, SortingOrder.descending, fr), 'Z → A');
    });

    test('dateAdded', () {
      expect(sortDirectionLabel(SortingOptions.dateAdded, SortingOrder.descending, fr), 'Plus récents');
      expect(sortDirectionLabel(SortingOptions.dateAdded, SortingOrder.ascending, fr), 'Plus anciens');
    });

    test('communityRating descending', () {
      expect(sortDirectionLabel(SortingOptions.communityRating, SortingOrder.descending, fr), 'Mieux notés');
    });

    test('runTime ascending', () {
      expect(sortDirectionLabel(SortingOptions.runTime, SortingOrder.ascending, fr), 'Plus courts');
    });

    test('random is Mélanger in both directions', () {
      for (final order in SortingOrder.values) {
        expect(sortDirectionLabel(SortingOptions.random, order, fr), 'Mélanger');
      }
    });
  });

  group('naturalOrder', () {
    test('dateAdded starts newest first', () {
      expect(naturalOrder(SortingOptions.dateAdded), SortingOrder.descending);
    });

    test('sortName starts A → Z', () {
      expect(naturalOrder(SortingOptions.sortName), SortingOrder.ascending);
    });
  });
}
