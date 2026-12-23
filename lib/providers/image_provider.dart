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

  String? _lastServerUrl;
  String? _cachedBasePrefix;
  bool _hasQueryOrFragment = false;

  String get currentServerUrl {
    return ref.read(serverUrlProvider) ?? "";
  }

  /// Returns the normalized base URL without trailing slash (e.g. `https://host:8096/jellyfin`),
  /// cached across calls while `serverUrlProvider` stays unchanged.
  String? _fastBasePrefix() {
    final raw = ref.read(serverUrlProvider);
    if (raw == null || raw.isEmpty) return null;
    if (identical(raw, _lastServerUrl) || raw == _lastServerUrl) {
      return _hasQueryOrFragment ? null : _cachedBasePrefix;
    }
    _lastServerUrl = raw;
    final parsed = tryParseServerBaseUri(raw);
    if (parsed == null) {
      _cachedBasePrefix = null;
      _hasQueryOrFragment = false;
      return null;
    }
    _hasQueryOrFragment = parsed.hasQuery || parsed.hasFragment;
    if (_hasQueryOrFragment) {
      _cachedBasePrefix = null;
      return null;
    }
    final segments = parsed.pathSegments.where((s) => s.isNotEmpty);
    final pathPrefix = segments.isEmpty ? '' : '/${segments.join('/')}';
    final authority = parsed.hasPort ? '${parsed.host}:${parsed.port}' : parsed.host;
    final userInfo = parsed.userInfo.isNotEmpty ? '${parsed.userInfo}@' : '';
    _cachedBasePrefix = '${parsed.scheme}://$userInfo$authority$pathPrefix';
    return _cachedBasePrefix;
  }

  String getUserImageUrl(String id, {String? tag}) {
    final typeValue = ImageType.primary.value ?? 'Primary';
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimplePathSegment(id) && (tag == null || _isSimplePathSegment(tag))) {
      return tag != null
          ? '$prefix/Users/$id/Images/$typeValue?tag=$tag'
          : '$prefix/Users/$id/Images/$typeValue';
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
    if (prefix != null && _isSimplePathSegment(itemId)) {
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
    if (prefix != null && _isSimplePathSegment(itemId)) {
      return '$prefix/Items/$itemId/Images/$typeValue';
    }
    try {
      return buildServerUrl(ref, pathSegments: ['Items', itemId, 'Images', typeValue]);
    } catch (e) {
      return "";
    }
  }

  String getBackdropOrigImage(
    String itemId,
    int index,
    String hash,
  ) {
    final prefix = _fastBasePrefix();
    if (prefix != null && _isSimplePathSegment(itemId) && _isSimplePathSegment(hash)) {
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
    if (prefix != null && _isSimplePathSegment(itemId) && _isSimplePathSegment(hash)) {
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
    if (prefix != null && _isSimplePathSegment(itemId)) {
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
