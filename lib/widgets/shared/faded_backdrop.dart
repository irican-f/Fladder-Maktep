import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/util/image_sizing.dart';

/// How much of each side fades out, from 0 to 0.5: the parameters of FadeEdges.
typedef EdgeFades = ({double left, double top, double right, double bottom});

/// The picture FadeEdges gives around a cover image aligned to the top, drawn in one go: the image is a mesh whose
/// corners carry the transparency. FadeEdges needs a layer as large as the image on every frame, too much for the
/// browser of a TV.
class FadedBackdrop extends StatefulWidget {
  final ImageData image;
  final EdgeFades fades;
  const FadedBackdrop({required this.image, required this.fades, super.key});

  @override
  State<FadedBackdrop> createState() => _FadedBackdropState();
}

class _FadedBackdropState extends State<FadedBackdrop> with SingleTickerProviderStateMixin {
  // As FladderImage shows its images.
  late final AnimationController _fadeIn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final Animation<double> _opacity = CurvedAnimation(parent: _fadeIn, curve: Curves.easeIn);
  late final ImageStreamListener _listener = ImageStreamListener(_onImage, onError: (_, _) {});
  ImageStream? _stream;
  ImageProvider? _provider;
  FadedMesh? _mesh;
  ImageInfo? _info;

  void _onImage(ImageInfo info, bool synchronous) {
    setState(() {
      _info?.dispose();
      _info = info;
    });
    if (synchronous) {
      _fadeIn.value = 1;
    } else {
      _fadeIn.forward();
    }
  }

  void _load(ImageProvider provider) {
    if (provider == _provider || !mounted) return;
    _provider = provider;
    _stream?.removeListener(_listener);
    _stream = provider.resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void didUpdateWidget(covariant FadedBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image.key != widget.image.key) {
      _info?.dispose();
      _info = null;
      _fadeIn.value = 0;
    }
    // Providers are told apart by their cache key: one that failed at another address needs a new start.
    if (oldWidget.image.path != widget.image.path) {
      _provider = null;
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _info?.dispose();
    _mesh?.dispose();
    _fadeIn.dispose();
    super.dispose();
  }

  FadedMesh _meshFor(ui.Image image, Size size) {
    final mesh = _mesh;
    if (mesh != null && mesh.isFor(image, size, widget.fades)) return mesh;
    mesh?.dispose();
    return _mesh = FadedMesh(image, size, widget.fades);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final provider = widget.image.sizedImageProvider(
        ImageRequestSize.fromConstraints(context, constraints),
        BoxFit.cover,
      );
      if (provider != _provider) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _load(provider));
      }
      final image = _info?.image;
      final size = constraints.biggest;
      return SizedBox.expand(
        child: image == null || size.isEmpty
            ? null
            : CustomPaint(painter: _FadedMeshPainter(_meshFor(image, size), _opacity)),
      );
    },
  );
}

/// An image cut in triangles: whole in the middle, more and more transparent towards the sides that fade.
class FadedMesh {
  final ui.Image image;
  final Size size;
  final EdgeFades fades;
  late final ui.Vertices _vertices;
  late final ui.ImageShader _shader;

  FadedMesh(this.image, this.size, this.fades) {
    final imageSize = Size(image.width.toDouble(), image.height.toDouble());
    final source = Alignment.topCenter.inscribe(
      applyBoxFit(BoxFit.cover, imageSize, size).source,
      Offset.zero & imageSize,
    );
    final columns = _stops(fades.left, fades.right);
    final rows = _stops(fades.top, fades.bottom);
    final positions = Float32List(columns.length * rows.length * 2);
    final texture = Float32List(positions.length);
    final colors = Int32List(columns.length * rows.length);
    var i = 0;
    for (final y in rows) {
      for (final x in columns) {
        positions[i * 2] = x * size.width;
        positions[i * 2 + 1] = y * size.height;
        texture[i * 2] = source.left + x * source.width;
        texture[i * 2 + 1] = source.top + y * source.height;
        final alpha = _alpha(x, fades.left, fades.right) * _alpha(y, fades.top, fades.bottom);
        colors[i++] = Colors.white.withValues(alpha: alpha).toARGB32();
      }
    }
    final width = columns.length;
    final indices = <int>[
      for (var row = 0; row < rows.length - 1; row++)
        for (var corner = row * width; corner < row * width + width - 1; corner++) ...[
          corner,
          corner + 1,
          corner + width,
          corner + 1,
          corner + width + 1,
          corner + width,
        ],
    ];
    _vertices = ui.Vertices.raw(
      VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      colors: colors,
      indices: Uint16List.fromList(indices),
    );
    _shader = ui.ImageShader(
      image,
      TileMode.clamp,
      TileMode.clamp,
      Matrix4.identity().storage,
      filterQuality: FilterQuality.medium,
    );
  }

  /// In the corners two fades cross, which triangles only follow closely when they are small.
  static const _steps = 8;

  static List<double> _stops(double start, double end) => [
    if (start > 0)
      for (var i = 0; i < _steps; i++) start * i / _steps
    else
      0.0,
    if (start > 0) start,
    if (end > 0)
      for (var i = 0; i < _steps; i++) 1 - end + end * i / _steps,
    1.0,
  ];

  static double _alpha(double at, double start, double end) =>
      (start > 0 ? min(1.0, at / start) : 1.0) * (end > 0 ? min(1.0, (1 - at) / end) : 1.0);

  bool isFor(ui.Image image, Size size, EdgeFades fades) =>
      identical(this.image, image) && this.size == size && this.fades == fades;

  void paint(Canvas canvas, double opacity) => canvas.drawVertices(
    _vertices,
    BlendMode.modulate,
    Paint()
      ..shader = _shader
      ..color = Colors.white.withValues(alpha: opacity),
  );

  void dispose() {
    _vertices.dispose();
    _shader.dispose();
  }
}

class _FadedMeshPainter extends CustomPainter {
  final FadedMesh mesh;
  final Animation<double> opacity;
  _FadedMeshPainter(this.mesh, this.opacity) : super(repaint: opacity);

  @override
  void paint(Canvas canvas, Size size) => mesh.paint(canvas, opacity.value);

  @override
  bool shouldRepaint(_FadedMeshPainter oldDelegate) => oldDelegate.mesh != mesh;
}
