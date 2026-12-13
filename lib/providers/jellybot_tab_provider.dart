import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'jellybot_tab_provider.g.dart';

enum JellybotTab { add, myAdds }

/// The JellyBot page's active tab, kept across visits so "Voir mes ajouts" can open Mes ajouts from anywhere.
@Riverpod(keepAlive: true)
class JellybotActiveTab extends _$JellybotActiveTab {
  @override
  JellybotTab build() => JellybotTab.add;

  void select(JellybotTab tab) => state = tab;
}
