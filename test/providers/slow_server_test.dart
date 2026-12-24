import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/playback/playback_model.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/user_provider.dart';

import '../regressions/support/fake_jellyfin_server.dart';
import '../regressions/support/harness.dart';

void main() {
  setUpBench();

  test('a server that needs 2.5 s to answer is slow, not gone', () async {
    final server = await FakeJellyfinServer.start();
    addTearDown(server.stop);
    server.setLatency(const Duration(milliseconds: 2500));
    final container = await benchContainer();
    addTearDown(container.dispose);
    container.read(userProvider.notifier).loginUser(benchAccount(server.url));
    expect(await container.read(playbackModelHelper).serverAnswers(), isTrue);
    expect(container.read(offlineStateProvider), isFalse);
    expect(container.read(serverUnreachableProvider), isFalse);
  });
}
