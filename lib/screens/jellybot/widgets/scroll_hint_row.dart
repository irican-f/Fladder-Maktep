import 'package:material_ui/material_ui.dart';

import 'package:fladder/shaders/fade_edges.dart';

/// A row that scrolls sideways when it is too long, faded at the side where more is hidden.
class ScrollHintRow extends StatefulWidget {
  final double spacing;
  final List<Widget> children;
  const ScrollHintRow({required this.children, this.spacing = 0, super.key});

  @override
  State<ScrollHintRow> createState() => _ScrollHintRowState();
}

class _ScrollHintRowState extends State<ScrollHintRow> {
  static const _fade = 0.12;

  bool _before = false;
  bool _after = false;

  bool _onMetrics(ScrollMetrics metrics) {
    // A pixel of tolerance: a row that fits can be off by a rounding.
    final before = metrics.extentBefore > 1;
    final after = metrics.extentAfter > 1;
    if (before != _before || after != _after) {
      setState(() {
        _before = before;
        _after = after;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) => _onMetrics(notification.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) => _onMetrics(notification.metrics),
        child: FadeEdges(
          leftFade: (rtl ? _after : _before) ? _fade : 0,
          rightFade: (rtl ? _before : _after) ? _fade : 0,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: widget.spacing, children: widget.children),
          ),
        ),
      ),
    );
  }
}
