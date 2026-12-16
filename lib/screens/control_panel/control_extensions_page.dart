import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/control_panel/control_extensions_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/settings_scaffold.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/media/external_urls.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

/// Installed server plugins: status and on/off; JellyMaktep opens its native settings, the others their dashboard
/// page in the browser (not on TV).
@RoutePage()
class ControlExtensionsPage extends ConsumerWidget {
  const ControlExtensionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plugins = ref.watch(installedPluginsProvider);
    final hasBrowser = !ref.watch(argumentsStateProvider.select((value) => value.htpcMode));
    final server = ref.watch(userProvider.select((user) => user?.credentials.url));
    return PullToRefresh(
      refreshOnStart: false,
      onRefresh: () => ref.refresh(installedPluginsProvider.future),
      child: (context) => SettingsScaffold(
        label: context.localized.extensions,
        items: [
          ...switch (plugins) {
            AsyncData(:final value) when value.isEmpty => [ListTile(title: Text(context.localized.extensionsEmpty))],
            AsyncData(:final value) => [
              for (final plugin in value)
                _PluginTile(
                  plugin: plugin,
                  onOpen: plugin.info.name?.toLowerCase() == 'jellymaktep'
                      ? () => context.tabsRouter.navigate(const ControlJellyMaktepRoute())
                      : hasBrowser && server != null && plugin.configPage != null
                      ? () => launchUrl(
                          context,
                          '$server/web/#/configurationpage?name=${Uri.encodeQueryComponent(plugin.configPage!)}',
                        )
                      : null,
                ),
            ],
            AsyncError(:final error) => [ListTile(title: Text('${context.localized.error}: $error'))],
            _ => [const Center(child: CircularProgressIndicator())],
          },
        ],
      ),
    );
  }
}

class _PluginTile extends ConsumerWidget {
  final InstalledPlugin plugin;
  final VoidCallback? onOpen;
  const _PluginTile({required this.plugin, this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = plugin.info;
    final status = switch (info.status) {
      PluginStatus.active => context.localized.active,
      PluginStatus.restart || PluginStatus.deleted => context.localized.extensionRestartNeeded,
      PluginStatus.disabled => context.localized.disabled,
      _ => context.localized.error,
    };
    return SettingsListTile(
      icon: IconsaxPlusLinear.box_1,
      label: Text(info.name ?? ''),
      subLabel: Text('${info.version ?? ''} · $status'),
      onTap: onOpen,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onOpen != null)
            info.name?.toLowerCase() == 'jellymaktep'
                ? TextButton(onPressed: onOpen, child: Text(context.localized.settings))
                : TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(IconsaxPlusLinear.export_3, size: 18),
                    iconAlignment: IconAlignment.end,
                    label: Text(context.localized.extensionOpen),
                  ),
          Switch(
            value: info.status != PluginStatus.disabled,
            onChanged: (value) async {
              try {
                await ref.read(installedPluginsProvider.notifier).setEnabled(info, value);
              } catch (e) {
                if (context.mounted) FladderSnack.show('${context.localized.error}: $e', context: context);
              }
            },
          ),
        ],
      ),
    );
  }
}
