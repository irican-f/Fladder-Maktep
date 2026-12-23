import 'package:fladder/util/application_info.dart';
import 'package:xid/xid.dart';

const Map<int, int> _accentToAscii = {
  // àáâãäå
  0x00E0: 0x61, 0x00E1: 0x61, 0x00E2: 0x61, 0x00E3: 0x61, 0x00E4: 0x61, 0x00E5: 0x61,
  // èéêë
  0x00E8: 0x65, 0x00E9: 0x65, 0x00EA: 0x65, 0x00EB: 0x65,
  // ìíîï
  0x00EC: 0x69, 0x00ED: 0x69, 0x00EE: 0x69, 0x00EF: 0x69,
  // òóôõö
  0x00F2: 0x6F, 0x00F3: 0x6F, 0x00F4: 0x6F, 0x00F5: 0x6F, 0x00F6: 0x6F,
  // ùúûü
  0x00F9: 0x75, 0x00FA: 0x75, 0x00FB: 0x75, 0x00FC: 0x75,
  // ýÿ
  0x00FD: 0x79, 0x00FF: 0x79,
  // ñ
  0x00F1: 0x6E,
  // ç
  0x00E7: 0x63,
};

/// Sanitizes a string for use in HTTP headers by normalizing accents and removing spaces
String sanitizeHeaderValue(String value) {
  final len = value.length;
  // Fast check: if already pure ASCII with no spaces, return as-is with zero allocations.
  var needsWork = false;
  for (var i = 0; i < len; i++) {
    final c = value.codeUnitAt(i);
    if (c > 0x7F || c == 0x20) {
      needsWork = true;
      break;
    }
  }
  if (!needsWork) return value;

  final sb = StringBuffer();
  for (var i = 0; i < len; i++) {
    final c = value.codeUnitAt(i);
    if (c == 0x20) {
      sb.writeCharCode(0x5F); // '_'
    } else if (c <= 0x7F) {
      sb.writeCharCode(c);
    } else {
      final mapped = _accentToAscii[c];
      if (mapped != null) {
        sb.writeCharCode(mapped);
      }
    }
  }
  return sb.toString();
}

Map<String, String> generateHeader(ApplicationInfo application) {
  var xid = Xid();
  final clientName = sanitizeHeaderValue(application.name);
  return {
    'content-type': 'application/json',
    'x-emby-authorization':
        'MediaBrowser Client="$clientName", Device="${application.platformLabel}", DeviceId="$xid", Version="${application.version}"',
  };
}
