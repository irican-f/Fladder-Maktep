import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_texts.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

/// Reading direction of each type of book.
List<Widget> buildBookReadingSettings(BuildContext context, WidgetRef ref) {
  final l10n = context.localized;
  final choices = ref.watch(bookReadingModesProvider);
  final notifier = ref.read(bookReadingModesProvider.notifier);

  Widget row(BookType? type) {
    final current = choices.ofType(type);
    return SettingsListTileEnum(
      label: Text(l10n.bookTypePlural(type?.name ?? '')),
      current: bookModeLabel(l10n, current),
      itemBuilder: (context) => [
        for (final mode in [if (type == null) null, ...BookReadingMode.values])
          ItemActionButton(
            selected: mode == current,
            label: Text(bookModeLabel(l10n, mode)),
            action: () => notifier.chooseForType(type, mode),
          ),
      ],
    );
  }

  return settingsListGroup(context, SettingsLabelDivider(label: l10n.bookReadingSettings), [
    for (final type in BookType.values) row(type),
    row(null),
    SettingsListTile(
      label: Text(l10n.bookReadingReset),
      subLabel: Text(l10n.bookReadingSeriesKeep),
      onTap: notifier.resetTypes,
    ),
  ]);
}
