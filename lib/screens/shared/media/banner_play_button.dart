import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/screens/shared/media/components/media_play_button.dart';
import 'package:fladder/util/item_base_model/play_item_helpers.dart';
import 'package:fladder/util/localization_helper.dart';

/// Labelled "Lire / Reprendre" button (background fills with watch progress) and a "Détails" button, bottom right.
/// Below 400 px Détails collapses to an icon button with a tooltip, so the row fits a phone-sized item (~230 px).
class BannerPlayButton extends ConsumerWidget {
  final ItemBaseModel item;
  final bool autoFocus;
  const BannerPlayButton({super.key, required this.item, this.autoFocus = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailsLabel = context.localized.showDetails;
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Flexible(
                child: MediaPlayButton(
                  item: item,
                  showRestartOption: false,
                  autoFocus: autoFocus,
                  onPressed: (_) => item.play(context, ref),
                ),
              ),
              if (constraints.maxWidth < 400)
                IconButton.filledTonal(
                  tooltip: detailsLabel,
                  onPressed: () => item.navigateTo(context),
                  icon: const Icon(IconsaxPlusLinear.info_circle),
                )
              else
                FilledButton.tonal(onPressed: () => item.navigateTo(context), child: Text(detailsLabel)),
            ],
          ),
        ),
      ),
    );
  }
}
