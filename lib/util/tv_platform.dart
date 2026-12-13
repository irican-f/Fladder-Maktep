import 'package:flutter/foundation.dart';

import 'package:fladder/util/tv_platform_stub.dart'
    if (dart.library.js_interop) 'package:fladder/util/tv_platform_web.dart';

/// The smart-TV web runtime the app runs in, if any. Native builds are always [TvPlatform.none].
enum TvPlatform { none, tizen, webOs }

final TvPlatform _detected = detectTvPlatform();

TvPlatform? _override;

/// Detected once, on first read.
TvPlatform get tvPlatform => _override ?? _detected;

@visibleForTesting
set tvPlatformOverride(TvPlatform? value) => _override = value;

/// Closes the app on a smart TV (Samsung: application exit, LG: back to the launcher). Does nothing elsewhere.
void exitTvApp() => exitTvAppImpl(tvPlatform);
