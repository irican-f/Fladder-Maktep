/// Two presses within [window] mean "exit"; a lone press only arms the gate.
class BackPressGate {
  final Duration window;
  DateTime? _lastPress;

  BackPressGate({this.window = const Duration(seconds: 2)});

  bool shouldExit(DateTime now) {
    final last = _lastPress;
    _lastPress = now;
    return last != null && now.difference(last) <= window;
  }
}
