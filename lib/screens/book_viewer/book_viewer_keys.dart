import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_controls.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/focus_helper.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/widgets/shared/back_intent_dpad.dart';

/// Keyboard and remote. While nothing inside is focused the keys read the book; once the controls are focused, the
/// arrows move between them.
class BookViewerKeys extends StatefulWidget {
  const BookViewerKeys({required this.viewController, required this.mode, required this.child, super.key});

  final BookViewController viewController;
  final BookReadingMode mode;
  final Widget child;

  @override
  State<BookViewerKeys> createState() => _BookViewerKeysState();
}

class _BookViewerKeysState extends State<BookViewerKeys> {
  final FocusNode _node = FocusNode(debugLabel: 'book reader');

  BookViewController get _view => widget.viewController;

  @override
  void initState() {
    super.initState();
    _view.visibilityChanged.addListener(_onVisibility);
  }

  @override
  void dispose() {
    _view.visibilityChanged.removeListener(_onVisibility);
    _node.dispose();
    super.dispose();
  }

  void _onVisibility() {
    if (!_view.controlsVisible && _view.controlsFocus.hasFocus) {
      _node.requestFocus();
    }
  }

  void _focusControls() {
    _view.toggleControls(value: true);
    // Hidden controls can't take the focus before they are rebuilt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _view.settingsFocus.requestFocus();
      }
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || isEditableTextFocused()) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final remote = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;

    if (backKeys.contains(key)) {
      if (event is KeyDownEvent) {
        Navigator.of(context).maybePop();
      }
      return KeyEventResult.handled;
    }
    if (remote && _view.controlsFocus.hasFocus) {
      return KeyEventResult.ignored;
    }
    if (acceptKeys.contains(key)) {
      // A focused button takes its own key.
      if (!node.hasPrimaryFocus) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) {
        remote ? _focusControls() : _view.toggleControls();
      }
      return KeyEventResult.handled;
    }

    final forward = widget.mode.direction == ReadDirection.leftToRight ? 1 : -1;
    final vertical = widget.mode == BookReadingMode.vertical;
    switch (key) {
      case LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.keyD:
        _read(() => _view.turn?.call(forward));
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.keyA:
        _read(() => _view.turn?.call(-forward));
      case LogicalKeyboardKey.pageDown:
        _read(() => _view.turn?.call(1));
      case LogicalKeyboardKey.pageUp:
        _read(() => _view.turn?.call(-1));
      case LogicalKeyboardKey.arrowDown when vertical:
        _read(() => _view.scroll?.call(1));
      case LogicalKeyboardKey.arrowUp when vertical:
        _read(() => _view.scroll?.call(-1));
      case LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowUp:
        if (_view.controlsVisible && event is KeyDownEvent) {
          _focusControls();
        }
      case LogicalKeyboardKey.add || LogicalKeyboardKey.equal || LogicalKeyboardKey.numpadAdd when vertical:
        _view.zoom?.call(1.2);
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract when vertical:
        _view.zoom?.call(1 / 1.2);
      case LogicalKeyboardKey.keyF:
        if (event is KeyDownEvent) {
          _view.toggleControls();
        }
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// On a TV nothing else hides the controls.
  void _read(VoidCallback move) {
    if (AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad && _view.controlsVisible && !_view.atEdge) {
      _view.toggleControls(value: false);
    }
    move();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    autofocus: true,
    skipTraversal: true,
    onKeyEvent: _onKey,
    onFocusChange: (focused) {
      if (!focused && (ModalRoute.of(context)?.isCurrent ?? true)) {
        _node.requestFocus();
      }
    },
    child: widget.child,
  );
}
