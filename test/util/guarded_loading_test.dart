import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/util/guarded_loading.dart';

void main() {
  test('returns the error and resets loading when the body throws', () async {
    final calls = <bool>[];
    final error = StateError('x');

    final result = await runGuarded(() async => throw error, setLoading: calls.add);

    expect(result, same(error));
    expect(calls, [true, false]);
  });

  test('returns null and resets loading when the body succeeds', () async {
    final calls = <bool>[];

    final result = await runGuarded(() async {}, setLoading: calls.add);

    expect(result, isNull);
    expect(calls, [true, false]);
  });
}
