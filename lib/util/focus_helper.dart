import 'package:material_ui/material_ui.dart';

bool isEditableTextFocused() {
  final focus = FocusManager.instance.primaryFocus;
  if (focus == null) return false;
  final ctx = focus.context;
  if (ctx == null) return false;

  if (ctx.widget is EditableText) return true;
  return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// For a remote: when the focused item left the page (a refreshed row), or stayed out of the screen, focuses the first
/// one on screen. Does nothing while something visible has the focus.
void focusSomethingVisible(BuildContext context) {
  final screen = Offset.zero & MediaQuery.sizeOf(context);
  bool isOnScreen(FocusNode node) => node.context != null && screen.overlaps(node.rect);
  final focused = FocusManager.instance.primaryFocus;
  if (focused != null && focused is! FocusScopeNode && isOnScreen(focused)) {
    return;
  }
  FocusNode? first;
  for (final node in FocusScope.of(context).traversalDescendants) {
    if (isOnScreen(node) &&
        screen.contains(node.rect.topLeft) &&
        (first == null ||
            node.rect.top < first.rect.top ||
            node.rect.top == first.rect.top && node.rect.left < first.rect.left)) {
      first = node;
    }
  }
  first?.requestFocus();
}
