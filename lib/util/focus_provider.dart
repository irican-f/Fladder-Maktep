import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:fladder/screens/shared/flat_button.dart';
import 'package:fladder/theme.dart';
import 'package:fladder/widgets/navigation_scaffold/components/navigation_body.dart';

final acceptKeys = {
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.accept,
  LogicalKeyboardKey.select,
  LogicalKeyboardKey.gameButtonA,
  LogicalKeyboardKey.space,
};

class FocusProvider extends InheritedWidget {
  final bool hasFocus;
  final bool autoFocus;

  const FocusProvider({
    super.key,
    this.hasFocus = false,
    this.autoFocus = false,
    required super.child,
  });

  static bool of(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<FocusProvider>();
    return widget?.hasFocus ?? false;
  }

  static bool canAutoFocus(BuildContext context) => TickerMode.valuesOf(context).enabled && (ModalRoute.isCurrentOf(context) ?? true);

  static bool autoFocusOf(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<FocusProvider>();
    return widget?.autoFocus ?? false;
  }

  @override
  bool updateShouldNotify(FocusProvider oldWidget) {
    return oldWidget.hasFocus != hasFocus;
  }
}

class FocusButton extends StatefulWidget {
  final Widget? child;
  final bool autoFocus;
  final FocusNode? focusNode;
  final List<Widget> focusedOverlays;
  final List<Widget> Function(BuildContext context)? focusedOverlaysBuilder;
  final List<Widget> overlays;
  final Function(bool value)? onHover;
  final Function()? onTap;
  final Function()? onLongPress;
  final Function(TapDownDetails)? onSecondaryTapDown;
  final bool darkOverlay;
  final bool visualizeFocus;
  final bool forceFocusOutline;
  final bool clip;
  final Function(bool focus)? onFocusChanged;
  final BorderRadiusGeometry? borderRadius;
  final KeyEventResult Function(FocusNode node, KeyEvent event)? onKeyEvent;

  const FocusButton({
    this.child,
    this.autoFocus = false,
    this.focusNode,
    this.focusedOverlays = const [],
    this.focusedOverlaysBuilder,
    this.overlays = const [],
    this.onHover,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTapDown,
    this.darkOverlay = true,
    this.visualizeFocus = true,
    this.forceFocusOutline = false,
    this.clip = true,
    this.onFocusChanged,
    this.borderRadius,
    this.onKeyEvent,
    super.key,
  });

  @override
  State<FocusButton> createState() => FocusButtonState();
}

class FocusButtonState extends State<FocusButton> with TickerProviderStateMixin {
  late FocusNode focusNode = widget.focusNode ?? FocusNode();
  ValueNotifier<bool> onHover = ValueNotifier(false);

  /// Focused or hovered at least once: until then there is nothing to show, nor to fade out.
  final ValueNotifier<bool> _highlightMounted = ValueNotifier(false);

  /// Kept from one hover to the next, so that entering and leaving only repaint.
  late final AnimationController _overlaysFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final AnimationController _outlineFade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  Timer? _longPressTimer;
  bool _longPressTriggered = false;
  bool _keyDownActive = false;

  static const Duration _kLongPressTimeout = Duration(milliseconds: 500);

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (!node.hasFocus) return KeyEventResult.ignored;

    if (widget.onKeyEvent != null) {
      final result = widget.onKeyEvent!(node, event);
      if (result == KeyEventResult.handled) return result;
    }

    if (acceptKeys.contains(event.logicalKey)) {
      if (event is KeyDownEvent) {
        if (_keyDownActive) return KeyEventResult.ignored;
        _keyDownActive = true;
        _startLongPressTimer();
      } else if (event is KeyUpEvent) {
        if (!_keyDownActive) return KeyEventResult.ignored;
        if (_longPressTriggered) {
          _resetKeyState();

          return KeyEventResult.ignored;
        }
        _cancelLongPressTimer();
        _keyDownActive = false;
        widget.onTap?.call();
      }
    }
    return KeyEventResult.ignored;
  }

  void _startLongPressTimer() {
    _longPressTriggered = false;
    _longPressTimer?.cancel();
    _longPressTimer = Timer(_kLongPressTimeout, () {
      _longPressTriggered = true;
      widget.onLongPress?.call();
      _resetKeyState();
    });
  }

  void _cancelLongPressTimer() {
    _longPressTimer?.cancel();
    _longPressTimer = null;
  }

  void _resetKeyState() {
    _cancelLongPressTimer();
    _keyDownActive = false;
    _longPressTriggered = false;
  }

  void _updateHighlight() {
    if (widget.forceFocusOutline || onHover.value) {
      _highlightMounted.value = true;
      _overlaysFade.forward();
      _outlineFade.value = 1;
    } else if (_highlightMounted.value) {
      _overlaysFade.reverse();
      _outlineFade.reverse();
    }
  }

  @override
  void didUpdateWidget(FocusButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.forceFocusOutline != widget.forceFocusOutline) _updateHighlight();
  }

  @override
  void dispose() {
    _resetKeyState();
    if (_highlightMounted.value) {
      _overlaysFade.dispose();
      _outlineFade.dispose();
    }
    _highlightMounted.dispose();
    onHover.dispose();
    if (lastMainFocus == focusNode) {
      lastMainFocus = null;
    }
    if (widget.focusNode == null) {
      focusNode.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    onHover.addListener(_updateHighlight);
    _updateHighlight();

    if (widget.autoFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.autoFocus && !focusNode.hasFocus && FocusProvider.canAutoFocus(context)) {
          focusNode.requestFocus();
        }
      });
    }
  }

  Widget _buildHighlight(BuildContext context, bool hasFocusedOverlays, BorderRadiusGeometry borderRadius) {
    final colorScheme = Theme.of(context).colorScheme;
    BoxDecoration outline({required bool focused}) => BoxDecoration(
          borderRadius: borderRadius,
          color: widget.darkOverlay ? colorScheme.primaryFixedDim.withValues(alpha: focused ? 0.10 : 0.0) : null,
          border: Border.all(
            width: focused ? 3.5 : 2,
            color: colorScheme.primary.withValues(alpha: focused ? 1 : 0.0),
          ),
        );
    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasFocusedOverlays)
          ValueListenableBuilder<bool>(
            valueListenable: onHover,
            builder: (context, hovered, child) =>
                IgnorePointer(ignoring: !hovered && !widget.forceFocusOutline, child: child),
            child: FadeTransition(
              opacity: _overlaysFade,
              child: Stack(
                children: [
                  ...widget.focusedOverlays,
                  ...?widget.focusedOverlaysBuilder?.call(context),
                ],
              ),
            ),
          ),
        if (widget.visualizeFocus)
          IgnorePointer(
            child: DecoratedBoxTransition(
              decoration: _outlineFade.drive(
                DecorationTween(
                  begin: outline(focused: false),
                  end: outline(focused: true),
                ).chain(CurveTween(curve: Curves.easeInOut)),
              ),
              child: const SizedBox.expand(),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null && widget.onLongPress == null && widget.onSecondaryTapDown == null) {
      return widget.child ?? const SizedBox.shrink();
    }
    final hasFocusedOverlays = widget.focusedOverlays.isNotEmpty || widget.focusedOverlaysBuilder != null;
    final borderRadius = widget.borderRadius ?? FladderTheme.smallShape.borderRadius;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (event) => onHover.value = true,
      onExit: (event) {
        onHover.value = false;
        if (widget.onHover != null) {
          widget.onHover?.call(false);
        }
      },
      onHover: widget.onHover != null ? (event) => widget.onHover?.call(true) : null,
      child: Focus(
        focusNode: focusNode,
        autofocus: widget.autoFocus && FocusProvider.canAutoFocus(context),
        canRequestFocus: widget.onTap != null || widget.onLongPress != null || widget.onSecondaryTapDown != null,
        skipTraversal: widget.onTap == null && widget.onLongPress == null && widget.onSecondaryTapDown != null,
        onFocusChange: (value) {
          widget.onFocusChanged?.call(value);
          if (value) {
            lastMainFocus = focusNode;
          }
          onHover.value = value;
        },
        onKeyEvent: _handleKey,
        child: ExcludeFocus(
          child: () {
            final content = Stack(
              fit: StackFit.passthrough,
              children: [
                FlatButton(
                  onTap: widget.onTap,
                  onSecondaryTapDown: widget.onSecondaryTapDown,
                  onLongPress: widget.onLongPress,
                  overlays: widget.overlays,
                  child: widget.child,
                ),
                if (widget.visualizeFocus || hasFocusedOverlays)
                  Positioned.fill(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _highlightMounted,
                      builder: (context, mounted, _) => mounted
                          ? _buildHighlight(context, hasFocusedOverlays, borderRadius)
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            );
            return widget.clip ? ClipRRect(borderRadius: borderRadius, child: content) : content;
          }(),
        ),
      ),
    );
  }
}
