import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

List<Widget> buildClientSettingsDashboard(BuildContext context, WidgetRef ref) {
  final clientSettings = ref.watch(clientSettingsProvider);
  return settingsListGroup(context, SettingsLabelDivider(label: context.localized.dashboard), [
    SettingsListTileEnum(
      label: Text(context.localized.settingsHomeBannerTitle),
      subLabel: Text(context.localized.settingsHomeBannerDescription),
      current: ref.watch(homeSettingsProvider.select((value) => value.homeBanner.label(context))),
      itemBuilder: (context) => HomeBanner.values
          .map(
            (entry) => ItemActionButton(
              label: Text(entry.label(context)),
              action: () =>
                  ref.read(homeSettingsProvider.notifier).update((context) => context.copyWith(homeBanner: entry)),
            ),
          )
          .toList(),
    ),
    if (ref.watch(hasBooksLibraryProvider)) ...[
      SettingsListTileCheckbox(
        label: Text(context.localized.booksPageSetting),
        subLabel: Text(context.localized.booksPageSettingDesc),
        value: ref.watch(homeSettingsProvider.select((value) => value.booksPage)),
        onChanged: (value) =>
            ref.read(homeSettingsProvider.notifier).update((current) => current.copyWith(booksPage: value == true)),
      ),
      if (ref.watch(showsBooksPageProvider))
        SettingsListTileCheckbox(
          label: Text(context.localized.reopenLastPageSetting),
          subLabel: Text(context.localized.reopenLastPageSettingDesc),
          value: ref.watch(homeSettingsProvider.select((value) => value.reopenLastPage)),
          onChanged: (value) => ref
              .read(homeSettingsProvider.notifier)
              .update((current) => current.copyWith(reopenLastPage: value == true)),
        ),
    ],
    SettingsListTile(
      label: Text(context.localized.clientSettingsShowAllCollectionsTitle),
      subLabel: Text(context.localized.clientSettingsShowAllCollectionsDesc),
      onTap: () => ref
          .read(clientSettingsProvider.notifier)
          .update((current) => current.copyWith(showAllCollectionTypes: !current.showAllCollectionTypes)),
      trailing: Switch(
        value: clientSettings.showAllCollectionTypes,
        onChanged: (value) => ref
            .read(clientSettingsProvider.notifier)
            .update((current) => current.copyWith(showAllCollectionTypes: value)),
      ),
    ),
  ]);
}
