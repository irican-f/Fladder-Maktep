import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/util/jellybot_search_merge.dart';

ProviderSearchItemDto _item(String title, [String? url]) => ProviderSearchItemDto(title: title, url: url);

void main() {
  group('mergeProviderResults', () {
    test('drops a duplicate within a provider and keeps response order', () {
      final result = mergeProviderResults([
        (providerId: 'a', items: [_item('One', 'u1'), _item('Two', 'u2'), _item('One', 'u1')]),
        (providerId: 'b', items: [_item('Three', 'u3')]),
      ]);
      expect(result.failed, 0);
      expect(result.hits.map((h) => '${h.providerId}:${h.item.title}'), ['a:One', 'a:Two', 'b:Three']);
    });

    test('null items counts as failed and keeps the other provider hits', () {
      final result = mergeProviderResults([
        (providerId: 'a', items: null),
        (providerId: 'b', items: [_item('Three', 'u3')]),
      ]);
      expect(result.failed, 1);
      expect(result.hits.single.providerId, 'b');
    });

    test('same url and title on two providers keeps both', () {
      final result = mergeProviderResults([
        (providerId: 'a', items: [_item('One', 'u1')]),
        (providerId: 'b', items: [_item('One', 'u1')]),
      ]);
      expect(result.hits.map((h) => h.providerId), ['a', 'b']);
    });

    test('items without a url are kept', () {
      final result = mergeProviderResults([
        (providerId: 'a', items: [_item('One'), _item('Two')]),
      ]);
      expect(result.hits, hasLength(2));
    });
  });
}
