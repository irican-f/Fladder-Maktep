import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/books/epub/epub_progress.dart';

void main() {
  late List<String> calls;
  EpubProgress progress({bool isReread = false, bool failing = false}) => EpubProgress(
    isReread: isReread,
    savePosition: (fraction) async {
      calls.add('save $fraction');
      if (failing) {
        throw Exception('offline');
      }
    },
    markRead: () async => calls.add('read'),
  );

  setUp(() => calls = []);

  testWidgets('saves the latest position once per interval', (tester) async {
    final reader = progress();
    reader.moved(0.1);
    reader.moved(0.2);
    expect(calls, isEmpty);
    await tester.pump(EpubProgress.interval);
    expect(calls, ['save 0.2']);
    await tester.pump(EpubProgress.interval);
    expect(calls, ['save 0.2']);
  });

  testWidgets('leaving saves at once, and only what is new', (tester) async {
    final reader = progress();
    await reader.flush();
    expect(calls, isEmpty);
    reader.moved(0.3);
    await reader.flush();
    await reader.flush();
    expect(calls, ['save 0.3']);
    await tester.pump(EpubProgress.interval);
    expect(calls, ['save 0.3']);
  });

  testWidgets('the end marks as read once, then nothing more is sent', (tester) async {
    final reader = progress();
    reader.moved(0.9);
    reader.finish();
    reader.moved(0.5);
    reader.finish();
    await reader.flush();
    await tester.pump(EpubProgress.interval);
    expect(calls, ['save 1.0', 'read']);
  });

  testWidgets('read stays read', (tester) async {
    final reader = progress(isReread: true);
    reader.moved(0.4);
    reader.finish();
    await reader.flush();
    await tester.pump(EpubProgress.interval);
    expect(calls, isEmpty);
  });

  testWidgets('a failed save is tried again on leaving', (tester) async {
    final reader = progress(failing: true);
    reader.moved(0.4);
    await reader.flush();
    await reader.flush();
    expect(calls, ['save 0.4', 'save 0.4']);
  });
}
