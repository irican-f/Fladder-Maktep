import 'package:flutter/widgets.dart';

/// Keeps a lazily built list child once built, so scrolling away loses neither its scroll position nor its focus.
class KeepAliveChild extends StatefulWidget {
  final Widget child;
  const KeepAliveChild(this.child, {super.key});

  @override
  State<KeepAliveChild> createState() => _KeepAliveChildState();
}

class _KeepAliveChildState extends State<KeepAliveChild> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
