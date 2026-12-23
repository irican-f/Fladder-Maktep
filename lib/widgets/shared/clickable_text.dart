import 'package:material_ui/material_ui.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';

class ClickableText extends StatelessWidget {
  final String text;
  final double opacity;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextStyle? style;
  final VoidCallback? onTap;

  const ClickableText({
    required this.text,
    this.style,
    this.maxLines,
    this.overflow = TextOverflow.ellipsis,
    this.opacity = 1.0,
    this.onTap,
    super.key,
  });

  Widget _buildPlainText(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface.withValues(alpha: opacity);
    return Text(
      text,
      maxLines: maxLines,
      overflow: overflow,
      style: style?.copyWith(color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (onTap == null || AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
      return _buildPlainText(context);
    }
    return _HoverableClickableText(
      text: text,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      opacity: opacity,
      onTap: onTap!,
    );
  }
}

class _HoverableClickableText extends StatefulWidget {
  const _HoverableClickableText({
    required this.text,
    required this.onTap,
    this.style,
    this.maxLines,
    this.overflow,
    required this.opacity,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final double opacity;
  final VoidCallback onTap;

  @override
  State<_HoverableClickableText> createState() => _HoverableClickableTextState();
}

class _HoverableClickableTextState extends State<_HoverableClickableText> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = (_hovering ? colorScheme.primary : colorScheme.onSurface).withValues(alpha: widget.opacity);
    final label = Text(
      widget.text,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      style: widget.style?.copyWith(
        color: color,
        decoration: _hovering ? TextDecoration.underline : TextDecoration.none,
        decorationColor: color,
        decorationThickness: 3,
      ),
    );
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        // Touch has no hover: a long press shows the full text.
        child: _hovering || AdaptiveLayout.inputDeviceOf(context) == InputDevice.touch
            ? Tooltip(message: widget.text, child: label)
            : label,
      ),
    );
  }
}
