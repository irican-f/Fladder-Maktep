import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_texts.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/screens/shared/input_fields.dart';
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

/// Limits of the offline reading, among the other download settings.
List<Widget> bookDownloadSettings(BuildContext context, WidgetRef ref) {
  final l10n = context.localized;
  final settings = ref.watch(bookViewerSettingsProvider);
  final notifier = ref.read(bookViewerSettingsProvider.notifier);
  Widget number(String title, String description, int value, int least, void Function(int value) onChanged) =>
      SettingsListTile(
        label: Text(title),
        subLabel: Text(description),
        trailing: SizedBox(
          width: 150,
          child: IntInputField(
            controller: TextEditingController(text: '$value'),
            onSubmitted: (value) {
              if (value != null && value >= least) {
                onChanged(value);
              }
            },
          ),
        ),
      );
  return [
    number(
      l10n.bookDownloadAskTitle,
      l10n.bookDownloadAskDesc,
      settings.downloadAskAbove,
      0,
      (value) => notifier.update((state) => state.copyWith(downloadAskAbove: value)),
    ),
    number(
      l10n.bookDownloadNextTitle,
      l10n.bookDownloadNextDesc,
      settings.downloadNext,
      1,
      (value) => notifier.update((state) => state.copyWith(downloadNext: value)),
    ),
  ];
}
