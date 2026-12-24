import 'package:material_ui/material_ui.dart';

import 'package:fladder/theme.dart';

class FlatButton extends StatefulWidget {
  final Widget? child;
  final bool autoFocus;
  final FocusNode? focusNode;
  final Function(bool value)? onFocusChange;
  final Function()? onTap;
  final Function()? onLongPress;
  final Function()? onDoubleTap;
  final Function(TapDownDetails details)? onSecondaryTapDown;
  final BorderRadius? borderRadiusGeometry;
  final Color? splashColor;
  final double elevation;
  final bool showFeedback;
  final Clip clipBehavior;
  final List<Widget> overlays;
  const FlatButton({
    this.child,
    this.onFocusChange,
    this.focusNode,
    this.autoFocus = false,
    this.onTap,
    this.onLongPress,
    this.onDoubleTap,
    this.onSecondaryTapDown,
    this.borderRadiusGeometry,
    this.splashColor,
    this.elevation = 0,
    this.showFeedback = true,
    this.clipBehavior = Clip.none,
    this.overlays = const [],
    super.key,
  });

  @override
  State<FlatButton> createState() => _FlatButtonState();
}

class _FlatButtonState extends State<FlatButton> {
  bool _hasFocus = false;
  bool _listeningHighlight = false;

  bool get _hasInteraction => widget.onTap != null || widget.onLongPress != null || widget.onDoubleTap != null;

  void _setHighlightListener(bool active) {
    if (_listeningHighlight == active) return;
    _listeningHighlight = active;
    if (active) {
      FocusManager.instance.addHighlightModeListener(_onHighlightModeChanged);
    } else {
      FocusManager.instance.removeHighlightModeListener(_onHighlightModeChanged);
    }
  }

  @override
  void dispose() {
    _setHighlightListener(false);
    super.dispose();
  }

  void _onHighlightModeChanged(FocusHighlightMode mode) {
    if (mounted && _hasFocus) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasInteraction) {
      return widget.child ?? Container();
    }
    final colors = Theme.of(context).colorScheme;
    final inkRadius = widget.borderRadiusGeometry ?? BorderRadius.circular(10);
    // Same D-pad focus style as NavigationButton: primary outline and light tint, only while navigating by keyboard or
    // D-pad, so mouse and touch look unchanged.
    final showFocus = _hasFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        // Not a SizedBox.shrink: an empty Container takes the room there is, and the button with it.
        widget.child ?? Container(),
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            clipBehavior: widget.clipBehavior,
            borderRadius: widget.borderRadiusGeometry ?? FladderTheme.defaultShape.borderRadius,
            elevation: 0,
            child: InkWell(
              autofocus: widget.autoFocus,
              focusNode: widget.focusNode,
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onFocusChange: (value) {
                _setHighlightListener(value);
                if (_hasFocus != value) {
                  setState(() => _hasFocus = value);
                }
                widget.onFocusChange?.call(value);
              },
              onDoubleTap: widget.onDoubleTap,
              onSecondaryTapDown: widget.onSecondaryTapDown,
              borderRadius: inkRadius,
              splashColor: widget.splashColor ?? colors.primary.withValues(alpha: 0.5),
              hoverColor: widget.showFeedback ? null : Colors.transparent,
              focusColor: Colors.transparent,
              splashFactory: InkSparkle.splashFactory,
            ),
          ),
        ),
        if (showFocus)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: inkRadius,
                  border: Border.all(width: 3, strokeAlign: BorderSide.strokeAlignInside, color: colors.primary),
                ),
              ),
            ),
          ),
        ...widget.overlays,
      ],
    );
  }
}
