import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/dashboard/dashboard_screen.dart';
import 'package:fladder/widgets/shared/server_address.dart';

import '../regressions/support/dashboard_app.dart';
import '../regressions/support/fake_jellyfin_server.dart';
import '../regressions/support/harness.dart';

/// Counts what the page asks for, and asks for nothing itself.
class _Dashboard extends DashboardNotifier {
  _Dashboard(super.ref);
  static int refreshes = 0;

  @override
  Future<void> refreshDashboard() async => refreshes++;
  @override
  Future<void> refreshLoadedSections() async {}
}

void main() {
  setUpBench();
  const connectivity = MethodChannel('dev.fluttercommunity.plus/connectivity');

  testWidgets('Accueil: the card of a lost server leaves by itself, and the rows load', (tester) async {
    final server = (await tester.runAsync(FakeJellyfinServer.start))!;
    addTearDown(server.stop);
    addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    await tester.pumpWidget(
      pageApp(
        DashboardRoute.page,
        await SharedPreferences.getInstance(),
        overrides: [dashboardProvider.overrideWith(_Dashboard.new)],
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(tester.element(find.byType(DashboardScreen)));
    container
        .read(clientSettingsProvider.notifier)
        .update((settings) => settings.copyWith(serverAnswerTimeout: const Duration(seconds: 1)));

    // Each check of the server starts by asking for the network. Requests are not counted: the socket has its own.
    var checks = 0;
    var network = 'wifi';
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(connectivity, (_) async {
      checks++;
      return [network];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(connectivity, (_) async => ['wifi']));

    /// The clock of the app, and time for the server to answer.
    Future<int> checksDuring(int seconds) async {
      checks = 0;
      for (var second = 0; second < seconds; second++) {
        await tester.pump(const Duration(seconds: 1));
        // An answer comes in several steps: connection, headers, body.
        for (var step = 0; step < 10; step++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump();
        }
      }
      return checks;
    }

    final card = find.byType(ServerUnreachableNotice);
    await tester.runAsync(() async => server.setFailing(['/']));
    container.read(userProvider.notifier).loginUser(benchAccount(server.url));
    await checksDuring(3);
    expect(card, findsOneWidget);
    _Dashboard.refreshes = 0;
    expect(await checksDuring(5), inInclusiveRange(2, 5), reason: 'asked again, once at a time');

    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(await checksDuring(5), 0, reason: 'in the background');
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }

    await tester.runAsync(() async => server.setFailing([]));
    await checksDuring(3);
    expect(card, findsNothing);
    expect(_Dashboard.refreshes, 1);
    expect(await checksDuring(10), 0, reason: 'nothing to ask a server that is fine');

    // Without a network there is no card, and nobody to ask.
    network = 'none';
    container.read(userProvider.notifier).loginUser(benchAccount(server.url, localUrl: '${server.url}/'));
    await checksDuring(2);
    expect(card, findsNothing);
    expect(await checksDuring(5), 0, reason: 'without a network');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 35));
  });
}
