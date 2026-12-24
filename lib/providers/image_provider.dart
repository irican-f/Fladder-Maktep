import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/providers/api_provider.dart';

const _defaultHeight = 576;
const _defaultWidth = 384;
const _defaultQuality = 90;

final imageUtilityProvider = Provider<ImageNotifier>((ref) {
  return ImageNotifier(ref: ref);
});

bool _isSimplePathSegment(String value) {
  for (var i = 0; i < value.length; i++) {
    final c = value.codeUnitAt(i);
    final isAlnum = (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122);
    if (!isAlnum && c != 45 && c != 95 && c != 46) {
      return false;
    }
  }
  return value.isNotEmpty;
}

class ImageNotifier {
  final Ref ref;
  ImageNotifier({
    required this.ref,
  });

  String? _prefixUrl;
  String? _cachedBasePrefix;
  bool _hasQueryOrFragment = false;
  String? _lastSimpleSegment;

  String get currentServerUrl {
    return ref.read(serverUrlProvider) ?? "";
  }

  void _updatePrefix(String? raw) {
    if (raw == null || raw.isEmpty) {
      _cachedBasePrefix = null;
      _hasQueryOrFragment = false;
      return;
    }
    final parsed = tryParseServerBaseUri(raw);
    if (parsed == null) {
      _cachedBasePrefix = null;
      _hasQueryOrFragment = false;
      return;
    }
    _hasQueryOrFragment = parsed.hasQuery || parsed.hasFragment;
    if (_hasQueryOrFragment) {
      _cachedBasePrefix = null;
      return;
    }
    final segments = parsed.pathSegments.where((s) => s.isNotEmpty);
    final pathPrefix = segments.isEmpty ? '' : '/${segments.join('/')}';
    final authority = parsed.hasPort ? '${parsed.host}:${parsed.port}' : parsed.host;
    final userInfo = parsed.userInfo.isNotEmpty ? '${parsed.userInfo}@' : '';
    _cachedBasePrefix = '${parsed.scheme}://$userInfo$authority$pathPrefix';
  }

  /// Returns the normalized base URL without trailing slash (e.g. `https://host:8096/jellyfin`).
  /// Read, not listened to: the URL depends on the user, whose provider asks this one for the avatar.
  String? _fastBasePrefix() {
    final url = ref.read(serverUrlProvider);
    if (url != _prefixUrl) {
      _prefixUrl = url;
      _updatePrefix(url);
    }
    return _hasQueryOrFragment ? null : _cachedBasePrefix;
  }

  bool _isSimpleCached(String value) {
    if (identical(value, _lastSimpleSegment)) return true;
    if (_isSimplePathSegment(value)) {
      _lastSimpleSegment = value;
      return true;
    }
    return false;
  }

  String getUserImageUrl(String id, {String? tag}) {
    final typeValue = ImageType.primary.value ?? 'Primary';
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimpleCached(id) && (tag == null || _isSimplePathSegment(tag))) {
      return tag != null ? '$prefix/Users/$id/Images/$typeValue?tag=$tag' : '$prefix/Users/$id/Images/$typeValue';
    }
    return buildServerUrl(ref, pathSegments: ['Users', id, 'Images', typeValue], queryParameters: {'tag': tag});
  }

  String getItemsImageUrl(
    String? itemId, {
    ImageType type = ImageType.primary,
    int maxHeight = _defaultHeight,
    int maxWidth = _defaultWidth,
    int quality = _defaultQuality,
  }) {
    if (itemId == null || itemId.isEmpty) return "";
    final typeValue = type.value ?? 'Primary';
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimpleCached(itemId)) {
      return '$prefix/Items/$itemId/Images/$typeValue?fillHeight=$maxHeight&fillWidth=$maxWidth&quality=$quality';
    }
    try {
      return buildServerUrl(
        ref,
        pathSegments: ['Items', itemId, 'Images', typeValue],
        queryParameters: {
          'fillHeight': maxHeight.toString(),
          'fillWidth': maxWidth.toString(),
          'quality': quality.toString(),
        },
      );
    } catch (e) {
      return "";
    }
  }

  String getItemsOrigImageUrl(String? itemId, {ImageType type = ImageType.primary}) {
    if (itemId == null || itemId.isEmpty) return "";
    final typeValue = type.value ?? 'Primary';
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimpleCached(itemId)) {
      return '$prefix/Items/$itemId/Images/$typeValue';
    }
    try {
      return buildServerUrl(ref, pathSegments: ['Items', itemId, 'Images', typeValue]);
    } catch (e) {
      return "";
    }
  }

  String getBackdropOrigImage(String itemId, int index, String hash) {
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimpleCached(itemId) && _isSimplePathSegment(hash)) {
      return '$prefix/Items/$itemId/Images/Backdrop/$index?tag=$hash';
    }
    try {
      return buildServerUrl(
        ref,
        pathSegments: ['Items', itemId, 'Images', 'Backdrop', index.toString()],
        queryParameters: {
          'tag': hash,
        },
      );
    } catch (e) {
      return "";
    }
  }

  String getBackdropImage(
    String itemId,
    int index,
    String hash, {
    int maxHeight = _defaultHeight,
    int maxWidth = _defaultWidth,
    int quality = _defaultQuality,
  }) {
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimpleCached(itemId) && _isSimplePathSegment(hash)) {
      return '$prefix/Items/$itemId/Images/Backdrop/$index?tag=$hash&fillHeight=$maxHeight&fillWidth=$maxWidth&quality=$quality';
    }
    try {
      return buildServerUrl(
        ref,
        pathSegments: ['Items', itemId, 'Images', 'Backdrop', index.toString()],
        queryParameters: {
          'tag': hash,
          'fillHeight': maxHeight.toString(),
          'fillWidth': maxWidth.toString(),
          'quality': quality.toString(),
        },
      );
    } catch (e) {
      return "";
    }
  }

  String getChapterUrl(
    String itemId,
    int index, {
    ImageType type = ImageType.primary,
    int maxHeight = _defaultHeight,
    int maxWidth = _defaultWidth,
    int quality = _defaultQuality,
  }) {
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimpleCached(itemId)) {
      return '$prefix/Items/$itemId/Images/Chapter/$index?fillHeight=$maxHeight&fillWidth=$maxWidth&quality=$quality';
    }
    try {
      return buildServerUrl(
        ref,
        pathSegments: ['Items', itemId, 'Images', 'Chapter', index.toString()],
        queryParameters: {
          'fillHeight': maxHeight.toString(),
          'fillWidth': maxWidth.toString(),
          'quality': quality.toString(),
        },
      );
    } catch (e) {
      return "";
    }
  }
}
