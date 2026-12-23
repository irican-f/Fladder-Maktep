import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// An image produced by [load]. Two with the same [id] share one entry of the image cache.
class LoadedImage extends ImageProvider<LoadedImage> {
  const LoadedImage(this.id, this.load);

  final Object id;
  final Future<ui.Image> Function() load;

  @override
  Future<LoadedImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(LoadedImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_load(key));

  Future<ImageInfo> _load(LoadedImage key) async {
    try {
      return ImageInfo(image: await key.load());
    } catch (_) {
      // A failure must not stay cached.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is LoadedImage && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Decodes a whole encoded image.
Future<ui.Image> decodeWhole(ui.ImmutableBuffer buffer) async {
  final codec = await ui.instantiateImageCodecFromBuffer(buffer);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}
