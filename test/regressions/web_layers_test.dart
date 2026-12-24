import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/shaders/fade_edges.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/widgets/navigation_scaffold/components/collapse_button.dart';
import 'package:fladder/widgets/shared/faded_backdrop.dart';
import 'package:fladder/widgets/shared/selectable_icon_button.dart';

import 'support/dashboard_app.dart';
import 'support/harness.dart';

/// On the web every OpacityLayer, even around an icon, is drawn on a surface as large as the screen, at each frame.
/// At 255 it draws nothing by itself.
Iterable<OpacityLayer> _opacityLayers(WidgetTester tester) =>
    _layers<OpacityLayer>(tester).where((layer) => layer.alpha != 255);

List<T> _layers<T extends Layer>(WidgetTester tester) {
  final found = <T>[];
  void visit(Layer? layer) {
    if (layer is T) found.add(layer);
    if (layer is! ContainerLayer) return;
    for (var child = layer.firstChild; child != null; child = child.nextSibling) {
      visit(child);
    }
  }

  // ignore: invalid_use_of_protected_member
  visit(tester.binding.renderViews.single.layer);
  return found;
}

void main() {
  setUpBench();

  testWidgets('the icons shown on every page are transparent without a layer', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Material(
            child: Column(
              children: [
                CollapseButton(
                  label: null,
                  keepVisible: true,
                  icon: const Icon(IconsaxPlusLinear.menu, color: Colors.white),
                  onPressed: () {},
                ),
                SelectableIconButton(
                  onPressed: () {},
                  icon: IconsaxPlusLinear.heart,
                  selectedIcon: IconsaxPlusBold.heart,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_opacityLayers(tester), isEmpty);
    double alphaOf(IconData icon) => tester
        .widget<RichText>(find.descendant(of: find.byIcon(icon), matching: find.byType(RichText)))
        .text
        .style!
        .color!
        .a;
    expect(alphaOf(IconsaxPlusLinear.menu), closeTo(0.5, 0.01));
    expect(alphaOf(IconsaxPlusLinear.heart), closeTo(0.65, 0.01));
  });

  testWidgets('the posters of the Accueil have no layer of their own', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(dashboardApp(await SharedPreferences.getInstance(), inputDevice: InputDevice.dPad));
    await tester.pump(const Duration(seconds: 2));
    expect(_opacityLayers(tester), isEmpty);
    // One inside a poster cuts its drawing in pieces, each clipped apart.
    expect(_layers<ClipRRectLayer>(tester), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the backdrop drawn as a mesh looks like FadeEdges', (tester) async {
    await tester.runAsync(() async {
      // Colours that change everywhere, wider than the box so that cover crops it.
      const width = 640;
      const height = 240;
      final pixels = Uint8List(width * height * 4);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          pixels.setAll((y * width + x) * 4, [x * 255 ~/ width, y * 255 ~/ height, 128, 255]);
        }
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(pixels);
      final codec = await ui.ImageDescriptor.raw(
        buffer,
        width: width,
        height: height,
        pixelFormat: ui.PixelFormat.rgba8888,
      ).instantiateCodec();
      final image = (await codec.getNextFrame()).image;

      const size = Size(400, 300);
      final key = GlobalKey();
      Future<Uint8List> shoot(Widget child, Color behind) async {
        await tester.pumpWidget(
          Center(
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: behind,
                child: SizedBox.fromSize(size: size, child: child),
              ),
            ),
          ),
        );
        final shot = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        return (await shot.toByteData())!.buffer.asUint8List();
      }

      for (final behind in [Colors.black, Colors.white]) {
        for (final fades in <EdgeFades>[
          (left: 0.05, top: 0.1, right: 0, bottom: 0.2),
          (left: 0, top: 0, right: 0.05, bottom: 0.2),
        ]) {
          final layered = await shoot(
            FadeEdges(
              leftFade: fades.left,
              topFade: fades.top,
              rightFade: fades.right,
              bottomFade: fades.bottom,
              child: RawImage(
                image: image,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                filterQuality: FilterQuality.medium,
              ),
            ),
            behind,
          );
          final mesh = FadedMesh(image, size, fades);
          final drawn = await shoot(CustomPaint(painter: _MeshPainter(mesh)), behind);
          var different = 0;
          for (var i = 0; i < layered.length; i++) {
            if ((layered[i] - drawn[i]).abs() > 3) different++;
          }
          // The software renderer of the tests misses a few pixels between two triangles.
          expect(different / layered.length, lessThan(0.001), reason: '$fades');
          mesh.dispose();
        }
      }
    });
  });
}

class _MeshPainter extends CustomPainter {
  _MeshPainter(this.mesh);

  final FadedMesh mesh;

  @override
  void paint(Canvas canvas, Size size) => mesh.paint(canvas, 1);

  @override
  bool shouldRepaint(_MeshPainter oldDelegate) => true;
}
