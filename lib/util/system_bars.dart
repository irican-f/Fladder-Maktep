import 'package:flutter/services.dart';

/// Transparent system bars with light or dark icons. The colour is always said: left out, the last one stays.
void setBarIcons(Brightness icons) => SystemChrome.setSystemUIOverlayStyle(barStyle(icons));

SystemUiOverlayStyle barStyle(Brightness icons) => SystemUiOverlayStyle(
  statusBarColor: const Color(0x00000000),
  systemNavigationBarColor: const Color(0x00000000),
  systemNavigationBarDividerColor: const Color(0x00000000),
  statusBarIconBrightness: icons,
  systemNavigationBarIconBrightness: icons,
);
