import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/books/book_loading_limits.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_texts.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/screens/shared/input_fields.dart';
import 'package:fladder/util/books/book_file_io.dart'
    if (dart.library.js_interop) 'package:fladder/util/books/book_file_web.dart';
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
    ..._loadingSettings(context, ref),
  ]);
}

/// How the pages come from the server.
List<Widget> _loadingSettings(BuildContext context, WidgetRef ref) {
  final l10n = context.localized;
  final limits = ref.watch(bookViewerSettingsProvider.select((value) => value.loading));
  void change(BookLoadingLimits Function(BookLoadingLimits limits) to) =>
      ref.read(bookViewerSettingsProvider.notifier).update((state) => state.copyWith(loading: to(state.loading)));
  return [
    SettingsListTileEnum(
      label: Text(l10n.bookLoadingWholeTitle),
      subLabel: Text(l10n.bookLoadingWholeDesc),
      current: l10n.bookLoadingWhole(limits.wholeBook.name),
      itemBuilder: (context) => [
        for (final choice in WholeBook.values)
          ItemActionButton(
            selected: choice == limits.wholeBook,
            label: Text(l10n.bookLoadingWhole(choice.name)),
            action: () => change((limits) => limits.copyWith(wholeBook: choice)),
          ),
      ],
    ),
    _number(
      l10n.bookLoadingAheadTitle,
      l10n.bookLoadingAheadDesc,
      limits.ahead,
      0,
      (value) => change((limits) => limits.copyWith(ahead: value)),
    ),
    _number(
      l10n.bookLoadingParallelTitle,
      l10n.bookLoadingParallelDesc,
      limits.parallel,
      1,
      (value) => change((limits) => limits.copyWith(parallel: value)),
    ),
    _number(
      l10n.bookLoadingGroupTitle,
      l10n.bookLoadingGroupDesc,
      limits.groupMb,
      0,
      (value) => change((limits) => limits.copyWith(groupMb: value)),
    ),
    if (kIsWeb)
      _number(
        l10n.bookLoadingKeepTitle,
        l10n.bookLoadingKeepDesc,
        limits.keepMb,
        1,
        (value) => change((limits) => limits.copyWith(keepMb: value)),
      )
    else
      _number(l10n.bookLoadingCacheTitle, l10n.bookLoadingCacheDesc, limits.cacheMb, 0, (value) {
        change((limits) => limits.copyWith(cacheMb: value));
        unawaited(trimPageCache(value));
      }),
  ];
}

Widget _number(String title, String description, int value, int least, void Function(int value) onChanged) =>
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

/// Limits of the offline reading, among the other download settings.
List<Widget> bookDownloadSettings(BuildContext context, WidgetRef ref) {
  final l10n = context.localized;
  final settings = ref.watch(bookViewerSettingsProvider);
  final notifier = ref.read(bookViewerSettingsProvider.notifier);
  return [
    _number(
      l10n.bookDownloadAskTitle,
      l10n.bookDownloadAskDesc,
      settings.downloadAskAbove,
      0,
      (value) => notifier.update((state) => state.copyWith(downloadAskAbove: value)),
    ),
    _number(
      l10n.bookDownloadNextTitle,
      l10n.bookDownloadNextDesc,
      settings.downloadNext,
      1,
      (value) => notifier.update((state) => state.copyWith(downloadNext: value)),
    ),
  ];
}
