import 'dart:async';
import 'dart:convert';
import 'dart:developer';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/services/local_network_permission.dart';

part 'connectivity_provider.g.dart';

enum ConnectionState {
  offline,
  mobile,
  wifi,
  ethernet,
  vpn;

  bool get homeInternet => switch (this) {
        ConnectionState.offline => false,
        ConnectionState.mobile => false,
        ConnectionState.wifi => true,
        ConnectionState.ethernet => true,
        ConnectionState.vpn => true,
      };
}

final offlineStateProvider = Provider<bool>((ref) {
  final isLoggedIn = ref.watch(userProvider.select((value) => value != null));
  return ref.watch(connectivityStatusProvider.select((value) => value == ConnectionState.offline)) && isLoggedIn;
});

final localConnectionAvailableProvider = StateProvider<bool>((ref) => false);

/// The device has a network but the server does not answer: its address may have changed.
@Riverpod(keepAlive: true)
class ServerUnreachable extends _$ServerUnreachable {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

@Riverpod(keepAlive: true)
class ConnectivityStatus extends _$ConnectivityStatus {
  Timer? _debounceTimer;
  int _probeId = 0;
  Completer<void>? _probeCompleter;
  // Not the time of day: a clock set back would hold the next probe up.
  final _sinceProbe = Stopwatch();

  @override
  ConnectionState build() {
    ref.listen(userProvider.select((value) => (value?.credentials.localUrl, value?.credentials.url)), (previous, next) {
      if (previous != next) {
        checkConnectivity(immediate: true);
      }
    });

    final subscription = Connectivity().onConnectivityChanged.listen((results) {
      _handleHardwareChange(results);
    });

    ref.onDispose(() {
      _debounceTimer?.cancel();
      subscription.cancel();
      _probeId++;
      _resolveProbe();
    });

    checkConnectivity(immediate: true);

    return ConnectionState.mobile;
  }

  Future<void> checkConnectivity({bool immediate = false}) async {
    final results = await Connectivity().checkConnectivity().catchError((_) => [ConnectivityResult.ethernet]);
    if (!ref.mounted) return;
    _handleHardwareChange(results, immediate: immediate);
  }

  Future<void> checkConnectivityThrottled() async {
    if (_sinceProbe.isRunning && _sinceProbe.elapsed < const Duration(seconds: 30)) return;
    // A request just succeeded; only re-probe in the background (without blocking other requests)
    // when that can change something: back online after an outage, or a localUrl we aren't using yet.
    _sinceProbe
      ..reset()
      ..start();
    final user = ref.read(userProvider);
    final hasLocalUrl = user?.credentials.localUrl?.isNotEmpty == true;
    final onLocal = ref.read(localConnectionAvailableProvider);
    if (state != ConnectionState.offline && (!hasLocalUrl || onLocal)) return;
    final results = await Connectivity().checkConnectivity().catchError((_) => [ConnectivityResult.ethernet]);
    if (!ref.mounted) return;
    final hardwareState = _parseHardwareState(results);
    if (hardwareState != ConnectionState.offline) {
      _queueProbe(hardwareState, immediate: true, blocking: false);
    }
  }

  /// Asks the server once, and holds nothing back meanwhile.
  Future<void> askAgain() async {
    final results = await Connectivity().checkConnectivity().catchError((_) => [ConnectivityResult.ethernet]);
    if (!ref.mounted) return;
    final hardwareState = _parseHardwareState(results);
    if (hardwareState != ConnectionState.offline) {
      _debounceTimer?.cancel();
      await _probeReachability(++_probeId, hardwareState);
    }
  }

  Future<void> waitForProbe() async => _probeCompleter?.future;

  void _handleHardwareChange(List<ConnectivityResult> results, {bool immediate = false}) {
    final hardwareState = _parseHardwareState(results);

    if (hardwareState == ConnectionState.offline) {
      _debounceTimer?.cancel();
      _probeId++;
      _resolveProbe();
      _updateState(ConnectionState.offline, isLocal: false, hasNetwork: false);
      return;
    }

    _queueProbe(hardwareState, immediate: immediate);
  }

  void _queueProbe(ConnectionState candidateState, {bool immediate = false, bool blocking = true}) {
    _debounceTimer?.cancel();
    final id = ++_probeId;
    if (blocking) {
      _probeCompleter ??= Completer<void>();
    }

    if (immediate) {
      unawaited(_probeReachability(id, candidateState));
    } else {
      _debounceTimer = Timer(
        const Duration(milliseconds: 500),
        () => unawaited(_probeReachability(id, candidateState)),
      );
    }
  }

  Future<void> _probeReachability(int id, ConnectionState candidateState) async {
    _sinceProbe
      ..reset()
      ..start();
    try {
      final user = ref.read(userProvider);
      if (user == null) return;

      final localUrl = user.credentials.localUrl;
      final remoteUrl = user.credentials.url;
      final serverId = user.credentials.serverId;

      final hasLocal = localUrl != null && localUrl.isNotEmpty;
      final hasRemote = remoteUrl.isNotEmpty;

      if (!hasLocal && !hasRemote) {
        if (_probeId == id) {
          _updateState(ConnectionState.offline, isLocal: false);
        }
        return;
      }

      // Probe local and remote in parallel and unblock waiters as soon as EITHER succeeds:
      // - If local responds first with matching serverId -> switch to local & unblock immediately.
      // - If remote responds first (e.g. away from home while LAN blackholes for 2s) ->
      //   switch to remote & unblock immediately, while still letting local upgrade if it replies later.
      final localFuture = hasLocal
          ? checkLocalNetworkPermission().then((permission) {
              if (permission != LocalNetworkPermissionStatus.granted) return null;
              return fetchSystemInfoDynamic(normalizeUrl(localUrl));
            })
          : Future<PublicSystemInfo?>.value(null);

      final remoteFuture = hasRemote
          ? fetchSystemInfoDynamic(
              normalizeUrl(remoteUrl),
              timeout: ref.read(clientSettingsProvider).serverAnswerTimeout,
            )
          : Future<PublicSystemInfo?>.value(null);

      var resolvedOnline = false;

      final localDone = localFuture.then((localConnection) {
        if (_probeId != id) return;
        if (localConnection?.id == serverId) {
          resolvedOnline = true;
          _updateState(candidateState, isLocal: true);
          _resolveProbe();
        }
      });

      final remoteDone = remoteFuture.then((remoteConnection) {
        if (_probeId != id) return;
        if (remoteConnection != null && !resolvedOnline) {
          resolvedOnline = true;
          _updateState(candidateState, isLocal: false);
          _resolveProbe();
        }
      });

      await Future.wait([localDone, remoteDone]);
      if (_probeId == id && !resolvedOnline) {
        _updateState(ConnectionState.offline, isLocal: false);
      }
    } finally {
      if (_probeId == id) {
        _resolveProbe();
      }
    }
  }

  void _updateState(ConnectionState newState, {required bool isLocal, bool hasNetwork = true}) {
    ref.read(serverUnreachableProvider.notifier).set(hasNetwork && newState == ConnectionState.offline);
    ref.read(localConnectionAvailableProvider.notifier).state = isLocal;
    state = newState;
  }

  void _resolveProbe() {
    if (!(_probeCompleter?.isCompleted ?? true)) {
      _probeCompleter?.complete();
    }
    _probeCompleter = null;
  }

  ConnectionState _parseHardwareState(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.vpn)) return ConnectionState.vpn;
    if (results.contains(ConnectivityResult.ethernet)) return ConnectionState.ethernet;
    if (results.contains(ConnectivityResult.wifi)) return ConnectionState.wifi;
    if (results.contains(ConnectivityResult.mobile)) return ConnectionState.mobile;
    return ConnectionState.offline;
  }
}

final http.Client _probeHttpClient = http.Client();

Future<PublicSystemInfo?> fetchSystemInfoDynamic(
  String baseUrl, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  if (baseUrl.isEmpty) return null;
  try {
    final uri = buildServerUriFromBase(baseUrl, pathSegments: const ['System', 'Info', 'Public']);
    if (uri == null) return null;

    final response = await _probeHttpClient.get(uri).timeout(timeout);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return PublicSystemInfo.fromJson(jsonDecode(response.body));
    }
    return null;
  } catch (e) {
    log(e.toString());
    return null;
  }
}
