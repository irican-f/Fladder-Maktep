import 'package:material_ui/material_ui.dart';

/// Tells the pages of the menu that something is open over the whole app: a reader, a dialog. Such a route has no page
/// of its own in the router, whose current page stays the one behind.
class PageCover extends StatelessWidget {
  final Widget child;
  const PageCover({required this.child, super.key});

  /// Calls the page again when it changes.
  static bool isCovered(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PageCover>()?.isCovered ?? false;

  @override
  Widget build(BuildContext context) => _PageCover(isCovered: ModalRoute.isCurrentOf(context) == false, child: child);
}

class _PageCover extends InheritedWidget {
  final bool isCovered;
  const _PageCover({required this.isCovered, required super.child});

  @override
  bool updateShouldNotify(_PageCover oldWidget) => isCovered != oldWidget.isCovered;
}
