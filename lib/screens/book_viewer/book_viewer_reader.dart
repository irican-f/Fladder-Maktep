import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'package:extended_image/extended_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/books/book_page.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/screens/book_viewer/book_viewer_edge_page.dart';

class BookViewerReader extends ConsumerWidget {
  final int index;
  final List<BookPage> pages;
  final BookViewerSettingsModel bookViewSettings;
  final Function() previousPage;
  final Function() nextPage;
  final BookViewController viewController;
  final double lastScale;
  final Function(double value) newScale;
  const BookViewerReader({
    required this.index,
    required this.pages,
    required this.bookViewSettings,
    required this.previousPage,
    required this.nextPage,
    required this.viewController,
    required this.lastScale,
    required this.newScale,
    super.key,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    double? initScale({
      required Size imageSize,
      required Size size,
      double? initialScale,
    }) {
      final double n1 = imageSize.height / imageSize.width;
      final double n2 = size.height / size.width;
      if (n1 > n2) {
        final FittedSizes fittedSizes = applyBoxFit(BoxFit.cover, imageSize, size);
        //final Size sourceSize = fittedSizes.source;
        final Size destinationSize = fittedSizes.destination;
        return size.width / destinationSize.width;
      } else if (n1 / n2 < 1 / 4) {
        final FittedSizes fittedSizes = applyBoxFit(BoxFit.cover, imageSize, size);
        //final Size sourceSize = fittedSizes.source;
        final Size destinationSize = fittedSizes.destination;
        return size.height / destinationSize.height;
      }

      return initialScale;
    }

    final page = pages[index - 1];
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: (tapDetails) {
        double screenWidth = MediaQuery.of(context).size.width;
        double tapPosition = tapDetails.globalPosition.dx;
        double tapPercentage = tapPosition / screenWidth;
        if (tapPercentage < 0.22) {
          bookViewSettings.readDirection == ReadDirection.leftToRight ? previousPage() : nextPage();
        } else if (tapPercentage < 0.88) {
          viewController.toggleControls();
        } else {
          bookViewSettings.readDirection == ReadDirection.leftToRight ? nextPage() : previousPage();
        }
      },
      child: _PageState(
        page: page,
        number: index,
        builder: () => ExtendedImage(
          extendedImageGestureKey: GlobalObjectKey<ExtendedImageGestureState>(page),
          fit: BoxFit.contain,
          loadStateChanged: (state) =>
              state.extendedImageLoadState == LoadState.failed ? BookPageError(page: index) : null,
          mode: ExtendedImageMode.gesture,
          initGestureConfigHandler: (state) {
            double? initialScale = !bookViewSettings.keepPageZoom
                ? switch (bookViewSettings.initZoomState) {
                    InitZoomState.contained => 1.0,
                    InitZoomState.covered => 1.75,
                  }
                : lastScale;

          if (state.extendedImageInfo != null) {
            initialScale = initScale(
                size: MediaQuery.sizeOf(context),
                initialScale: initialScale,
                imageSize: Size(
                    state.extendedImageInfo!.image.width.toDouble(), state.extendedImageInfo!.image.height.toDouble()));
          }

            return GestureConfig(
              inertialSpeed: 300,
              inPageView: true,
              initialScale: initialScale!,
              initialAlignment: bookViewSettings.initZoomState == InitZoomState.contained && initialScale == 1.0
                  ? InitialAlignment.center
                  : switch (bookViewSettings.readDirection) {
                      ReadDirection.rightToLeft => InitialAlignment.topRight,
                      ReadDirection.leftToRight => InitialAlignment.topLeft,
                    },
              reverseMousePointerScrollDirection: true,
              maxScale: math.max(initialScale, 5.0),
              minScale: math.min(initialScale, 1),
              animationMaxScale: math.max(initialScale, 5.0),
              gestureDetailsIsChanged: (details) {
                if (bookViewSettings.keepPageZoom) {
                  if (lastScale != (details?.totalScale ?? initialScale)) {
                    newScale(details?.totalScale ?? 1.0);
                  }
                }
              },
              cacheGesture: bookViewSettings.cachePageZoom,
              hitTestBehavior: HitTestBehavior.translucent,
            );
          },
          image: page.image(MediaQuery.sizeOf(context) * MediaQuery.devicePixelRatioOf(context)),
        ),
      ),
    );
  }
}

/// Leaves one finger to the page turning while the image is not zoomed. The image hears each move first: in a very fast
/// swipe, one move is enough for both, and the image kept it for nothing.
class _SwipeFirst extends StatelessWidget {
  const _SwipeFirst({required this.image, required this.child});

  final GlobalKey<ExtendedImageGestureState> image;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      gestureSettings: _ZoomedOnly(
        touchSlop: MediaQuery.gestureSettingsOf(context).touchSlop,
        isZoomed: () => (image.currentState?.gestureDetails?.totalScale ?? 1) > 1,
      ),
    ),
    child: child,
  );
}

/// Read at each move, so that zooming needs no rebuild. Two fingers don't depend on it.
class _ZoomedOnly extends DeviceGestureSettings {
  const _ZoomedOnly({required super.touchSlop, required this.isZoomed});

  final ValueGetter<bool> isZoomed;

  @override
  double? get panSlop => isZoomed() ? super.panSlop : double.infinity;
}

/// A page still on the server, then as it came.
class _PageState extends StatelessWidget {
  const _PageState({required this.page, required this.number, required this.builder});

  final BookPage page;
  final int number;
  final Widget Function() builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([page.changes]),
    builder: (context, _) => page.arrival == PageArrival.there
        ? _SwipeFirst(
            image: GlobalObjectKey<ExtendedImageGestureState>(page),
            child: _DamagedPage(page: page, number: number, builder: builder),
          )
        : Center(
            child: AspectRatio(
              aspectRatio: page.width / page.height,
              child: page.arrival == PageArrival.failed
                  ? BookPageError(page: number, onRetry: page.retry)
                  : const BookPageAwaited(),
            ),
          ),
  );
}

/// What is said in place of, or over, a page whose file is damaged.
class _DamagedPage extends StatelessWidget {
  const _DamagedPage({required this.page, required this.number, required this.builder});

  final BookPage page;
  final int number;
  final Widget Function() builder;

  @override
  Widget build(BuildContext context) => switch (page.damage) {
    PageDamage.none => builder(),
    PageDamage.incomplete => Stack(fit: StackFit.expand, children: [builder(), const BookPageIncomplete()]),
    PageDamage.unreadable => Center(
      child: AspectRatio(
        aspectRatio: page.width / page.height,
        child: BookPageError(page: number),
      ),
    ),
  };
}
