import 'package:material_ui/material_ui.dart';

import 'package:fladder/widgets/shared/enum_selection.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

/// A filter above results: its choice on a button, the others with how many results each leaves. A list from the bottom
/// with a remote or a finger, a menu with a mouse.
class FilterMenu<T> extends StatelessWidget {
  /// What the button says, "Langue : Français".
  final String current;
  final T selected;

  /// Without a [count] nothing is said of it.
  final List<({T value, String label, int? count})> options;
  final ValueChanged<T> onChosen;

  const FilterMenu({
    required this.current,
    required this.selected,
    required this.options,
    required this.onChosen,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      // Quiet like the ones of a library: the accent is for the focus.
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primaryContainer: theme.colorScheme.secondaryContainer,
          onPrimaryContainer: theme.colorScheme.onSecondaryContainer,
        ),
      ),
      child: EnumBox(
        current: current,
        itemBuilder: (_) => [
          for (final (:value, :label, :count) in options)
            ItemActionButton(
              label: Text(count == null ? label : '$label · $count'),
              selected: value == selected,
              action: () => onChosen(value),
            ),
        ],
      ),
    );
  }
}
