import 'dart:convert';
import 'dart:math' as math;

/// Lightweight, deterministic benchmark harness producing median/mean timings.
class BenchResult {
  BenchResult({
    required this.name,
    required this.unit,
    required this.samples,
    this.extra = const {},
  });

  final String name;
  final String unit;
  final List<double> samples;
  final Map<String, Object?> extra;

  double get median {
    final sorted = List<double>.of(samples)..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2.0;
  }

  double get mean => samples.reduce((a, b) => a + b) / samples.length;
  double get min => samples.reduce(math.min);
  double get max => samples.reduce(math.max);

  String toLine() {
    final payload = <String, Object?>{
      'name': name,
      'unit': unit,
      'median': double.parse(median.toStringAsFixed(3)),
      'mean': double.parse(mean.toStringAsFixed(3)),
      'min': double.parse(min.toStringAsFixed(3)),
      'max': double.parse(max.toStringAsFixed(3)),
      if (extra.isNotEmpty) 'extra': extra,
    };
    return 'BENCH_JSON:${jsonEncode(payload)}';
  }

  void report() {
    // ignore: avoid_print
    print(toLine());
  }
}

BenchResult measureSync(
  String name,
  void Function() body, {
  int warmup = 3,
  int runs = 7,
  String unit = 'ms',
  Map<String, Object?> extra = const {},
}) {
  for (var i = 0; i < warmup; i++) {
    body();
  }
  final samples = <double>[];
  final sw = Stopwatch();
  for (var i = 0; i < runs; i++) {
    sw
      ..reset()
      ..start();
    body();
    sw.stop();
    samples.add(unit == 'us' ? sw.elapsedMicroseconds.toDouble() : sw.elapsedMicroseconds / 1000.0);
  }
  final result = BenchResult(name: name, unit: unit, samples: samples, extra: extra);
  result.report();
  return result;
}

Future<BenchResult> measureAsync(
  String name,
  Future<void> Function() body, {
  int warmup = 1,
  int runs = 5,
  String unit = 'ms',
  Map<String, Object?> Function()? extraBuilder,
}) async {
  for (var i = 0; i < warmup; i++) {
    await body();
  }
  final samples = <double>[];
  final sw = Stopwatch();
  Map<String, Object?> extra = const {};
  for (var i = 0; i < runs; i++) {
    sw
      ..reset()
      ..start();
    await body();
    sw.stop();
    samples.add(unit == 'us' ? sw.elapsedMicroseconds.toDouble() : sw.elapsedMicroseconds / 1000.0);
    if (extraBuilder != null) {
      extra = extraBuilder();
    }
  }
  final result = BenchResult(name: name, unit: unit, samples: samples, extra: extra);
  result.report();
  return result;
}
