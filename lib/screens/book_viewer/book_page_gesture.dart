import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'package:extended_image/extended_image.dart';

/// Against the page as it fits the screen, or the strip as it was.
const doubleTapZoom = 2.5;
const doubleTapZoomDuration = Duration(milliseconds: 200);
const doubleTapZoomCurve = Curves.easeOutCubic;

/// A page that moves in every direction once zoomed, and zooms in and out with a double tap.
///
/// On its own, [ExtendedImageGesture] judges each move by itself: at an edge, or with a page narrower than the screen,
/// a single pixel sideways gave the rest of the drag to the page turning. A mouse sends such pixels all the time.
class BookPageGesture extends ExtendedImageGesture {
  const BookPageGesture(super.extendedImageState, {required this.turnsWhenZoomed, required this.mouseOnly, super.key});

  /// Whether a drag from the edge of a zoomed page still turns it.
  final bool turnsWhenZoomed;

  /// Whether fingers are left to [ExtendedImageGesture].
  final bool mouseOnly;

  @override
  BookPageGestureState createState() => BookPageGestureState();
}

enum _Drag { undecided, moves, turns }

class BookPageGestureState extends ExtendedImageGestureState {
  _Drag _drag = _Drag.undecided;
  bool _isOurs = false;
  Offset _start = Offset.zero;

  /// Where the page already was when the drag began: reaching an edge on the way doesn't turn it.
  bool _atLeft = false;
  bool _atRight = false;

  late final AnimationController _zoom;
  double _from = 1;
  double _to = 1;
  Offset _focus = Offset.zero;

  @override
  void initState() {
    super.initState();
    _zoom = AnimationController(vsync: this, duration: doubleTapZoomDuration)..addListener(_onZoom);
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void toggleZoom() {
    final scale = gestureDetails?.totalScale;
    final focus = pointerDownPosition;
    if (scale == null || focus == null) {
      return;
    }
    handleScaleStart(ScaleStartDetails(focalPoint: focus));
    _from = scale;
    _to = scale > 1.01 ? 1 : doubleTapZoom;
    _focus = focus;
    _zoom.forward(from: 0);
  }

  void _onZoom() {
    if (_zoom.isCompleted && _to == 1) {
      // Exactly 1: a hair above, a swipe would move the page instead of turning it.
      gestureDetails = GestureDetails(offset: Offset.zero, totalScale: 1);
      return;
    }
    final scale = _from + (_to - _from) * doubleTapZoomCurve.transform(_zoom.value);
    super.handleScaleUpdate(ScaleUpdateDetails(focalPoint: _focus, scale: scale / _from));
  }

  @override
  void handleScaleStart(ScaleStartDetails details) {
    _zoom.stop();
    final page = gestureDetails;
    _isOurs = !(widget as BookPageGesture).mouseOnly || details.kind == PointerDeviceKind.mouse;
    _drag = _Drag.undecided;
    _start = details.focalPoint;
    _atLeft = page != null && (page.boundary.left || !page.computeHorizontalBoundary);
    _atRight = page != null && (page.boundary.right || !page.computeHorizontalBoundary);
    super.handleScaleStart(details);
  }

  @override
  void handleScaleUpdate(ScaleUpdateDetails details) {
    if (!_isOurs || details.pointerCount != 1 || details.scale != 1 || (gestureDetails?.totalScale ?? 1) <= 1) {
      super.handleScaleUpdate(details);
      return;
    }
    final travel = details.focalPoint - _start;
    var delta = details.focalPointDelta.dx;
    if (_drag == _Drag.undecided && travel.distance >= kTouchSlop) {
      final turns =
          (widget as BookPageGesture).turnsWhenZoomed &&
          travel.dx.abs() > 2 * travel.dy.abs() &&
          (travel.dx > 0 ? _atLeft : _atRight);
      _drag = turns ? _Drag.turns : _Drag.moves;
      delta = travel.dx;
    }
    if (_drag == _Drag.turns && delta == 0) {
      return;
    }
    super.handleScaleUpdate(
      ScaleUpdateDetails(
        focalPoint: details.focalPoint,
        localFocalPoint: details.localFocalPoint,
        // What the page turning is decided on, and moved by; the page itself follows [focalPoint].
        focalPointDelta: _drag == _Drag.turns ? Offset(delta, 0) : Offset.zero,
        pointerCount: 1,
        sourceTimeStamp: details.sourceTimeStamp,
      ),
    );
  }
}

/// Taps that nothing else waits for or gets: where they turn the page. Positions are on the screen: a page that still
/// slides is not where it will be.
class BookQuickTaps extends StatelessWidget {
  const BookQuickTaps({required this.isQuick, required this.onTap, required this.child, super.key});

  /// The other taps are left to [child].
  final bool Function(Offset position) isQuick;
  final ValueChanged<Offset> onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.translucent,
    gestures: {
      _QuickTapRecognizer: GestureRecognizerFactoryWithHandlers<_QuickTapRecognizer>(
        _QuickTapRecognizer.new,
        (recognizer) => recognizer
          ..isQuick = isQuick
          ..onTapUp = (details) => onTap(details.globalPosition),
      ),
    },
    child: child,
  );
}

/// Wins as soon as the finger is up, without the wait of a double tap: quick taps each turn a page.
class _QuickTapRecognizer extends TapGestureRecognizer {
  bool Function(Offset position)? isQuick;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      (isQuick?.call(event.position) ?? false) && super.isPointerAllowed(event);

  @override
  void handlePrimaryPointer(PointerEvent event) {
    super.handlePrimaryPointer(event);
    if (event is PointerUpEvent) {
      resolve(GestureDisposition.accepted);
    }
  }
}
