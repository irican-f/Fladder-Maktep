import 'dart:async';

import 'package:auto_route/auto_route.dart' show AutoRouter, PageInfo;
import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/localization_delegates.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/auth_provider.dart';
import 'package:fladder/providers/seerr_api_provider.dart';
import 'package:fladder/providers/seerr_service_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/login/lock_screen.dart';
import 'package:fladder/screens/login/login_screen.dart';
import 'package:fladder/screens/login/login_screen_credentials.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout_model.dart';
import 'package:fladder/util/deep_link_helper.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/poster_defaults.dart';

import '../regressions/support/dashboard_app.dart';
import '../regressions/support/fake_jellyfin_server.dart';
import '../regressions/support/harness.dart';

/// Signs nobody in: only says whether the server was known by then.
class _Auth extends AuthNotifier {
  _Auth(super.ref);

  String? server;
  final signIns = <(String, String?)>[];

  @override
  Future<bool> useServerOfLink(String server) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    this.server = server;
    return true;
  }

  @override
  Future<Response<AccountModel>?> authenticateByName(String userName, String password) async {
    signIns.add((userName, server));
    return null;
  }
}

/// The real way to the server, up to the password: that one is only noted, with where it would go.
class _AuthUpToThePassword extends AuthNotifier {
  _AuthUpToThePassword(super.ref);

  final signIns = <(String, String?)>[];

  @override
  Future<Response<AccountModel>?> authenticateByName(String userName, String password) async {
    signIns.add((userName, state.serverLoginModel?.tempCredentials.url));
    return null;
  }
}

/// Signs in, on a server that comes with a Seerr.
class _AuthWithSeerr extends _Auth {
  _AuthWithSeerr(super.ref);

  @override
  Future<Response<AccountModel>?> authenticateByName(String userName, String password) async {
    setTempSeerrUrl('http://seerr');
    return Response(http.Response('', 200), benchAccount('http://server'));
  }
}

class _SilentSeerr extends SeerrApi {
  @override
  SeerrService build() => _Seerr();
}

class _Seerr implements SeerrService {
  static bool wasAsked = false;

  @override
  Future<String> authenticateJellyfin({
    required String username,
    required String password,
    Map<String, String>? headers,
  }) {
    wasAsked = true;
    return Completer<String>().future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The sign-in page and its route, as in the app.
Widget _signInPage(SharedPreferences preferences, AuthNotifier Function(Ref ref) auth, {String? link}) => pageApp(
  PageInfo(
    LoginRoute.name,
    builder: (data) => Builder(
      builder: (context) => Localizations.override(
        context: context,
        delegates: FladderLocalizations.legacyDelegates,
        child: link == null ? LoginRoute.page.builder(data) : LoginScreen(authLink: link),
      ),
    ),
  ),
  preferences,
  overrides: [authProvider.overrideWith(auth)],
);

Future<void> _settle(WidgetTester tester) async {
  for (var step = 0; step < 30; step++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Opens [link] while the page is there, the way the app does.
Future<void> _open(WidgetTester tester, AuthLinkData link) async {
  final target = DeepLinkTarget.parse(Uri.parse('$deepLinkScheme://login?authLink=${encodeAuthLink(link)}'))!;
  AutoRouter.of(tester.element(find.byType(LoginScreen))).replaceAll([target.route]).ignore();
  await _settle(tester);
}

void main() {
  setUpBench();

  // From an account, or with the sign-in page open already.
  for (final (isOpen, isThere) in [(false, true), (true, true), (true, false)]) {
    testWidgets('a link signs in on the server it names (page open: $isOpen, server there: $isThere), or nowhere', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final (usual, named) = (await tester.runAsync(
        () async => (await FakeJellyfinServer.start(), await FakeJellyfinServer.start()),
      ))!;
      addTearDown(usual.stop);
      addTearDown(named.stop);
      usual.setAnswer('/System/Info/Public', {'Id': 'usual', 'ServerName': 'Usual', 'Version': '12.1.0'});
      named.setAnswer('/System/Info/Public', {'Id': 'named', 'ServerName': 'Named', 'Version': '12.1.0'});
      if (!isThere) named.setFailing(['/']);
      FladderConfig.fromJson({'baseUrl': usual.url});
      addTearDown(() => FladderConfig.fromJson({}));
      late _AuthUpToThePassword auth;
      final link = AuthLinkData(serverUrl: named.url, userName: 'nina', password: 'secret');
      await tester.pumpWidget(
        _signInPage(
          await SharedPreferences.getInstance(),
          (ref) => auth = _AuthUpToThePassword(ref),
          link: isOpen ? null : encodeAuthLink(link),
        ),
      );
      await _settle(tester);
      if (isOpen) {
        expect(auth.state.serverLoginModel?.tempCredentials.url, usual.url);
        await _open(tester, link);
      }
      expect(auth.signIns, isThere ? [('nina', named.url)] : isEmpty);
      expect(find.text('secret'), isThere ? findsOneWidget : findsNothing);
      expect(find.text(named.url), findsOneWidget);
      await tester.pump(const Duration(seconds: 35));
    });
  }

  testWidgets('the same link works once its server is back', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final (usual, named) = (await tester.runAsync(
      () async => (await FakeJellyfinServer.start(), await FakeJellyfinServer.start()),
    ))!;
    addTearDown(usual.stop);
    addTearDown(named.stop);
    for (final (server, id) in [(usual, 'usual'), (named, 'named')]) {
      server.setAnswer('/System/Info/Public', {'Id': id, 'ServerName': id, 'Version': '12.1.0'});
    }
    named.setFailing(['/']);
    FladderConfig.fromJson({'baseUrl': usual.url});
    addTearDown(() => FladderConfig.fromJson({}));
    late _AuthUpToThePassword auth;
    await tester.pumpWidget(
      _signInPage(await SharedPreferences.getInstance(), (ref) => auth = _AuthUpToThePassword(ref)),
    );
    await _settle(tester);
    final link = AuthLinkData(serverUrl: named.url, userName: 'nina', password: 'secret');
    await _open(tester, link);
    expect(auth.signIns, isEmpty);
    named.setFailing([]);
    await _open(tester, link);
    expect(auth.signIns, [('nina', named.url)]);
    await tester.pump(const Duration(seconds: 35));
  });

  testWidgets('a Seerr that never answers does not hold the sign-in back', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      pageApp(
        PageInfo(
          'SignIn',
          builder: (_) => SingleChildScrollView(
            child: LoginScreenCredentials(
              authLinkData: AuthLinkData(serverUrl: 'http://server', userName: 'nina', password: 'secret'),
            ),
          ),
        ),
        await SharedPreferences.getInstance(),
        overrides: [authProvider.overrideWith(_AuthWithSeerr.new), seerrApiProvider.overrideWith(_SilentSeerr.new)],
      ),
    );
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    container.read(lockScreenActiveProvider.notifier).state = true;
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(_Seerr.wasAsked, isTrue);
    expect(container.read(lockScreenActiveProvider), isTrue);
    await tester.pump(container.read(clientSettingsProvider).serverAnswerTimeout);
    // The way home starts there; this app has no home to show.
    expect(container.read(lockScreenActiveProvider), isFalse);
    tester.takeException();
    // The message that Seerr did not answer goes away.
    await tester.pump(const Duration(seconds: 35));
  });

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
