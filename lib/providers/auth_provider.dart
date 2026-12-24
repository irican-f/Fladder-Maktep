import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:chopper/chopper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/api_result.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/login_screen_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/favourites_provider.dart';
import 'package:fladder/providers/image_provider.dart';
import 'package:fladder/providers/library_screen_provider.dart';
import 'package:fladder/providers/music_dashboard_provider.dart';
import 'package:fladder/providers/seerr_api_provider.dart';
import 'package:fladder/providers/seerr_dashboard_provider.dart';
import 'package:fladder/providers/server_address_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/screens/login/lock_screen.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/services/local_network_permission.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/list_extensions.dart';
import 'package:fladder/util/localization_helper.dart';

final authProvider = StateNotifierProvider<AuthNotifier, LoginScreenModel>((ref) {
  return AuthNotifier(ref);
});

class AuthNotifier extends StateNotifier<LoginScreenModel> {
  AuthNotifier(this.ref) : super(LoginScreenModel());

  final Ref ref;

  late final JellyService api = ref.read(jellyApiProvider);

  BuildContext? get localContext => ref.read(localizationContextProvider);

  Future<void> initModel() async {
    ref.read(userProvider.notifier).clear();
    final currentAccounts = getSavedAccounts();
    ref.read(lockScreenActiveProvider.notifier).update((state) => true);
    // Before the server is waited for: by then the user may be elsewhere.
    state = state.copyWith(
      accounts: currentAccounts,
      screen: currentAccounts.isEmpty ? LoginScreenType.login : LoginScreenType.users,
    );
    final message = localContext?.localized.unreadableAccountsLogInAgain;
    if (message != null && ref.read(sharedUtilityProvider).hasUnreadableAccounts) {
      FladderSnack.show(message, duration: const Duration(seconds: 8));
    }
    await _startServer();
  }

  /// Counts the servers asked for: an answer that comes after another was asked for is dropped.
  int _asked = 0;

  /// The address of config.json, or the one typed in its place the last time.
  Future<void> _startServer() async {
    final bundled = FladderConfig.baseUrl;
    if (bundled == null) return;
    final typed = ref.read(sharedUtilityProvider).typedServerUrl;
    state = state.copyWith(hasBaseUrl: typed == null);
    await setServer(typed ?? bundled);
  }

  /// Shows the address field in place of the server of config.json.
  void chooseServer() {
    _asked++;
    state = state.copyWith(hasBaseUrl: false, serverLoginModel: null, errorMessage: null, loading: false);
  }

  /// [server] was chosen by the user: once it answered, it stands in for config.json until [useBundledServer].
  Future<void> typeServer(String server, {bool isKept = true}) async {
    if (state.screen == LoginScreenType.users) {
      addNewUser();
    }
    final asked = _asked + 1;
    await setServer(server);
    if (asked != _asked) return;
    final credentials = state.serverLoginModel?.tempCredentials;
    if (FladderConfig.baseUrl == null || state.hasBaseUrl || credentials?.serverId.isNotEmpty != true) return;
    final isBundled = credentials?.url == normalizeUrl(FladderConfig.baseUrl!);
    if (isKept) {
      ref.read(sharedUtilityProvider).typedServerUrl = isBundled ? null : credentials?.url;
    }
    state = state.copyWith(hasBaseUrl: isBundled);
  }

  /// The server a sign-in link names, as if typed, but only kept once somebody signs in there. False when it did not
  /// answer: the link's name and password are for no other.
  Future<bool> useServerOfLink(String server) async {
    chooseServer();
    final asked = _asked + 1;
    await typeServer(server, isKept: false);
    return asked == _asked && state.serverLoginModel?.tempCredentials.serverId.isNotEmpty == true;
  }

  Future<void> useBundledServer() async {
    ref.read(sharedUtilityProvider).typedServerUrl = null;
    await _startServer();
  }

  Future<void> _fetchServerInfo(String url, int asked) async {
    try {
      final newCredentials = CredentialsModel.createNewCredentials().copyWith(url: url);
      final newLoginModel = ServerLoginModel(tempCredentials: newCredentials);
      state = state.copyWith(
        serverLoginModel: newLoginModel,
        loading: true,
      );
      final publicUsers = (await getPublicUsers())?.body ?? [];
      if (asked != _asked) return;
      final quickConnectStatus = (await api.quickConnectEnabled()).body ?? false;
      if (asked != _asked) return;
      final branding = await api.getBranding();
      if (asked != _asked) return;
      final serverResponse = await api.systemInfoPublicGet();
      if (asked != _asked) return;
      final serverId = serverResponse.body?.id ?? "";
      state = state.copyWith(
        errorMessage: null,
        screen: switch (state.screen) {
          LoginScreenType.users => LoginScreenType.users,
          _ => quickConnectStatus ? LoginScreenType.code : LoginScreenType.login,
        },
        serverLoginModel: newLoginModel.copyWith(
          tempCredentials: newCredentials.copyWith(
            serverName: serverResponse.body?.serverName ?? "",
            serverId: serverId,
          ),
          accounts: publicUsers,
          hasQuickConnect: quickConnectStatus,
          serverMessage: branding.body?.loginDisclaimer,
        ),
        loading: false,
      );

      final seerrUrl = _findSeerrUrlForServer(serverId);
      setTempSeerrUrl(seerrUrl);
    } catch (e) {
      if (asked != _asked) return;
      _showNoServer();
    }
  }

  void _showNoServer() {
    state = state.copyWith(errorMessage: localContext?.localized.invalidUrl, loading: false);
    FladderSnack.show(localContext?.localized.unableToConnectHost ?? "");
  }

  Future<Response<List<AccountModel>>?> getPublicUsers() async {
    final asked = _asked;
    try {
      state = state.copyWith(loading: true);
      final credentials = state.serverLoginModel?.tempCredentials;
      if (credentials == null) return null;
      var response = await api.usersPublicGet(credentials);
      if (response.isSuccessful && response.body != null) {
        var models = response.body ?? [];
        return response.copyWith(body: models.toList());
      }
      if (asked != _asked) return null;
      state = state.copyWith(serverLoginModel: state.serverLoginModel?.copyWith(accounts: response.body ?? []));
      return response.copyWith(body: []);
    } catch (e) {
      return null;
    } finally {
      if (asked == _asked) {
        state = state.copyWith(loading: false);
      }
    }
  }

  Future<ApiResult<AccountModel>> authenticateUsingSecret(String secret) async {
    return _signIn((api) => api.usersAuthenticateWithQuickConnectPost(body: QuickConnectDto(secret: secret))).apiResult;
  }

  Future<Response<AccountModel>?> authenticateByName(String userName, String password) async {
    return _signIn(
      (api) => api.usersAuthenticateByNamePost(body: AuthenticateUserByName(username: userName, pw: password)),
    );
  }

  /// On the server shown now, with a client of its own: whatever server is asked for meanwhile gets nothing of it, and
  /// the answer is dropped then.
  Future<Response<AccountModel>> _signIn(
    Future<Response<AuthenticationResult>> Function(JellyfinOpenApi api) request,
  ) async {
    final (credentials, asked) = (state.serverLoginModel?.tempCredentials, _asked);
    clearAllProviders();
    if (credentials == null) return Response(http.Response('', 400), null);
    final api = createJellyfinApiForAccount(ref, normalizeUrl(credentials.url), credentials.header(ref));
    try {
      return await _createAccountModel(api, await request(api), credentials, asked);
    } finally {
      api.client.dispose();
    }
  }

  Future<Response<AccountModel>> _createAccountModel(
    JellyfinOpenApi api,
    Response<AuthenticationResult> response,
    CredentialsModel credentials,
    int asked,
  ) async {
    if (response.isSuccessful && (response.body?.accessToken?.isNotEmpty ?? false)) {
      var serverResponse = await api.systemInfoPublicGet();
      credentials = credentials.copyWith(
        token: response.body?.accessToken ?? "",
        serverId: response.body?.serverId ?? "",
        serverName: serverResponse.body?.serverName ?? "",
      );
      if (asked != _asked) return Response(response.base, null);
      var imageUrl = ref.read(imageUtilityProvider).getUserImageUrl(
          response.body?.user?.id ?? "",
          tag: response.body?.user?.primaryImageTag);
      final loggedIn = AccountModel(
        name: response.body?.user?.name ?? "",
        id: response.body?.user?.id ?? "",
        avatar: imageUrl,
        credentials: credentials,
        lastUsed: DateTime.now(),
      );
      final existing = ref.read(sharedUtilityProvider).getAccounts().where(loggedIn.sameIdentity).firstOrNull;
      final newUser = existing?.copyWith(
            name: loggedIn.name,
            avatar: loggedIn.avatar,
            credentials: credentials.copyWith(localUrl: credentials.localUrl ?? existing.credentials.localUrl),
            lastUsed: loggedIn.lastUsed,
            authMethod: Authentication.autoLogin,
            localPin: "",
          ) ??
          loggedIn;
      ref.read(sharedUtilityProvider).addAccount(newUser);
      ref.read(sharedUtilityProvider).typedServerUrl = state.hasBaseUrl ? null : credentials.url;
      ref.read(userProvider.notifier).userState = newUser;
      final currentAccounts = getSavedAccounts();

      state = state.copyWith(
        accounts: currentAccounts,
      );

      return Response(response.base, newUser);
    }
    return Response(response.base, null);
  }

  Future<Response?> logOutUser() async {
    final currentUser = ref.read(userProvider);
    state = state.copyWith(serverLoginModel: null);
    await ref.read(sharedUtilityProvider).removeAccount(currentUser);

    try {
      await ref.read(seerrApiProvider).logout();
    } catch (e) {
      // Ignore logout errors for seerr
    }
    clearAllProviders();
    return null;
  }

  Future<void> switchUser() async => clearAllProviders();

  void clearAllProviders() {
    final container = ref.container;
    container.read(dashboardProvider.notifier).clear();
    container.read(viewsProvider.notifier).clear();
    container.read(favouritesProvider.notifier).clear();
    container.read(userProvider.notifier).clear();
    container.read(libraryScreenProvider.notifier).clear();
    container.read(seerrDashboardProvider.notifier).clear();
    container.read(musicDashboardProvider.notifier).clear();
  }

  Future<void> setServer(String server) async {
    final asked = ++_asked;
    if (state.hasBaseUrl) {
      if (!await _hasLocalNetworkPermission(FladderConfig.baseUrl!) || asked != _asked) return;
      await _fetchServerInfo(FladderConfig.baseUrl!, asked);
      return;
    }
    final trimmed = server.trim();
    if (trimmed.isEmpty) return;
    if (!await _hasLocalNetworkPermission(trimmed) || asked != _asked) return;
    state = state.copyWith(loading: true);
    final result = await probeAndNormalizeUrl(trimmed, probeJellyfinUrl);
    // Where it leads, not where it was typed: the password goes there.
    final found = await findServer(result.url, timeout: ref.read(clientSettingsProvider).serverAnswerTimeout);
    if (asked != _asked) return;
    if (found == null) {
      _showNoServer();
      return;
    }
    await _fetchServerInfo(found.url, asked);
  }

  Future<bool> _hasLocalNetworkPermission(String url) async {
    return ensureLocalNetworkPermission(url, localContext);
  }

  List<AccountModel> getSavedAccounts() {
    state = state.copyWith(accounts: ref.read(sharedUtilityProvider).getAccounts());
    return state.accounts;
  }

  void reOrderUsers(int oldIndex, int newIndex) {
    final accounts = state.accounts.toList();
    accounts.reorderInPlace(oldIndex, newIndex);
    state = state.copyWith(accounts: accounts);
    ref.read(sharedUtilityProvider).saveAccounts(accounts);
  }

  void addNewUser() {
    state = state.copyWith(
      screen: LoginScreenType.login,
    );
  }

  void goUserSelect() {
    final hasBundledServer = FladderConfig.baseUrl != null;
    state = state.copyWith(
      serverLoginModel: hasBundledServer ? state.serverLoginModel : null,
      screen: LoginScreenType.users,
    );
    // Left without choosing another server.
    if (hasBundledServer && state.serverLoginModel == null) {
      unawaited(_startServer());
    }
  }

  String? _findSeerrUrlForServer(String? serverId) {
    if (FladderConfig.seerrBaseUrl?.isNotEmpty == true) {
      return FladderConfig.seerrBaseUrl;
    }
    if (serverId == null || serverId.isEmpty) return null;
    final matches = state.accounts.where(
      (account) =>
          account.credentials.serverId == serverId && (account.seerrCredentials?.serverUrl.isNotEmpty ?? false),
    );

    if (matches.isEmpty) return null;

    final sorted = matches.toList()..sort((a, b) => b.lastUsed.compareTo(a.lastUsed));

    return sorted.first.seerrCredentials?.serverUrl;
  }

  void setTempSeerrUrl(String? url) {
    state = state.copyWith(tempSeerrUrl: url?.trim().isEmpty == true ? null : url?.trim());
  }

  void setTempSeerrSessionCookie(String? cookie) {
    state = state.copyWith(tempSeerrSessionCookie: cookie?.trim().isEmpty == true ? null : cookie?.trim());
  }
}
