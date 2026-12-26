import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart';
import 'package:fladder/models/view_model.dart';
import 'package:fladder/models/views_model.dart';
import 'package:fladder/providers/playlist_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/widgets/navigation_scaffold/components/destination_model.dart';
import 'package:fladder/widgets/navigation_scaffold/components/side_navigation_bar.dart';

import '../regressions/support/dashboard_app.dart';

class _Views extends ViewsNotifier {
  _Views(super.ref);

  void load() {
    state = ViewsModel(
      views: [
        for (var i = 0; i < 3; i++)
          ViewModel(
            name: 'library $i',
            id: '$i',
            serverId: '',
            dateCreated: DateTime(2026),
            canDelete: false,
            canDownload: false,
            parentId: '',
            collectionType: CollectionType.movies,
            playAccess: PlayAccess.none,
            recentlyAdded: const [],
            childCount: 0,
            imageData: null,
            path: null,
          ),
      ],
    );
  }
}

void main() {
  testWidgets('more pages than the height of a TV: the menu scrolls, and the remote reaches each button in turn', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(960, 540)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The font of the tests is much wider than ours.
    tester.platformDispatcher.textScaleFactorTestValue = 0.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      pageApp(
        PageInfo(
          'Menu',
          // A TV draws the app smaller: two buttons that touch then share a fraction of a pixel.
          builder: (_) => FittedBox(
            child: SizedBox(
              width: 960 * 1.3,
              height: 540 * 1.3,
              child: SideNavigationRail(
                currentIndex: 0,
                destinations: [
                  for (var i = 0; i < 12; i++)
                    DestinationModel(
                      label: 'page $i',
                      icon: const Icon(Icons.home),
                      selectedIcon: const Icon(Icons.home),
                      action: () {},
                    ),
                ],
                currentLocation: '',
                scaffoldKey: GlobalKey(),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        preferences,
        inputDevice: InputDevice.dPad,
        overrides: [viewsProvider.overrideWith(_Views.new), playlistProvider.overrideWith(PlaylistNotifier.new)],
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(SideNavigationRail)));
    container.read(clientSettingsProvider.notifier).update((state) => state.copyWith(expandSideBar: true));
    await tester.pumpAndSettle();
    // The libraries come from the server, once the menu is there.
    (container.read(viewsProvider.notifier) as _Views).load();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    navBarNode.requestFocus();
    for (var i = 0; i < 12; i++) {
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pumpAndSettle();
    final other = tester.getRect(find.byIcon(IconsaxPlusLinear.arrow_square_down));
    expect(FocusManager.instance.primaryFocus!.rect.overlaps(other), isTrue, reason: 'Other comes after the last page');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    final settings = FocusManager.instance.primaryFocus!.rect;
    expect(settings.top, greaterThanOrEqualTo(other.bottom), reason: 'the settings are below, and cover nothing');
  });
}
