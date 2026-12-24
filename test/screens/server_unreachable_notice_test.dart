import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/connectivity_provider.dart' as connectivity;
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/dashboard/dashboard_screen.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/screens/shared/passcode_input.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/widgets/shared/server_address.dart';

import '../regressions/support/dashboard_app.dart';
import '../regressions/support/harness.dart';

/// Offline without a real check, which would outlive the page.
class _Offline extends connectivity.ConnectivityStatus {
  @override
  connectivity.ConnectionState build() => connectivity.ConnectionState.offline;

  @override
  Future<void> checkConnectivity({bool immediate = false}) async {}

  @override
  Future<void> checkConnectivityThrottled() async {}
}

void main() {
  setUpBench();

  testWidgets('with a remote, the Accueil of a lost server leads to the address and back', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      dashboardApp(
        await SharedPreferences.getInstance(),
        inputDevice: InputDevice.dPad,
        overrides: [connectivity.connectivityStatusProvider.overrideWith(_Offline.new)],
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ServerUnreachableNotice), findsNothing);

    final container = ProviderScope.containerOf(tester.element(find.byType(DashboardScreen)));
    container.read(userProvider.notifier).loginUser(benchAccount('http://gone.invalid'));
    container.read(connectivity.serverUnreachableProvider.notifier).set(true);
    await tester.pump(const Duration(seconds: 1));
    final button = find.descendant(of: find.byType(ServerUnreachableNotice), matching: find.byType(FilledButton));
    expect(button, findsOneWidget);

    bool onButton() => Focus.of(tester.element(find.descendant(of: button, matching: find.byType(Text)))).hasFocus;
    for (var press = 0; press < 6 && !onButton(); press++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(onButton(), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(OutlinedTextField), findsOneWidget);
    expect(find.text('http://gone.invalid'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<OutlinedTextField>(),
      isNotNull,
      reason: 'the field takes the focus',
    );

    await tester.binding.handlePopRoute(); // what the Back button of an Android TV sends
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(OutlinedTextField), findsNothing);
    expect(onButton(), isTrue);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 35));
  });

  testWidgets('from the choice of the user, an account behind a code asks for it before its address', (tester) async {
    await tester.pumpWidget(
      dashboardApp(
        await SharedPreferences.getInstance(),
        overrides: [connectivity.connectivityStatusProvider.overrideWith(_Offline.new)],
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final context = tester.element(find.byType(DashboardScreen));
    final account = benchAccount('http://gone.invalid').copyWith(authMethod: Authentication.passcode, localPin: '1234');

    editServerAddress(context, account).ignore();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LocalCodeDialog), findsOneWidget);
    expect(find.byType(OutlinedTextField), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(OutlinedTextField), findsNothing);

    // The one signed in gave it already.
    ProviderScope.containerOf(context).read(userProvider.notifier).loginUser(account);
    editServerAddress(context, account).ignore();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LocalCodeDialog), findsNothing);
    expect(find.byType(OutlinedTextField), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 35));
  });
}
