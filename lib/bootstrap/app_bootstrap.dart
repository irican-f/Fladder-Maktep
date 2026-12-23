import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/settings/arguments_model.dart';
import 'package:fladder/providers/crash_log_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/src/video_player_helper.g.dart';
import 'package:fladder/util/application_info.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/low_resource_detection.dart';
import 'package:fladder/util/svg_utils.dart';
import 'package:fladder/util/tv_platform.dart';

bool get isDesktopPlatform {
  if (kIsWeb) return false;
  return [TargetPlatform.windows, TargetPlatform.linux, TargetPlatform.macOS].contains(defaultTargetPlatform);
}

class AppBootstrapResult {
  const AppBootstrapResult({
    required this.sharedPreferences,
    required this.applicationInfo,
    required this.applicationDirectory,
    required this.argumentsModel,
    required this.crashProvider,
  });

  final SharedPreferences sharedPreferences;
  final ApplicationInfo applicationInfo;
  final Directory applicationDirectory;
  final ArgumentsModel argumentsModel;
  final CrashLogNotifier crashProvider;
}

Future<AppBootstrapResult> bootstrapApplication(List<String> args) async {
  final crashProvider = CrashLogNotifier();

  // Run all independent platform channel / asset / filesystem startup operations in parallel.
  final (
    sharedPreferences,
    nativeLeanBack,
    lowResourceDevice,
    windowArguments,
    packageInfo,
    applicationDirectory,
    _,
  ) = await (
    SharedPreferences.getInstance(),
    resolveLeanBackEnabled(),
    resolveLowResourceDevice(),
    isDesktopPlatform ? _resolveWindowArguments() : Future<String>.value(''),
    PackageInfo.fromPlatform(),
    kIsWeb ? Future<Directory>.value(Directory('')) : getApplicationDocumentsDirectory(),
    SvgUtils.preCacheSVGs(),
  ).wait;

  // Load bundled config once during bootstrap on all platforms, reusing the already-opened SharedPreferences.
  await FladderConfig.loadBundledConfig(sharedPreferences: sharedPreferences);

  final leanBackEnabled = nativeLeanBack || _storedLeanBackMode(sharedPreferences);

  final applicationInfo = ApplicationInfo(
    name: "Ciné Maktep",
    version: packageInfo.version,
    buildNumber: packageInfo.buildNumber,
    platform: defaultTargetPlatform,
  );

  final argumentsModel = ArgumentsModel.fromArguments(
    // A TV gets the TV layout and D-pad navigation, but never leanBackMode (that forces the Android player).
    tvPlatform != TvPlatform.none ? [...args, NotificationKeys.htpcMode] : args,
    windowArguments,
    leanBackEnabled,
    lowResourceDetected: lowResourceDevice,
  );

  return AppBootstrapResult(
    sharedPreferences: sharedPreferences,
    applicationInfo: applicationInfo,
    applicationDirectory: applicationDirectory,
    argumentsModel: argumentsModel,
    crashProvider: crashProvider,
  );
}

Future<bool> resolveLeanBackEnabled() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return false;
  }

  try {
    return await NativeVideoActivity().isLeanBackEnabled();
  } catch (e) {
    print('Leanback detection failed (non-TV Android device): $e');
    return false;
  }
}

bool _storedLeanBackMode(SharedPreferences sharedPreferences) {
  try {
    final clientSettings = jsonDecode(sharedPreferences.getString(SharedKeys.clientSettingsKey) ?? '{}');
    return clientSettings['forceLeanBackMode'] == true;
  } catch (_) {
    return false;
  }
}

Future<String> _resolveWindowArguments() async {
  try {
    final windowController = await WindowController.fromCurrentEngine();
    return windowController.arguments;
  } catch (e) {
    print('Window arguments resolution failed: $e');
    return '';
  }
}
