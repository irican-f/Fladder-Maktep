import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/current_jellybot_provider.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/util/localization_helper.dart';

/// JellyBot's address and access tokens, and where they come from. Empty without a JellyBot: one line stays, see
/// [JellybotAddressTile].
List<Widget> buildClientSettingsJellybot(BuildContext context, WidgetRef ref) {
  final jellybot = ref.watch(currentJellybotProvider);
  if (jellybot == null) return const [];
  final l10n = context.localized;
  final notifier = ref.read(currentJellybotProvider.notifier);

  // A token is never shown back: the field starts empty, and saving it empty clears what was typed.
  Widget token(String label, String? value, Future<void> Function(String value) save) => SettingsListTile(
    label: Text(label),
    subLabel: Text(value == null ? l10n.notConfigured : l10n.configured),
    onTap: () async {
      final typed = await _askValue(context, label, '');
      if (typed != null) {
        await save(typed);
      }
    },
  );

  return settingsListGroup(context, SettingsLabelDivider(label: l10n.jellybot), [
    const JellybotAddressTile(),
    token(l10n.jellybotAccessTokenId, jellybot.tokenId, (value) => notifier.setToken(id: value)),
    token(l10n.jellybotAccessToken, jellybot.token, (value) => notifier.setToken(token: value)),
  ]);
}

/// The address of JellyBot, to type by hand on a server that gives none.
class JellybotAddressTile extends ConsumerWidget {
  const JellybotAddressTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final jellybot = ref.watch(currentJellybotProvider);
    return SettingsListTile(
      label: Text(jellybot == null ? l10n.jellybot : l10n.jellybotServerUrl),
      subLabel: Text(switch (jellybot) {
        null => l10n.notConfigured,
        JellybotConnection(source: JellybotSource.server, :final url) => '$url\n${l10n.jellybotFromServer}',
        JellybotConnection(:final url) => url,
      }),
      onTap: () async {
        final value = await _askValue(
          context,
          l10n.jellybotServerUrl,
          jellybot?.url ?? '',
          keyboardType: TextInputType.url,
        );
        if (value != null) {
          await ref.read(currentJellybotProvider.notifier).setUrl(value);
        }
      },
    );
  }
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
