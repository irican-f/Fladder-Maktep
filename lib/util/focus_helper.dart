import 'package:material_ui/material_ui.dart';

bool isEditableTextFocused() {
  final focus = FocusManager.instance.primaryFocus;
  if (focus == null) return false;
  final ctx = focus.context;
  if (ctx == null) return false;

  if (ctx.widget is EditableText) return true;
  return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// [FocusNode.rect] walks up the whole page: read once per node, not at every comparison of the sort.
List<FocusNode> sortedByRect(Iterable<FocusNode> nodes, int Function(Rect a, Rect b) compare) {
  final placed = [for (final node in nodes) (node, node.rect)]..sort((a, b) => compare(a.$2, b.$2));
  return [for (final (node, _) in placed) node];
}

/// For a remote: when the focused item left the page (a refreshed row), or stayed out of the screen, focuses the first
/// one on screen. Does nothing while something visible has the focus.
void focusSomethingVisible(BuildContext context) {
  final screen = Offset.zero & MediaQuery.sizeOf(context);
  final focused = FocusManager.instance.primaryFocus;
  if (focused != null && focused is! FocusScopeNode && focused.context != null && screen.overlaps(focused.rect)) {
    return;
  }
  firstOnScreen(FocusScope.of(context), screen)?.requestFocus();
}

/// The first of what a remote can reach in [parent], from the top.
FocusNode? firstOnScreen(FocusNode parent, Rect screen) {
  FocusNode? first;
  for (final node in parent.traversalDescendants) {
    if (node.context != null &&
        screen.overlaps(node.rect) &&
        screen.contains(node.rect.topLeft) &&
        (first == null ||
            node.rect.top < first.rect.top ||
            node.rect.top == first.rect.top && node.rect.left < first.rect.left)) {
      first = node;
    }
  }
  return first;
}
