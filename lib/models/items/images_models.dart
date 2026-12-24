import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/widgets.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart' as enums;
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;
import 'package:fladder/providers/image_provider.dart';
import 'package:fladder/util/custom_cache_manager.dart';
import 'package:fladder/util/image_sizing.dart';

final math.Random _backdropRng = math.Random();
final RegExp _tmdbSizeSegment = RegExp(r'(https?://image\.tmdb\.org/t/p/)(?:w\d+|original)(/)');

String _tmdbTierForWidth(int? width) {
  if (width == null) return 'original';
  if (width <= 185) return 'w185';
  if (width <= 342) return 'w342';
  if (width <= 500) return 'w500';
  if (width <= 780) return 'w780';
  if (width <= 1280) return 'w1280';
  return 'original';
}

String _rewriteJellyfinSizeParams(String path, ImageRequestSize size, bool fillBox) {
  final qIdx = path.indexOf('?');
  final widthKey = fillBox ? 'fillWidth' : 'maxWidth';
  final heightKey = fillBox ? 'fillHeight' : 'maxHeight';
  final sb = StringBuffer();
  if (qIdx < 0) {
    sb.write(path);
    var first = true;
    if (size.width != null) {
      sb.write('?');
      first = false;
      sb.write(widthKey);
      sb.write('=');
      sb.write(size.width);
    }
    if (size.height != null) {
      sb.write(first ? '?' : '&');
      sb.write(heightKey);
      sb.write('=');
      sb.write(size.height);
    }
    return sb.toString();
  }

  sb.write(path.substring(0, qIdx));
  final query = path.substring(qIdx + 1);
  var first = true;
  var start = 0;
  while (start <= query.length) {
    final amp = query.indexOf('&', start);
    final end = amp < 0 ? query.length : amp;
    if (end > start) {
      final eq = query.indexOf('=', start);
      final keyEnd = (eq >= 0 && eq < end) ? eq : end;
      final keyLen = keyEnd - start;
      final isSizeParam =
          (keyLen == 9 && (query.startsWith('fillWidth', start) || query.startsWith('maxHeight', start))) ||
          (keyLen == 10 && query.startsWith('fillHeight', start)) ||
          (keyLen == 8 && query.startsWith('maxWidth', start));
      if (!isSizeParam) {
        sb.write(first ? '?' : '&');
        first = false;
        sb.write(query.substring(start, end));
      }
    }
    if (amp < 0) break;
    start = amp + 1;
  }
  if (size.width != null) {
    sb.write(first ? '?' : '&');
    first = false;
    sb.write(widthKey);
    sb.write('=');
    sb.write(size.width);
  }
  if (size.height != null) {
    sb.write(first ? '?' : '&');
    sb.write(heightKey);
    sb.write('=');
    sb.write(size.height);
  }
  return sb.toString();
}

class ImagesData {
  final ImageData? primary;
  final ImageData? thumb;
  final List<ImageData>? backDrop;
  final ImageData? logo;
  ImagesData({
    this.primary,
    this.thumb,
    this.backDrop,
    this.logo,
  });

  bool get isEmpty {
    if (primary == null && thumb == null && backDrop == null) return true;
    return false;
  }

  ImageData? get firstOrNull {
    return primary ?? thumb ?? backDrop?.firstOrNull;
  }

  ImageData? get randomBackDrop {
    final list = backDrop;
    if (list == null || list.isEmpty) return primary;
    if (list.length == 1) return list.first;
    return list[_backdropRng.nextInt(list.length)];
  }

  static ImagesData? fromBaseItem(
    dto.BaseItemDto item,
    Ref ref, {
    Size backDrop = const Size(2000, 2000),
    Size thumb = const Size(1200, 1200),
    Size logo = const Size(500, 500),
    Size primary = const Size(600, 600),
    bool getOriginalSize = false,
  }) {
    final itemid = item.id;
    if (itemid == null) return null;
    final imageProvider = ref.read(imageUtilityProvider);
    final tags = item.imageTags;
    final hashes = item.imageBlurHashes;
    final primaryTag = tags?['Primary'];
    final thumbTag = tags?['Thumb'];
    final logoTag = tags?['Logo'];
    final backdropTags = item.backdropImageTags;
    final backdropHashes = hashes?.backdrop;
    final backDropH = backDrop.height.toInt();
    final backDropW = backDrop.width.toInt();

    return ImagesData(
      primary: primaryTag != null
          ? ImageData(
              path: getOriginalSize
                  ? imageProvider.getItemsOrigImageUrl(
                      itemid,
                      type: enums.ImageType.primary,
                    )
                  : imageProvider.getItemsImageUrl(
                      itemid,
                      type: enums.ImageType.primary,
                      maxHeight: primary.height.toInt(),
                      maxWidth: primary.width.toInt(),
                    ),
              key: "${itemid}_primary_$primaryTag",
              hash: hashes?.primary?[primaryTag] ?? "",
            )
          : null,
      thumb: thumbTag != null
          ? ImageData(
              path: getOriginalSize
                  ? imageProvider.getItemsOrigImageUrl(
                      itemid,
                      type: enums.ImageType.thumb,
                    )
                  : imageProvider.getItemsImageUrl(
                      itemid,
                      type: enums.ImageType.thumb,
                      maxHeight: thumb.height.toInt(),
                      maxWidth: thumb.width.toInt(),
                    ),
              key: "${itemid}_thumb_$thumbTag",
              hash: hashes?.thumb?[thumbTag] ?? "",
            )
          : null,
      logo: logoTag != null
          ? ImageData(
              path: getOriginalSize
                  ? imageProvider.getItemsOrigImageUrl(itemid, type: enums.ImageType.logo)
                  : imageProvider.getItemsImageUrl(
                      itemid,
                      type: enums.ImageType.logo,
                      maxHeight: logo.height.toInt(),
                      maxWidth: logo.width.toInt(),
                    ),
              key: "${itemid}_logo_$logoTag",
              hash: hashes?.logo?[logoTag] ?? "",
            )
          : null,
      backDrop: backdropTags == null || backdropTags.isEmpty
          ? const []
          : List<ImageData>.generate(backdropTags.length, (index) {
              final backdrop = backdropTags[index];
              return ImageData(
                path: getOriginalSize
                    ? imageProvider.getBackdropOrigImage(
                        itemid,
                        index,
                        backdrop,
                      )
                    : imageProvider.getBackdropImage(
                        itemid,
                        index,
                        backdrop,
                        maxHeight: backDropH,
                        maxWidth: backDropW,
                      ),
                key: "${itemid}_backdrop_${index}_$backdrop",
                hash: backdropHashes?[backdrop] ?? "",
              );
            }),
    );
  }

  static ImagesData? fromBaseItemParent(
    dto.BaseItemDto item,
    Ref ref, {
    Size backDrop = const Size(2000, 2000),
    Size thumb = const Size(1200, 1200),
    Size logo = const Size(500, 500),
    Size primary = const Size(600, 600),
  }) {
    final seriesId = item.seriesId;
    final parentId = item.parentId;
    if (seriesId == null && parentId == null) return null;

    final imageProvider = ref.read(imageUtilityProvider);
    final hashes = item.imageBlurHashes;
    final primaryTag = item.seriesPrimaryImageTag;
    final thumbTag = item.seriesThumbImageTag ?? item.parentThumbImageTag;
    final thumbItemId = item.parentThumbItemId ?? seriesId ?? parentId;
    final logoTag = item.parentLogoImageTag;
    final backdropTags = item.backdropImageTags;
    final backdropItemId = seriesId ?? parentId;
    final backdropHashes = hashes?.backdrop;
    final backDropH = backDrop.height.toInt();
    final backDropW = backDrop.width.toInt();

    return ImagesData(
      primary: primaryTag != null
          ? ImageData(
              path: imageProvider.getItemsImageUrl(
                seriesId,
                type: enums.ImageType.primary,
                maxHeight: primary.height.toInt(),
                maxWidth: primary.width.toInt(),
              ),
              key: "${seriesId}_primary_$primaryTag",
              hash: hashes?.primary?[primaryTag] ?? "",
            )
          : null,
      thumb: thumbTag != null
          ? ImageData(
              path: imageProvider.getItemsImageUrl(
                thumbItemId,
                type: enums.ImageType.thumb,
                maxHeight: thumb.height.toInt(),
                maxWidth: thumb.width.toInt(),
              ),
              key: "${thumbItemId}_thumb_$thumbTag",
              hash: hashes?.thumb?[thumbTag] ?? "",
            )
          : null,
      logo: logoTag != null
          ? ImageData(
              path: imageProvider.getItemsImageUrl(
                seriesId,
                type: enums.ImageType.logo,
                maxHeight: logo.height.toInt(),
                maxWidth: logo.width.toInt(),
              ),
              key: "${seriesId}_logo_$logoTag",
              hash: hashes?.logo?[logoTag] ?? "",
            )
          : null,
      backDrop: backdropTags == null || backdropTags.isEmpty || backdropItemId == null
          ? const []
          : List<ImageData>.generate(backdropTags.length, (index) {
              final backdrop = backdropTags[index];
              return ImageData(
                path: imageProvider.getBackdropImage(
                  backdropItemId,
                  index,
                  backdrop,
                  maxHeight: backDropH,
                  maxWidth: backDropW,
                ),
                key: "${backdropItemId}_backdrop_${index}_$backdrop",
                hash: backdropHashes?[backdrop] ?? "",
              );
            }),
    );
  }

  static ImagesData? fromPersonDto(
    dto.BaseItemPerson item,
    Ref ref, {
    Size backDrop = const Size(2000, 2000),
    Size logo = const Size(1000, 1000),
    Size primary = const Size(500, 500),
  }) {
    return ImagesData(
      primary: (item.primaryImageTag != null && item.imageBlurHashes != null)
          ? ImageData(
              path: ref.read(imageUtilityProvider).getItemsImageUrl(
                    item.id ?? "",
                    type: enums.ImageType.primary,
                    maxHeight: primary.height.toInt(),
                    maxWidth: primary.width.toInt(),
                  ),
              key: "${item.id ?? ""}_primary_${item.primaryImageTag ?? ''}",
              hash: item.imageBlurHashes?.primary?[item.primaryImageTag] ?? '')
          : null,
      thumb: null,
      logo: null,
      backDrop: null,
    );
  }

  @override
  String toString() => 'ImagesData(primary: $primary, thumb: $thumb, backDrop: $backDrop, logo: $logo)';

  ImagesData copyWith({
    ValueGetter<ImageData?>? primary,
    ValueGetter<ImageData?>? thumb,
    ValueGetter<List<ImageData>?>? backDrop,
    ValueGetter<ImageData?>? logo,
  }) {
    return ImagesData(
      primary: primary != null ? primary() : this.primary,
      thumb: thumb != null ? thumb() : this.thumb,
      backDrop: backDrop != null ? backDrop() : this.backDrop,
      logo: logo != null ? logo() : this.logo,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'primary': primary?.toMap(),
      'thumb': thumb?.toMap(),
      'backDrop': backDrop?.map((x) => x.toMap()).toList(),
      'logo': logo?.toMap(),
    };
  }

  factory ImagesData.fromMap(Map<String, dynamic> map) {
    return ImagesData(
      primary: map['primary'] != null ? ImageData.fromMap(map['primary']) : null,
      thumb: map['thumb'] != null ? ImageData.fromMap(map['thumb']) : null,
      backDrop:
          map['backDrop'] != null ? List<ImageData>.from(map['backDrop']?.map((x) => ImageData.fromMap(x))) : null,
      logo: map['logo'] != null ? ImageData.fromMap(map['logo']) : null,
    );
  }

  String toJson() => json.encode(toMap());

  factory ImagesData.fromJson(String source) => ImagesData.fromMap(json.decode(source));

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is ImagesData &&
        other.primary?.hash == primary?.hash &&
        other.backDrop?.length == backDrop?.length &&
        other.logo?.hash == logo?.hash;
  }

  @override
  int get hashCode => Object.hash(primary?.hash, Object.hashAll(backDrop?.map((e) => e.hash) ?? []), logo?.hash);
}

class ImageData {
  final String path;
  final String hash;
  final String key;
  ImageData({
    this.path = '',
    this.hash = '',
    this.key = '',
  });

  ImageProvider get imageProvider {
    if (path.startsWith("http")) {
      return CachedNetworkImageProvider(
        cacheKey: key,
        cacheManager: CustomCacheManager.instance,
        path,
      );
    } else {
      return FileImage(File(path));
    }
  }

  ImageProvider sizedImageProvider(ImageRequestSize size, BoxFit fit) {
    // The requested box rarely has the proportions of a local file, so decoding to it would stretch the image.
    if (size.isEmpty || !path.startsWith("http")) return imageProvider;
    final fillBox = switch (fit) {
      BoxFit.contain || BoxFit.scaleDown || BoxFit.none => false,
      _ => true,
    };
    final String resolvedUrl;
    if (path.length > 26 && path.codeUnitAt(8) == 105 && path.contains('image.tmdb.org/t/p/')) {
      final tier = _tmdbTierForWidth(size.width ?? size.height);
      resolvedUrl = path.replaceFirstMapped(_tmdbSizeSegment, (m) => '${m.group(1)}$tier${m.group(2)}');
    } else {
      resolvedUrl = _rewriteJellyfinSizeParams(path, size, fillBox);
    }
    return CachedNetworkImageProvider(
      cacheKey: '${key}_${fillBox ? 'fill' : 'max'}_${size.cacheSuffix}',
      cacheManager: CustomCacheManager.instance,
      resolvedUrl,
    );
  }

  ImageProvider get nonCachedImageProvider {
    if (path.startsWith("http")) {
      return CachedNetworkImageProvider(
        cacheKey: UniqueKey().toString(),
        cacheManager: CustomCacheManager.instance,
        path,
      );
    } else {
      return FileImage(File(path));
    }
  }

  @override
  String toString() => 'ImageData(path: $path, hash: $hash, key: $key)';

  ImageData copyWith({
    String? path,
    String? hash,
    String? key,
  }) {
    return ImageData(
      path: path ?? this.path,
      hash: hash ?? this.hash,
      key: key ?? this.key,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'path': path,
      'hash': hash,
      'key': key,
    };
  }

  factory ImageData.fromMap(Map<String, dynamic> map) {
    return ImageData(
      path: map['path'] ?? '',
      hash: map['hash'] ?? '',
      key: map['key'] ?? '',
    );
  }

  String toJson() => json.encode(toMap());

  factory ImageData.fromJson(String source) => ImageData.fromMap(json.decode(source));
}
