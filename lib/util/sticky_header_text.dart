import 'package:material_ui/material_ui.dart';

import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/screens/shared/flat_button.dart';

class StickyHeaderText extends StatelessWidget {
  final String label;
  final Function()? onClick;

  const StickyHeaderText({required this.label, this.onClick, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 6,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (onClick != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8).copyWith(bottom: 4),
              child: Icon(
                IconsaxPlusLinear.arrow_right_3,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
    if (onClick == null) return content;
    return FlatButton(onTap: onClick, child: content);
  }
}
