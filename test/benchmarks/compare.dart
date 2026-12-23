import 'dart:convert';
import 'dart:io';

/// Compares saved outputs of the benchmarks: `dart test/benchmarks/compare.dart before.txt after.txt`.
/// Exits with 1 when a measure got slower by more than 20 % and more than 1 ms.
void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('Usage: dart test/benchmarks/compare.dart before.txt after.txt');
    exit(64);
  }
  // Benchmarks run several times into the same file count for their fastest run: noise only ever adds time.
  Map<String, double> load(String path) {
    final results = <String, double>{};
    for (final match in RegExp(r'BENCH_JSON:(\{.*\})').allMatches(File(path).readAsStringSync())) {
      final result = jsonDecode(match[1]!) as Map<String, dynamic>;
      final median = (result['median'] as num).toDouble();
      results.update(result['name'] as String, (best) => median < best ? median : best, ifAbsent: () => median);
    }
    return results;
  }

  final (before, after) = (load(args[0]), load(args[1]));
  if (before.isEmpty || after.isEmpty) {
    stderr.writeln('No result in ${before.isEmpty ? args[0] : args[1]}');
    exit(65);
  }
  var slower = false;
  print('| Measure | Before | After | Change |\n|---|--:|--:|--:|');
  for (final MapEntry(key: name, value: old) in before.entries) {
    final now = after[name];
    if (now == null) {
      print('| $name | ${old.toStringAsFixed(1)} | missing | |');
      continue;
    }
    final change = old == 0 ? 0 : ((now - old) / old * 100).round();
    final regressed = change > 20 && now - old > 1;
    slower |= regressed;
    print(
      '| $name | ${old.toStringAsFixed(1)} | ${now.toStringAsFixed(1)} | '
      '${change > 0 ? '+' : ''}$change %${regressed ? ' SLOWER' : ''} |',
    );
  }
  if (slower) exit(1);
}
