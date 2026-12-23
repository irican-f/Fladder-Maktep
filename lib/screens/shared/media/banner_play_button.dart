import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/screens/shared/media/components/media_play_button.dart';
import 'package:fladder/util/item_base_model/play_item_helpers.dart';

/// Labelled "Lire / Reprendre" button (background fills with watch progress), bottom right.
class BannerPlayButton extends ConsumerWidget {
  final ItemBaseModel item;
  final bool autoFocus;
  const BannerPlayButton({super.key, required this.item, this.autoFocus = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A book this account may not download can't be read.
    if (item is BookModel && !item.playAble) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: MediaPlayButton(
          item: item,
          showRestartOption: false,
          autoFocus: autoFocus,
          onPressed: (_) => item.play(context, ref),
        ),
      ),
    );
  }
}
