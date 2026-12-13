import 'package:fladder/jellyfin/jellybot.swagger.dart';

typedef ProviderSearchHit = ({String providerId, ProviderSearchItemDto item});

/// Merges per-provider search responses (JellyBot web UI "all providers" behaviour).
/// A null `items` is a provider that failed. Duplicates (same provider + url + title) are dropped;
/// items without a url are always kept.
({List<ProviderSearchHit> hits, int failed}) mergeProviderResults(
  List<({String providerId, List<ProviderSearchItemDto>? items})> responses,
) {
  final hits = <ProviderSearchHit>[];
  final seen = <String>{};
  var failed = 0;
  for (final response in responses) {
    final items = response.items;
    if (items == null) {
      failed++;
      continue;
    }
    for (final item in items) {
      if (item.url == null || seen.add('${response.providerId}\n${item.url}\n${item.title}')) {
        hits.add((providerId: response.providerId, item: item));
      }
    }
  }
  return (hits: hits, failed: failed);
}
