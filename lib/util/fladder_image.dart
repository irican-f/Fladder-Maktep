import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:flutter_blurhash/flutter_blurhash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/util/image_sizing.dart';

class FladderImage extends ConsumerStatefulWidget {
  final ImageData? image;
  final Widget Function(BuildContext context, Widget child, int? frame, bool wasSynchronouslyLoaded)? frameBuilder;
  final Widget Function(BuildContext context, Object object, StackTrace? stack)? imageErrorBuilder;
  final Widget? placeHolder;
  final StackFit stackFit;
  final BoxFit fit;
  final BoxFit? blurFit;
  final AlignmentGeometry? alignment;
  final bool disableBlur;
  final bool blurOnly;
  final int? decodeHeight;
  final bool cachedImage;
  const FladderImage({
    required this.image,
    this.frameBuilder,
    this.imageErrorBuilder,
    this.placeHolder,
    this.stackFit = StackFit.expand,
    this.fit = BoxFit.cover,
    this.blurFit,
    this.alignment,
    this.disableBlur = false,
    this.blurOnly = false,
    this.decodeHeight,
    this.cachedImage = true,
    super.key,
  });

  @override
  ConsumerState<FladderImage> createState() => _FladderImageState();
}

class _FladderImageState extends ConsumerState<FladderImage> with SingleTickerProviderStateMixin {
  AnimationController? _fade;
  Animation<double>? _fadeCurve;
  bool _isOpaqueLoaded = false;
  ImageRequestSize? _requestSize;
  ImageRequestSize? _pendingSize;
  Timer? _resizeTimer;

  Object? _cachedProviderKey;
  ImageProvider? _cachedProvider;

  AnimationController _ensureFadeController() {
    if (_fade != null) return _fade!;
    final controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_isOpaqueLoaded && mounted) {
        setState(() => _isOpaqueLoaded = true);
      }
    });
    _fade = controller;
    _fadeCurve = CurvedAnimation(parent: controller, curve: Curves.easeIn);
    return controller;
  }

  @override
  void didUpdateWidget(covariant FladderImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image?.key != widget.image?.key) {
      _resizeTimer?.cancel();
      _requestSize = null;
      _cachedProviderKey = null;
      _cachedProvider = null;
      _isOpaqueLoaded = false;
      _fade?.value = 0;
    } else if (oldWidget.image?.path != widget.image?.path) {
      _cachedProviderKey = null;
      _cachedProvider = null;
    }
  }

  @override
  void dispose() {
    _resizeTimer?.cancel();
    _fade?.dispose();
    super.dispose();
  }

  ImageRequestSize _resolveRequestSize(ImageRequestSize measured) {
    final current = _requestSize;
    if (current == null) return _requestSize = measured;
    if (!current.covers(measured) && _pendingSize?.covers(measured) != true) {
      _pendingSize = measured;
      _resizeTimer?.cancel();
      _resizeTimer = Timer(const Duration(milliseconds: 300), () {
        if (!mounted) return;
        setState(() {
          _requestSize = current.merge(measured);
          _cachedProviderKey = null;
        });
        _pendingSize = null;
      });
    }
    return current;
  }

  ImageProvider _imageProvider(ImageData image, BoxConstraints constraints) {
    if (!widget.cachedImage) {
      final key = (image.key, false);
      if (_cachedProviderKey == key && _cachedProvider != null) return _cachedProvider!;
      _cachedProviderKey = key;
      return _cachedProvider = image.nonCachedImageProvider;
    }
    final decodeHeight = widget.decodeHeight;
    if (decodeHeight != null) {
      final key = (image.key, 'decode', decodeHeight);
      if (_cachedProviderKey == key && _cachedProvider != null) return _cachedProvider!;
      _cachedProviderKey = key;
      return _cachedProvider = ResizeImage(image.imageProvider, policy: ResizeImagePolicy.fit, height: decodeHeight);
    }
    final requestSize = _resolveRequestSize(ImageRequestSize.fromConstraints(context, constraints));
    final key = (image.key, requestSize, widget.fit);
    if (_cachedProviderKey == key && _cachedProvider != null) return _cachedProvider!;
    _cachedProviderKey = key;
    return _cachedProvider = image.sizedImageProvider(requestSize, widget.fit);
  }

  @override
  Widget build(BuildContext context) {
    final newImage = widget.image;
    if (newImage == null) {
      return widget.placeHolder ?? const SizedBox.shrink();
    }

    final useBluredPlaceHolder = ref.watch(clientSettingsProvider.select((value) => value.blurPlaceHolders));

    final showBlur =
        newImage.hash.isNotEmpty &&
        (widget.blurOnly || (!widget.disableBlur && useBluredPlaceHolder && !_isOpaqueLoaded));

    if (widget.blurOnly) {
      return showBlur
          ? SizedBox.expand(
              key: Key(newImage.key),
              child: Image(
                image: BlurHashImage(newImage.hash, decodingHeight: 16, decodingWidth: 16),
                fit: widget.blurFit ?? widget.fit,
              ),
            )
          : const SizedBox.shrink();
    }

    final fadeOpacity = widget.frameBuilder == null
        ? (_isOpaqueLoaded ? const AlwaysStoppedAnimation<double>(1.0) : (_fadeCurve ?? _ensureFadeCurve()))
        : null;

    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        key: Key(newImage.key),
        fit: widget.stackFit,
        children: [
          if (showBlur)
            Image(
              image: BlurHashImage(
                newImage.hash,
                decodingHeight: 16,
                decodingWidth: 16,
              ),
              fit: widget.blurFit ?? widget.fit,
              height: 16,
            ),
          Image(
            // Providers are told apart by their cache key: one that failed at another address needs a new start.
            key: ValueKey(newImage.path),
            image: _imageProvider(newImage, constraints),
            fit: widget.fit,
            alignment: widget.alignment ?? Alignment.center,
            gaplessPlayback: true,
            errorBuilder: widget.imageErrorBuilder,
            frameBuilder: widget.frameBuilder ?? _fadeIn,
            opacity: fadeOpacity,
          ),
        ],
      ),
    );
  }

  Animation<double> _ensureFadeCurve() {
    _ensureFadeController();
    return _fadeCurve!;
  }

  Widget _fadeIn(BuildContext context, Widget child, int? frame, bool wasSynchronouslyLoaded) {
    if (frame != null && !_isOpaqueLoaded) {
      if (wasSynchronouslyLoaded) {
        _isOpaqueLoaded = true;
        _fade?.value = 1;
      } else {
        final fade = _ensureFadeController();
        if (fade.isDismissed) {
          fade.forward();
        }
      }
    }
    return child;
  }
}
