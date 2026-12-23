import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class CustomShaderMask extends StatefulWidget {
  final Widget child;
  const CustomShaderMask({required this.child, super.key});

  @override
  CustomShaderMaskState createState() => CustomShaderMaskState();
}

class CustomShaderMaskState extends State<CustomShaderMask> {
  static ui.Image? _sharedGradientImage;
  static Future<ui.Image>? _sharedLoadFuture;

  ui.Image? gradientImage = _sharedGradientImage;

  @override
  void initState() {
    super.initState();
    if (gradientImage == null) {
      _loadSharedImage('assets/gradient.png');
    }
  }

  Future<void> _loadSharedImage(String assetPath) async {
    _sharedLoadFuture ??= () async {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      _sharedGradientImage = frame.image;
      return frame.image;
    }();
    final image = await _sharedLoadFuture!;
    if (!mounted) return;
    setState(() => gradientImage = image);
  }

  @override
  Widget build(BuildContext context) {
    final image = gradientImage;
    if (image == null) {
      return const SizedBox.shrink();
    }

    return RepaintBoundary(
      child: ShaderMask(
        shaderCallback: (Rect bounds) {
          final scaleX = bounds.width / image.width;
          final scaleY = bounds.height / image.height;
          final matrix = Matrix4.diagonal3Values(scaleX, scaleY, 1);
          return ImageShader(
            image,
            TileMode.clamp,
            TileMode.clamp,
            matrix.storage,
          );
        },
        blendMode: BlendMode.dstIn,
        child: widget.child,
      ),
    );
  }
}
