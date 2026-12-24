import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/user_provider.dart';

import 'support/fake_jellyfin_server.dart';
import 'support/harness.dart';

/// The account is asked in four requests at once: one that fails, or a user who changes meanwhile, loses nothing.
void main() {
  setUpBench();

  late FakeJellyfinServer server;
  setUp(() async => server = await FakeJellyfinServer.start());
  tearDown(() => server.stop());

  Future<(User, AccountModel? Function())> signedIn() async {
    final container = await benchContainer();
    addTearDown(container.dispose);
    final user = container.read(userProvider.notifier);
    user.loginUser(benchAccount(server.url));
    await container.read(jellyApiProvider).systemInfoPublicGet();
    return (user, () => container.read(userProvider));
  }

  test('a failing request keeps what the app knew, and the others still count', () async {
    final (user, state) = await signedIn();
    server.setAnswer('/DisplayPreferences/usersettings', {
      'Id': 'usersettings',
      'CustomPrefs': {'preferOriginalAudio': 'true'},
    });
    await user.updateInformation();
    final before = state()!;
    expect(before.quickConnectState, isTrue);
    expect(before.userSettings!.preferOriginalAudio, isTrue);
    expect(before.serverConfiguration, isNotNull);

    for (final failing in ['/QuickConnect', '/System/Configuration', '/DisplayPreferences']) {
      server.setFailing([failing]);
      server.setAnswer('/Users/Me', {'Id': 'user', 'Name': 'after $failing'});
      expect(await user.updateInformation(), isNotNull, reason: failing);
      expect(state()!.name, 'after $failing');
      expect(state()!.quickConnectState, isTrue);
      expect('${state()!.userSettings}', '${before.userSettings}');
      expect(state()!.serverConfiguration, before.serverConfiguration);
    }
  });

  test('nothing changes when the account itself does not answer', () async {
    final (user, state) = await signedIn();
    await user.updateInformation();
    final before = state();
    server.setFailing(['/Users/Me']);
    expect(await user.updateInformation(), isNull);
    expect(state(), before);
  });

  test('the answers for one user are not written on the next one', () async {
    final (user, state) = await signedIn();
    server.setLatency(const Duration(milliseconds: 200));
    final update = user.updateInformation();
    user.loginUser(benchAccount(server.url).copyWith(id: 'other', name: 'other'));
    expect(await update, isNull);
    expect(state()!.id, 'other');
    expect(state()!.name, 'other');
  });
}
