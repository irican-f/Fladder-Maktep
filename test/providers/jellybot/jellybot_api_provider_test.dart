import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/providers/jellybot_api_provider.dart';

void main() {
  group('jellyfinTokenAsAuthorization', () {
    test('moves the Jellyfin token into Authorization', () {
      final headers = jellyfinTokenAsAuthorization({'X-Jellyfin-Token': 'abc123', 'Accept': 'application/json'});

      expect(headers, {'Accept': 'application/json', 'Authorization': 'MediaBrowser Token="abc123"'});
    });

    test('leaves requests without a Jellyfin token untouched', () {
      final original = {'Accept': 'application/json'};

      expect(jellyfinTokenAsAuthorization(original), same(original));
    });

    test("gives calls that don't name a token the signed-in user's, so admin calls are identified too", () {
      expect(jellyfinTokenAsAuthorization({'Accept': 'application/json'}, fallbackToken: 'user'), {
        'Accept': 'application/json',
        'Authorization': 'MediaBrowser Token="user"',
      });
    });

    test('drops an empty Jellyfin token header when there is no token to send', () {
      expect(jellyfinTokenAsAuthorization({'X-Jellyfin-Token': '', 'Accept': 'application/json'}), {
        'Accept': 'application/json',
      });
    });

    test('keeps the token a call names over the signed-in one', () {
      expect(jellyfinTokenAsAuthorization({'X-Jellyfin-Token': 'account'}, fallbackToken: 'user'), {
        'Authorization': 'MediaBrowser Token="account"',
      });
    });
  });
}
