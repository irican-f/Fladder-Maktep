import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

bool get rtxSuperResolutionSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

/// How RTX Super Resolution enlarges [video] to fill [screen]: the mpv `vf` value, and the size of the picture that
/// comes out. Null when the video is already large enough or a size is unknown.
///
/// The pixel format stays that of the video: forcing 8 bits on a 10-bit video turns the effect off.
({String filter, int width, int height})? rtxSuperResolution({required Size video, required Size screen}) {
  if (video.isEmpty || screen.isEmpty) return null;
  final scale = math.min(screen.width / video.width, screen.height / video.height);
  if (scale <= 1) return null;
  return (
    filter: 'd3d11vpp=scale=${scale.toStringAsFixed(4)}:scaling-mode=nvidia',
    width: (video.width * scale).round(),
    height: (video.height * scale).round(),
  );
}

/// media_kit handles each size in a thread of its own, its own requests included: two sent together can be swapped.
const _sizeRequestGap = Duration(milliseconds: 100);

/// Sets the filter for the video that just started. [params] is the size before any filter, so the enlarged picture
/// does not call this again. A filter that mpv can't create is refused, and the video plays without it.
// ponytail: screen read when a video starts, a window moved to a larger screen is corrected at the next video.
Future<void> applyRtxSuperResolution(Player player, VideoController? controller, VideoParams params) async {
  final native = player.platform;
  if (native is! NativePlayer || controller == null) return;
  final wanted = rtxSuperResolution(
    video: Size((params.dw ?? 0).toDouble(), (params.dh ?? 0).toDouble()),
    screen: PlatformDispatcher.instance.implicitView?.display.size ?? Size.zero,
  );
  // Another video, or another size of it, started in the meantime: its own call does the work.
  bool isOutdated() => !identical(player.state.videoParams, params);
  try {
    final mpv = native as dynamic;
    await mpv.setProperty('vf', wanted?.filter ?? '');
    // media_kit draws in a texture of the size of the video, which would shrink the enlarged picture again. It is
    // set back first: media_kit skips a size equal to the last one asked, even when a new video replaced it.
    await Future<void>.delayed(_sizeRequestGap);
    if (isOutdated()) return;
    await controller.setSize();
    if (wanted == null || await mpv.getProperty('vf') == '') return;
    await Future<void>.delayed(_sizeRequestGap);
    if (isOutdated()) return;
    await controller.setSize(width: wanted.width, height: wanted.height);
  } on AssertionError {
    // The player was closed in the meantime.
  }
}
