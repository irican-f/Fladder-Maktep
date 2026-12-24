import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'metered_connection_provider.g.dart';

/// Whether the user is on mobile data. Asked of the device itself: the app's own connection state also says "mobile"
/// while it doesn't know.
@Riverpod(keepAlive: true)
class MeteredConnection extends _$MeteredConnection {
  @override
  bool build() {
    void take(List<ConnectivityResult> results) => state = isMobileData(results);
    void giveUp(Object _) => state = false;
    final changes = Connectivity().onConnectivityChanged.listen(take, onError: giveUp);
    ref.onDispose(changes.cancel);
    Connectivity().checkConnectivity().then(take, onError: giveUp);
    // For the moment it takes to know.
    return true;
  }

  /// Said at each change of network, from one Wi-Fi to another too: what was asked for on the last one may never come.
  @override
  bool updateShouldNotify(bool previous, bool next) => true;
}

/// With a VPN, the network under it is often in the list too.
bool isMobileData(List<ConnectivityResult> results) =>
    results.contains(ConnectivityResult.mobile) &&
    !results.contains(ConnectivityResult.wifi) &&
    !results.contains(ConnectivityResult.ethernet);
