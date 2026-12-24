import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Down on the last item of a pane stays there: beside another pane, a remote would jump to what is lowest in that one.
class StopsAtBottom extends StatelessWidget {
  final Widget child;
  const StopsAtBottom({required this.child, super.key});

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (node, event) {
      final focused = FocusManager.instance.primaryFocus;
      if (event is KeyUpEvent || event.logicalKey != LogicalKeyboardKey.arrowDown || focused == null) {
        return KeyEventResult.ignored;
      }
      final hasMore = node.traversalDescendants.any((other) => other.rect.top >= focused.rect.bottom - 1);
      return hasMore ? KeyEventResult.ignored : KeyEventResult.handled;
    },
    child: child,
  );
}
