import 'package:material_ui/material_ui.dart';

import 'package:fladder/widgets/shared/tv_focus_card.dart';

/// One value among a few, all visible: a remote needs no second panel to change it.
class ReaderChoice<T> extends StatelessWidget {
  const ReaderChoice({
    required this.label,
    required this.values,
    required this.selected,
    required this.onSelected,
    this.autofocus = false,
    super.key,
  });

  final String label;
  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onSelected;

  /// A remote lands on the selected value.
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: value, value: name) in values.entries)
              Semantics(
                selected: value == selected,
                child: TvFocusCard(
                  autofocus: autofocus && value == selected,
                  margin: EdgeInsets.zero,
                  // Not the primary colour: the focus outline has it, and would not show.
                  color: value == selected ? colors.secondaryContainer : colors.surfaceContainerHighest,
                  onTap: () => onSelected(value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        if (value == selected) Icon(Icons.check_rounded, size: 18, color: colors.onSecondaryContainer),
                        Flexible(
                          child: Text(
                            name,
                            style: TextStyle(color: value == selected ? colors.onSecondaryContainer : colors.onSurface),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
