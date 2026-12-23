import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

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

class FocusButtonState extends State<FocusButton> {
  late FocusNode focusNode = widget.focusNode ?? FocusNode();
  ValueNotifier<bool> onHover = ValueNotifier(false);
  bool _overlaysMounted = false;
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

  @override
  void dispose() {
    _resetKeyState();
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

    if (widget.autoFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.autoFocus && !focusNode.hasFocus && FocusProvider.canAutoFocus(context)) {
          focusNode.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null && widget.onLongPress == null && widget.onSecondaryTapDown == null) {
      return widget.child ?? const SizedBox.shrink();
    }
    final hasStaticOverlays = widget.focusedOverlays.isNotEmpty;
    final hasBuilderOverlays = widget.focusedOverlaysBuilder != null;
    final hasAnyFocusedOverlays = hasStaticOverlays || hasBuilderOverlays;
    final Widget interactiveContent = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onSecondaryTapDown: widget.onSecondaryTapDown,
      child: widget.overlays.isEmpty
          ? (widget.child ?? const SizedBox.shrink())
          : Stack(
              fit: StackFit.passthrough,
              children: [
                if (widget.child != null) widget.child!,
                ...widget.overlays,
              ],
            ),
    );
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
                interactiveContent,
                if (widget.visualizeFocus || hasAnyFocusedOverlays)
                  Positioned.fill(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: onHover,
                      child: hasStaticOverlays && !hasBuilderOverlays
                          ? Stack(fit: StackFit.expand, children: widget.focusedOverlays)
                          : null,
                      builder: (context, value, staticOverlaysChild) {
                        final hasFocus = widget.forceFocusOutline || value;
                        if (hasFocus && hasBuilderOverlays) {
                          _overlaysMounted = true;
                        }
                        if (!hasFocus && staticOverlaysChild == null && !_overlaysMounted) {
                          return const SizedBox.shrink();
                        }
                        Widget? borderOverlay;
                        if (hasFocus && widget.visualizeFocus) {
                          final borderRadius = widget.borderRadius ?? FladderTheme.smallShape.borderRadius;
                          final colorScheme = Theme.of(context).colorScheme;
                          borderOverlay = IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: borderRadius,
                                color: widget.darkOverlay
                                    ? colorScheme.primaryFixedDim.withValues(alpha: 0.10)
                                    : null,
                                border: Border.all(width: 3.5, color: colorScheme.primary),
                              ),
                            ),
                          );
                        }
                        if (staticOverlaysChild != null) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              ?borderOverlay,
                              Offstage(
                                offstage: !hasFocus,
                                child: staticOverlaysChild,
                              ),
                            ],
                          );
                        }
                        if (!hasBuilderOverlays || !_overlaysMounted) {
                          return borderOverlay ?? const SizedBox.shrink();
                        }
                        final built = widget.focusedOverlaysBuilder!(context);
                        if (built.isEmpty) {
                          return borderOverlay ?? const SizedBox.shrink();
                        }
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            ?borderOverlay,
                            Offstage(
                              offstage: !hasFocus,
                              child: Stack(fit: StackFit.expand, children: built),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
            );
            return widget.clip
                ? ClipRRect(
                    borderRadius: widget.borderRadius ?? FladderTheme.smallShape.borderRadius,
                    child: content,
                  )
                : content;
          }(),
        ),
      ),
    );
  }
}
