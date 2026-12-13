import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/back_press_gate.dart';

void main() {
  final t0 = DateTime(2026, 12, 12, 10);

  test('first press does not exit, second within window exits', () {
    final gate = BackPressGate();
    expect(gate.shouldExit(t0), isFalse);
    expect(gate.shouldExit(t0.add(const Duration(seconds: 1))), isTrue);
  });

  test('second press after the window does not exit', () {
    final gate = BackPressGate();
    expect(gate.shouldExit(t0), isFalse);
    expect(gate.shouldExit(t0.add(const Duration(seconds: 3))), isFalse);
  });
}
