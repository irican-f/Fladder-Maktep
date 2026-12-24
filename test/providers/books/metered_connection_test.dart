import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/providers/metered_connection_provider.dart';

void main() {
  test('mobile data is told from the networks nobody pays for', () {
    const mobile = ConnectivityResult.mobile;
    expect(isMobileData([mobile]), isTrue);
    expect(isMobileData([ConnectivityResult.vpn, mobile]), isTrue);
    expect(isMobileData([mobile, ConnectivityResult.wifi]), isFalse);
    for (final result in ConnectivityResult.values.where((result) => result != mobile)) {
      expect(isMobileData([result]), isFalse, reason: result.name);
    }
    expect(isMobileData([]), isFalse);
  });
}
