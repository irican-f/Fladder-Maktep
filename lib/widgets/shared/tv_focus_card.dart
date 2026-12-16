import 'package:material_ui/material_ui.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/focus_provider.dart';

/// A tappable card for list rows that a TV remote can use: the app's focus outline (a tint was invisible on coloured
/// cards), and [autofocus] taken after the first frame on D-pad, so it wins over a page-level focus node such as
/// PullToRefresh's.
class TvFocusCard extends StatefulWidget {
  const TvFocusCard({
    required this.onTap,
    required this.child,
    this.color,
    this.autofocus = false,
    this.margin = const EdgeInsets.symmetric(vertical: 4),
    this.radius = 12,
    super.key,
  });

  final VoidCallback onTap;
  final Widget child;
  final Color? color;

  /// Rows inside a grouped surface: no margin, square corners, a transparent [color].
  final EdgeInsets margin;
  final double radius;

  /// The first row of a list: focused when the page opens on TV.
  final bool autofocus;

  @override
  State<TvFocusCard> createState() => _TvFocusCardState();
}

class _TvFocusCardState extends State<TvFocusCard> {
  late final focusNode = FocusNode()..addListener(() => setState(() {}));

  @override
  void initState() {
    super.initState();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad &&
            FocusProvider.canAutoFocus(context)) {
          focusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final showFocus = focusNode.hasFocus && AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    return Card(
      margin: widget.margin,
      elevation: 0,
      color: widget.color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.radius),
        side: showFocus ? BorderSide(color: colors.primary, width: 3) : BorderSide.none,
      ),
      child: InkWell(focusNode: focusNode, onTap: widget.onTap, child: widget.child),
    );
  }
}
