import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/auth_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/screens/login/login_screen_credentials.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/deep_link_helper.dart';
import 'package:fladder/util/poster_defaults.dart';

/// Signs nobody in: only says whether the server was known by then.
class _Auth extends AuthNotifier {
  _Auth(super.ref);

  String? server;
  final signIns = <(String, String?)>[];

  @override
  Future<void> setServer(String server) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    this.server = server;
  }

  @override
  Future<Response<AccountModel>?> authenticateByName(String userName, String password) async {
    signIns.add((userName, server));
    return null;
  }
}

void main() {
  testWidgets('a sign-in link signs in once the server is known, not before', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    late _Auth auth;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          authProvider.overrideWith((ref) => auth = _Auth(ref)),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: FladderLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AdaptiveLayout(
            data: const AdaptiveLayoutModel(
              viewSize: ViewSize.desktop,
              layoutMode: LayoutMode.single,
              inputDevice: InputDevice.pointer,
              platform: TargetPlatform.windows,
              isDesktop: true,
              posterDefaults: PosterDefaults(size: 300, ratio: 0.55),
              controller: {},
              sideBarWidth: 0,
              topBarHeight: 0,
              statusBarHeight: 0,
            ),
            child: Scaffold(
              body: ListView(
                children: [
                  LoginScreenCredentials(
                    authLinkData: AuthLinkData(serverUrl: 'http://server', userName: 'nina', password: 'secret'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(auth.signIns, [('nina', 'http://server')]);
  });
}
