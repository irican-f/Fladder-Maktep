import 'package:auto_route/auto_route.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/providers/auth_provider.dart';
import 'package:fladder/screens/login/login_screen_credentials.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/fladder_config.dart';

import '../regressions/support/dashboard_app.dart';
import '../regressions/support/harness.dart';

/// The server of config.json, without asking it.
class _Auth extends AuthNotifier {
  _Auth(super.ref) {
    state = state.copyWith(hasBaseUrl: true);
  }

  @override
  Future<void> setServer(String server) async {}
}

void main() {
  setUpBench();

  testWidgets('with a remote, "Changer de serveur" is on the way, down and up', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FladderConfig.fromJson({'baseUrl': 'http://server'});
    addTearDown(() => FladderConfig.fromJson({}));
    await tester.pumpWidget(
      pageApp(
        PageInfo('SignIn', builder: (_) => const SingleChildScrollView(child: LoginScreenCredentials())),
        await SharedPreferences.getInstance(),
        inputDevice: InputDevice.dPad,
        overrides: [authProvider.overrideWith(_Auth.new)],
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    final button = find.widgetWithText(TextButton, 'Changer de serveur');
    bool isOn(Finder finder) => Focus.of(tester.element(finder)).hasFocus;
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 300));
    }

    final label = find.descendant(of: button, matching: find.byType(Text));
    Focus.of(tester.element(find.byType(Icon).first)).requestFocus();
    await tester.pump(const Duration(milliseconds: 300));
    expect(isOn(label), isFalse);
    await press(LogicalKeyboardKey.arrowDown);
    expect(isOn(label), isTrue);
    await press(LogicalKeyboardKey.arrowDown);
    expect(isOn(label), isFalse);
    await press(LogicalKeyboardKey.arrowUp);
    expect(isOn(label), isTrue);

    await press(LogicalKeyboardKey.enter);
    expect(find.text('Revenir au serveur habituel'), findsOneWidget);
    expect(find.byType(OutlinedTextField), findsOneWidget);
  });
}
