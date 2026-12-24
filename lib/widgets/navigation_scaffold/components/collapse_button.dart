import 'package:material_ui/material_ui.dart';

class CollapseButton extends StatefulWidget {
  final Widget? label;
  final Widget icon;
  final bool keepVisible;
  final Function() onPressed;
  const CollapseButton({
    required this.label,
    required this.icon,
    this.keepVisible = false,
    required this.onPressed,
    super.key,
  });

  @override
  State<CollapseButton> createState() => _CollapseButtonState();
}

class _CollapseButtonState extends State<CollapseButton> {
  bool hovering = false;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: InkWell(
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        hoverColor: Colors.transparent,
        onTap: widget.onPressed,
        onHover: (value) {
          setState(() {
            hovering = value;
          });
        },
        onFocusChange: (value) {
          setState(() {
            hovering = value;
          });
        },
        // In the icon's colour: on the web an Opacity costs a layer as large as the screen, on every frame.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: hovering ? 1 : 0.5),
          duration: const Duration(milliseconds: 200),
          builder: (context, opacity, child) => IconTheme.merge(
            data: IconThemeData(opacity: opacity),
            child: child!,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.label != null) widget.label!,
              if (widget.keepVisible)
                widget.icon
              else
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: hovering ? 1.0 : 0.0,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 200),
                    offset: hovering ? Offset.zero : const Offset(-1, 0),
                    child: widget.icon,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
