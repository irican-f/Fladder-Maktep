import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/focus_helper.dart';

class InputDetector extends StatefulWidget {
  final bool isDesktop;
  final bool htpcMode;
  final Widget Function(InputDevice input) child;

  const InputDetector({
    super.key,
    required this.isDesktop,
    required this.htpcMode,
    required this.child,
  });

  @override
  State<InputDetector> createState() => _InputDetectorState();
}

class _InputDetectorState extends State<InputDetector> {
  late InputDevice _currentInput = widget.htpcMode
      ? InputDevice.dPad
      : (widget.isDesktop || kIsWeb)
          ? InputDevice.pointer
          : InputDevice.touch;

  @override
  void initState() {
    super.initState();
    _startListeningToKeyboard();
  }

  void _startListeningToKeyboard() {
    ServicesBinding.instance.keyboard.addHandler(_handleKeyPress);
  }

  @override
  void dispose() {
    ServicesBinding.instance.keyboard.removeHandler(_handleKeyPress);
    super.dispose();
  }

  bool _handleKeyPress(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (isEditableTextFocused() &&
          (event.logicalKey == LogicalKeyboardKey.arrowUp ||
              event.logicalKey == LogicalKeyboardKey.arrowDown ||
              event.logicalKey == LogicalKeyboardKey.arrowLeft ||
              event.logicalKey == LogicalKeyboardKey.arrowRight)) {
        return false;
      }

      if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
          event.logicalKey == LogicalKeyboardKey.arrowDown ||
          event.logicalKey == LogicalKeyboardKey.arrowLeft ||
          event.logicalKey == LogicalKeyboardKey.arrowRight ||
          event.logicalKey == LogicalKeyboardKey.select) {
        _updateInputDevice(InputDevice.dPad);
      }
    }
    return false;
  }

  /// The presses that began with the arrows in use, and what had the focus then.
  final Map<int, FocusNode?> _pressesFromDPad = {};

  void _handlePointerDown(PointerDownEvent event) {
    if (_currentInput == InputDevice.dPad) {
      _pressesFromDPad[event.pointer] = FocusManager.instance.primaryFocus;
    } else {
      _updateFromPointer(event);
    }
  }

  /// Only once released: what is pressed can be built otherwise for a pointer, and a drag would stop halfway.
  void _handlePointerEnd(PointerEvent event) {
    if (!_pressesFromDPad.containsKey(event.pointer)) {
      return;
    }
    final focused = _pressesFromDPad.remove(event.pointer);
    // Not what the press itself gave the focus to.
    _updateFromPointer(event, unfocus: focused == FocusManager.instance.primaryFocus);
  }

  void _updateFromPointer(PointerEvent event, {bool unfocus = true}) {
    if (event.kind == PointerDeviceKind.touch) {
      _updateInputDevice(InputDevice.touch, unfocus: unfocus);
    } else if (event.kind == PointerDeviceKind.mouse) {
      _updateInputDevice(InputDevice.pointer, unfocus: unfocus);
    }
  }

  void _updateInputDevice(InputDevice device, {bool unfocus = true}) {
    if (_currentInput != device) {
      if (unfocus && device != InputDevice.dPad) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
      setState(() {
        _currentInput = device;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _handlePointerDown,
      onPointerUp: _handlePointerEnd,
      onPointerCancel: _handlePointerEnd,
      behavior: HitTestBehavior.translucent,
      child: _IgnoreHover(
        ignoring: _currentInput == InputDevice.dPad,
        child: Builder(
          builder: (context) => widget.child(_currentInput),
        ),
      ),
    );
  }
}

class _HeldBack extends BoxHitTestEntry {
  _HeldBack(super.target, super.localPosition);
}

/// With the arrows in use, a mouse left over the page must not highlight what scrolls under it. Unlike a plain
/// [IgnorePointer], a press or the wheel still gets through: the first click was lost. So does a mouse that moves, but
/// only to a [Listener.onPointerHover], for a page that shows its controls then.
class _IgnoreHover extends IgnorePointer {
  const _IgnoreHover({required super.ignoring, super.child});

  @override
  RenderIgnorePointer createRenderObject(BuildContext context) => _RenderIgnoreHover(ignoring: ignoring);
}

class _RenderIgnoreHover extends RenderIgnorePointer {
  _RenderIgnoreHover({required super.ignoring});

  /// What each press began on gets all of it, as in [GestureBinding].
  final Map<int, HitTestResult> _pressed = {};

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (ignoring) {
      // Nothing tells yet a hover from a press: [handleEvent] does.
      result.add(_HeldBack(this, position));
      return false;
    }
    return super.hitTest(result, position: position);
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (entry is! _HeldBack) {
      return;
    }
    final HitTestResult? under;
    if (event is PointerDownEvent || event is PointerPanZoomStartEvent) {
      under = _pressed[event.pointer] = _hitUnder(event, entry);
    } else if (event is PointerSignalEvent) {
      under = _hitUnder(event, entry);
    } else if (event is PointerUpEvent || event is PointerCancelEvent || event is PointerPanZoomEndEvent) {
      under = _pressed.remove(event.pointer);
    } else {
      under = _pressed[event.pointer];
    }
    if (event is PointerHoverEvent) {
      if (event.delta != Offset.zero) {
        for (final hit in _hitUnder(event, entry).path) {
          if (hit.target is RenderPointerListener) {
            hit.target.handleEvent(event.transformed(hit.transform), hit);
          }
        }
      }
      return;
    }
    for (final HitTestEntry hit in under?.path ?? const []) {
      hit.target.handleEvent(event.transformed(hit.transform), hit);
    }
  }

  HitTestResult _hitUnder(PointerEvent event, BoxHitTestEntry entry) {
    final result = BoxHitTestResult();
    result.addWithRawTransform(
      transform: entry.transform,
      position: event.position,
      hitTest: (result, position) => child?.hitTest(result, position: position) ?? false,
    );
    return result;
  }
}
