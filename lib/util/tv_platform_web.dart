import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:fladder/util/tv_platform.dart';

TvPlatform detectTvPlatform() {
  if (globalContext.has('tizen') || globalContext.has('webapis')) {
    return TvPlatform.tizen;
  }
  if (globalContext.has('webOS') || globalContext.has('PalmSystem')) {
    return TvPlatform.webOs;
  }
  return TvPlatform.none;
}
