import 'package:flutter_svg/flutter_svg.dart';

class SvgUtils {
  static List<String> allSvgs = [
    'icons/fladder_icon.svg',
    'icons/fladder_icon_outline.svg',
    'icons/tomato.svg',
    'icons/popcorn_bucket.svg'
  ];

  static Future<void> preCacheSVGs() async {
    try {
      await Future.wait(
        allSvgs.map((path) {
          final loadSvg = SvgAssetLoader(path);
          return svg.cache.putIfAbsent(
            loadSvg.cacheKey(null),
            () => loadSvg.loadBytes(null),
          );
        }),
      );
    } catch (e) {
      print(e);
    }
  }
}
