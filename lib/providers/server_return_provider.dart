import 'dart:async';

import 'package:flutter/widgets.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';

part 'server_return_provider.g.dart';

/// While the server is lost, and only then, asks for it again until it answers: with no rows on the Accueil nothing
/// else would. Never in the background. Without a network the server is not counted as lost.
@riverpod
void serverReturn(Ref ref) {
  if (!ref.watch(serverUnreachableProvider)) return;
  Timer? next;

  void wait() {
    next?.cancel();
    next = Timer(ref.read(clientSettingsProvider).serverAnswerTimeout, () async {
      await ref.read(connectivityStatusProvider.notifier).askAgain();
      final isShown = switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden || AppLifecycleState.paused || AppLifecycleState.detached => false,
        _ => true,
      };
      if (ref.mounted && isShown && ref.read(serverUnreachableProvider)) {
        wait();
      }
    });
  }

  final lifecycle = AppLifecycleListener(onShow: wait, onHide: () => next?.cancel());
  ref.onDispose(() {
    lifecycle.dispose();
    next?.cancel();
  });
  wait();
}
