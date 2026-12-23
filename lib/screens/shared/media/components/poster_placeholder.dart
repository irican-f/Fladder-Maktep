import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/util/localization_helper.dart';

class PosterPlaceholder extends StatelessWidget {
  final ItemBaseModel item;
  const PosterPlaceholder({required this.item, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurface;
    final textTheme = theme.textTheme;
    final subtitleLabel =
        item.label(context.localized) ?? (item is BookModel ? item.tileSubText(context.localized) : null);
    return Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Icon(item.type.icon, color: color.withValues(alpha: 0.5)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                item.tileTitle(context.localized),
                maxLines: 2,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                ),
                softWrap: true,
              ),
              if (subtitleLabel != null)
                Text(
                  subtitleLabel,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: textTheme.titleSmall?.copyWith(
                    color: color.withValues(alpha: 0.75),
                  ),
                  softWrap: true,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
