import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/jellybot_api_provider.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/util/fladder_config.dart';
import 'package:fladder/util/localization_helper.dart';

/// JellyBot address and Pangolin access token, for builds that bundle none (the TV packages).
List<Widget> buildClientSettingsJellybot(BuildContext context, WidgetRef ref, StateSetter setState) {
  final prefs = ref.watch(sharedPreferencesProvider);
  ref.watch(jellybotBaseUrlProvider);
  final url = configuredJellybotBaseUrl(prefs);

  String tokenState(String? value) => value == null ? context.localized.notConfigured : context.localized.configured;

  Future<void> editToken(String key, String label, String? current) async {
    final value = await _askValue(context, label, current ?? '');
    if (value == null) {
      return;
    }
    await FladderConfig.saveJellybotToken(prefs, key: key, value: value);
    setState(() {});
  }

  return settingsListGroup(context, SettingsLabelDivider(label: context.localized.jellybot), [
    SettingsListTile(
      label: Text(context.localized.jellybotServerUrl),
      subLabel: Text(url ?? context.localized.jellybotSettingsDescription),
      onTap: () async {
        final value = await _askValue(
          context,
          context.localized.jellybotServerUrl,
          url ?? '',
          keyboardType: TextInputType.url,
        );
        if (value == null) {
          return;
        }
        final notifier = ref.read(jellybotBaseUrlProvider.notifier);
        if (value.trim().isEmpty) {
          await notifier.resetToDefault();
        } else {
          await notifier.setUrl(value.trim());
        }
      },
    ),
    SettingsListTile(
      label: Text(context.localized.jellybotAccessTokenId),
      subLabel: Text(tokenState(FladderConfig.jellybotAccessTokenId)),
      onTap: () => editToken(
        FladderConfig.jellybotAccessTokenIdKey,
        context.localized.jellybotAccessTokenId,
        FladderConfig.jellybotAccessTokenId,
      ),
    ),
    SettingsListTile(
      label: Text(context.localized.jellybotAccessToken),
      subLabel: Text(tokenState(FladderConfig.jellybotAccessToken)),
      // The secret itself is never shown back: the field starts empty and an empty save clears it.
      onTap: () => editToken(FladderConfig.jellybotAccessTokenKey, context.localized.jellybotAccessToken, null),
    ),
  ]);
}

/// The new value, or null when cancelled. An empty value clears the setting.
Future<String?> _askValue(BuildContext context, String label, String initial, {TextInputType? keyboardType}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(label),
      // Sized to the field: in TV mode an unbounded content otherwise stretches the dialog to the screen height.
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedTextField(
              label: label,
              controller: controller,
              autoFocus: true,
              autocorrect: false,
              keyboardType: keyboardType,
              textInputAction: TextInputAction.done,
              onSubmitted: (value) => Navigator.of(context).pop(value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.localized.cancel)),
        FilledButton(onPressed: () => Navigator.of(context).pop(controller.text), child: Text(context.localized.save)),
      ],
    ),
  );
}
