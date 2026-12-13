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

void exitTvAppImpl(TvPlatform platform) {
  switch (platform) {
    case TvPlatform.tizen:
      final application = (globalContext['tizen'] as JSObject?)?['application'] as JSObject?;
      final current = application?.callMethod<JSObject?>('getCurrentApplication'.toJS);
      current?.callMethod<JSAny?>('exit'.toJS);
    case TvPlatform.webOs:
      // Back on the first screen hands control to the TV's launcher, as LG's guidelines ask.
      // window.webOS only exists with webOSTV.js, which the build does not load; the TV injects webOSSystem itself.
      final system = (globalContext['webOSSystem'] ?? globalContext['PalmSystem']) as JSObject?;
      system?.callMethod<JSAny?>('platformBack'.toJS);
    case TvPlatform.none:
      break;
  }
}
