import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/login/lock_screen.dart';
import 'package:fladder/screens/login/widgets/login_icon.dart';
import 'package:fladder/screens/shared/passcode_input.dart';

import '../regressions/support/dashboard_app.dart';
import '../regressions/support/harness.dart';

void main() {
  setUpBench();

  testWidgets('the locked app asks for the code when the account is tapped', (tester) async {
    tester.view.physicalSize = const Size(1280, 2856);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(pageApp(LockRoute.page, await SharedPreferences.getInstance(), phone: true));
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(tester.element(find.byType(LockScreen)));
    container
        .read(userProvider.notifier)
        .loginUser(benchAccount('http://gone.invalid').copyWith(authMethod: Authentication.passcode, localPin: '1234'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(LoginIcon));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LocalCodeDialog), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 35));
  });
}
