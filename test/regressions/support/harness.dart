import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/credentials_model.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/models/syncing/sync_settings_model.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/providers/sync_provider.dart';

/// Real sockets instead of the test binding's stub, and a wifi connection for connectivity_plus.
/// The folder of this test file: several run at once, and would take each other's cache away in a shared one.
Directory? _folder;

void setUpBench() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  // ignore: invalid_use_of_visible_for_testing_member
  SharedPreferences.setMockInitialValues({});
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity'),
    (call) async => ['wifi'],
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
    (call) async => null,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => (_folder ??= Directory.systemTemp.createTempSync('fladder_test_')).path,
  );
  tearDownAll(() {
    try {
      _folder?.deleteSync(recursive: true);
    } on FileSystemException {
      // A cache still writes: left to the system.
    }
  });
}

Future<ProviderContainer> benchContainer() async {
  final preferences = await SharedPreferences.getInstance();
  return ProviderContainer(
    retry: (_, _) => null,
    overrides: [sharedPreferencesProvider.overrideWithValue(preferences), syncProvider.overrideWith((ref) => NoSync())],
  );
}

AccountModel benchAccount(String url, {String? localUrl}) => AccountModel(
  name: 'bench',
  id: 'user',
  avatar: '',
  lastUsed: DateTime(2026),
  credentials: CredentialsModel(
    token: 'token',
    url: url,
    localUrl: localUrl,
    serverId: 'server',
    serverName: 'bench',
    deviceId: 'bench',
  ),
);

/// Sync without its database: nothing is synced.
class NoSync extends StateNotifier<SyncSettingsModel> implements SyncNotifier {
  NoSync() : super(SyncSettingsModel());

  @override
  Future<SyncedItem?> getSyncedItem(String? id) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

double median(Iterable<num> values) {
  final sorted = values.toList()..sort();
  return sorted[sorted.length ~/ 2].toDouble();
}

/// Median time of [body] in milliseconds, after [warmup] runs for the JIT.
double timeMs(void Function() body, {int runs = 31, int warmup = 10}) {
  for (var i = 0; i < warmup; i++) {
    body();
  }
  return median([
    for (var i = 0; i < runs; i++)
      () {
        final watch = Stopwatch()..start();
        body();
        return watch.elapsedMicroseconds / 1000;
      }(),
  ]);
}

/// Prints a result and adds it to the JSON file named by the BENCH_OUT environment variable.
void record(String name, num value, {String unit = 'ms'}) {
  print('BENCH ${name.padRight(58)} ${value.toStringAsFixed(3)} $unit');
  final path = Platform.environment['BENCH_OUT'];
  if (path == null) return;
  final file = File(path);
  final results = file.existsSync() ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic> : <String, dynamic>{};
  (results.putIfAbsent(name, () => {'unit': unit, 'values': <dynamic>[]})['values'] as List).add(value);
  file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
}
