import 'package:material_ui/material_ui.dart';

import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';

/// Inside a [PopupMenuItem], for a remote: an outline that can be seen from a couch, and the focus on the current item
/// when the menu opens.
class MenuItemFocus extends StatefulWidget {
  final bool isCurrent;

  /// Keeps the outline off a child that has no margin of its own.
  final EdgeInsetsGeometry padding;
  final Widget child;
  const MenuItemFocus({required this.isCurrent, this.padding = EdgeInsets.zero, required this.child, super.key});

  @override
  State<MenuItemFocus> createState() => _MenuItemFocusState();
}

class _MenuItemFocusState extends State<MenuItemFocus> {
  bool get _isRemote => AdaptiveLayout.maybeOf(context)?.data.inputDevice == InputDevice.dPad;

  @override
  void initState() {
    super.initState();
    if (widget.isCurrent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isRemote) {
          Focus.maybeOf(context)?.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // The node belongs to the item around.
    final hasFocus = _isRemote && (Focus.maybeOf(context)?.hasPrimaryFocus ?? false);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(width: 3, color: hasFocus ? Theme.of(context).colorScheme.primary : Colors.transparent),
      ),
      child: Padding(padding: widget.padding, child: widget.child),
    );
  }
}
