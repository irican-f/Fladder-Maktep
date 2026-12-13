// "Latest release" + "has new update" reads for Ciné Maktep builds. Every build
// (any UPDATE_SOURCE, web included) reads the private AList feed, never upstream's
// GitHub releases. Defined in its own file so upstream's update_provider.dart
// stays untouched.

import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/update_provider_alist.dart';
import 'package:fladder/util/update_checker.dart';

// Same platforms as SettingsUpdateInformationAlist: elsewhere there is no update section to open.
bool get _hasUpdateSection => !kIsWeb && (Platform.isAndroid || Platform.isWindows);

final latestReleaseRoutedProvider = Provider<ReleaseInfo?>((ref) {
  if (!_hasUpdateSection) {
    return null;
  }
  return ref.watch(updateAlistProvider.select((v) => v.latestRelease));
});

final hasNewUpdateRoutedProvider = Provider<bool>((ref) {
  final latestVersion = ref.watch(latestReleaseRoutedProvider)?.version;
  if (latestVersion == null) return false;
  final lastViewedVersion = ref.watch(clientSettingsProvider.select((v) => v.lastViewedUpdate));
  // Fresh install (no lastViewedUpdate yet) AND there's a newer release: show badge.
  // Otherwise show only when the latest differs from what the user last viewed.
  return lastViewedVersion == null || latestVersion != lastViewedVersion;
});
