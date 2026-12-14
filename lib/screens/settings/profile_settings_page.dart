import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/library_search/library_search_options.dart';
import 'package:fladder/models/library_search/sort_direction_label.dart';
import 'package:fladder/models/seerr_credentials_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/home_preferences_provider.dart';
import 'package:fladder/providers/seerr_user_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/update_notifications_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/settings/filters/filters_dialog_popup.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/settings_scaffold.dart';
import 'package:fladder/screens/settings/widgets/home_preferences_editors.dart';
import 'package:fladder/screens/settings/widgets/jellybot_notification_settings.dart';
import 'package:fladder/screens/settings/widgets/password_reset_dialog.dart';
import 'package:fladder/screens/settings/widgets/seerr_connection_dialog.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/screens/settings/widgets/settings_message_box.dart';
import 'package:fladder/screens/shared/authenticate_button_options.dart';
import 'package:fladder/screens/shared/input_fields.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/services/battery_optimization.dart';
import 'package:fladder/services/notification_service.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/simple_duration_picker.dart';
import 'package:fladder/widgets/shared/item_actions.dart';

@RoutePage()
class ProfileSettingsPage extends ConsumerStatefulWidget {
  const ProfileSettingsPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _UserSettingsPageState();
}

class _UserSettingsPageState extends ConsumerState<ProfileSettingsPage> with WidgetsBindingObserver {
  bool? enabledBatteryOptimization;

  String _seerrStatusLabel(BuildContext context, SeerrCredentialsModel? credentials, SeerrUserModel? seerrUser) {
    if (credentials == null || credentials.serverUrl.isEmpty) return context.localized.seerrNotConfigured;

    if (credentials.sessionCookie.isNotEmpty || credentials.apiKey.isNotEmpty) {
      if (seerrUser == null) {
        return context.localized.seerrLoadingUser;
      }
      final displayName =
          seerrUser.displayName ?? seerrUser.username ?? seerrUser.email ?? context.localized.seerrUnknownUser;
      return context.localized.loggedInAs(displayName);
    }

    return context.localized.none;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      checkBatteryOptimization();
      ref.read(homePreferencesProvider.notifier).load();
    });
  }

  Future<bool> checkBatteryOptimization() async {
    if (!kIsWeb && Platform.isAndroid) {
      final optimizing = !(await BatteryOptimization.isIgnoringBatteryOptimizations());
      setState(() {
        enabledBatteryOptimization = optimizing;
      });
      return optimizing;
    }
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      checkBatteryOptimization();
    }
  }

  @override
  void dispose() {
    for (final node in _moveFocus.values) {
      node.dispose();
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // One node per section and direction, so focus can go back to the button the user pressed once its row has moved.
  final Map<(DashboardSorting, int), FocusNode> _moveFocus = {};

  FocusNode _moveFocusNode(DashboardSorting section, int by) =>
      _moveFocus.putIfAbsent((section, by), () => FocusNode(debugLabel: 'move ${section.name} $by'));

  void _moveDashboardSection(Map<DashboardSorting, bool> sorting, DashboardSorting section, int by) {
    final moved = moveSection(sorting, section, by);
    ref.read(userProvider.notifier).setDashboardSorting(moved, customOrder: true);
    // At an end the pressed button turns disabled: focus its sibling instead.
    final index = moved.keys.toList().indexOf(section);
    final atEnd = by < 0 ? index == 0 : index == moved.length - 1;
    WidgetsBinding.instance.addPostFrameCallback((_) => _moveFocusNode(section, atEnd ? -by : by).requestFocus());
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final seerrUser = ref.watch(seerrUserProvider);
    final clientSettings = ref.watch(clientSettingsProvider);
    final lastUpdateAt = ref.watch(notificationsProvider).updatedAt;
    final dashboardSorting = user?.userSettings?.dashboardSorting ?? DashboardSorting.defaultSorting;
    final dashboardOrder = dashboardSorting.keys.toList();
    final sortOption = user?.userSettings?.defaultSortOption ?? SortingOptions.sortName;
    final sortOrder = user?.userSettings?.defaultSortOrder ?? SortingOrder.ascending;
    final l10n = context.localized;

    return SettingsScaffold(
      label: context.localized.settingsProfileTitle,
      items: [
        ...settingsListGroup(context, SettingsLabelDivider(label: context.localized.general), [
          for (final (index, section) in dashboardOrder.indexed)
            _DashboardSectionRow(
              key: ValueKey(section),
              label: section.label(context),
              enabled: dashboardSorting[section] ?? true,
              onToggle: () => ref.read(userProvider.notifier).setDashboardSorting({
                ...dashboardSorting,
                section: !(dashboardSorting[section] ?? true),
              }),
              upFocusNode: _moveFocusNode(section, -1),
              downFocusNode: _moveFocusNode(section, 1),
              onUp: index > 0 ? () => _moveDashboardSection(dashboardSorting, section, -1) : null,
              onDown: index < dashboardOrder.length - 1
                  ? () => _moveDashboardSection(dashboardSorting, section, 1)
                  : null,
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: listEquals(dashboardOrder, DashboardSorting.values)
                  ? null
                  : () => ref.read(userProvider.notifier).setDashboardSorting({
                      for (final section in DashboardSorting.values) section: dashboardSorting[section] ?? true,
                    }, customOrder: false),
              child: Text(context.localized.dashboardResetOrder),
            ),
          ),
          SettingsListTile(
            label: Text(context.localized.libraryFilters),
            subLabel: Text(context.localized.editYourLibraryFilters),
            onTap: () => showFiltersDialogue(context),
          ),
        ]),
        const SizedBox(height: 16),
        ...settingsListGroup(context, SettingsLabelDivider(label: l10n.settingsSearchGroup), [
          SettingsListTileEnum(
            label: Text(l10n.defaultSort),
            current: sortOption.label(context),
            itemBuilder: (context) => [
              for (final option in SortingOptions.values)
                ItemActionButton(
                  selected: option == sortOption,
                  label: Text(option.label(context)),
                  // Like the sort menu: a newly picked field starts in its natural direction.
                  action: () => ref.read(userProvider.notifier).setDefaultSort(option, naturalOrder(option)),
                ),
            ],
          ),
          if (sortOption != SortingOptions.random)
            SettingsListTileEnum(
              label: Text(l10n.sortOrder),
              current: sortDirectionLabel(sortOption, sortOrder, l10n),
              itemBuilder: (context) => [
                for (final order in {naturalOrder(sortOption), ...SortingOrder.values})
                  ItemActionButton(
                    selected: order == sortOrder,
                    label: Text(sortDirectionLabel(sortOption, order, l10n)),
                    action: () => ref.read(userProvider.notifier).setDefaultSort(sortOption, order),
                  ),
              ],
            ),
        ]),
        const SizedBox(height: 16),
        ...settingsListGroup(context, SettingsLabelDivider(label: context.localized.settingsSecurity), [
          SettingsListTile(
            label: Text(context.localized.settingSecurityApplockTitle),
            subLabel: Text(user?.authMethod.name(context) ?? ""),
            onTap: () => showAuthOptionsDialogue(context, user!, (newUser) {
              ref.read(userProvider.notifier).updateUser(newUser);
            }),
          ),
          SettingsListTileCheckbox(
            label: Text(context.localized.profileSettingsOpenAuthAtLaunch),
            value: user?.askForAuthOnLaunch ?? false,
            onChanged: user?.authMethod.shouldLock == true
                ? (val) async {
                    if (user == null || val == null) return;
                    ref.read(userProvider.notifier).updateUser(user.copyWith(askForAuthOnLaunch: val));
                  }
                : null,
          ),
          SettingsListTile(label: Text(context.localized.password), onTap: () => openPasswordResetDialog(context)),
        ]),
        const SizedBox(height: 16),
        if (ref.watch(supportsNotificationsProvider)) ...[
          const SizedBox(height: 16),
          ...settingsListGroup(context, SettingsLabelDivider(label: context.localized.notifications), [
            Column(
              children: [
                SettingsListTileEnum(
                  label: Text(context.localized.updateCheckInterval),
                  subLabel: Text(context.localized.updateCheckIntervalDesc),
                  current: timePickerString(context, clientSettings.updateNotificationsInterval),
                  itemBuilder: (context) {
                    final durations = const [
                      Duration(minutes: 15),
                      Duration(minutes: 30),
                      Duration(hours: 1),
                      Duration(hours: 3),
                      Duration(hours: 6),
                      Duration(hours: 12),
                      Duration(days: 1),
                    ];
                    return durations.map((duration) {
                      return ItemActionButton(
                        label: Text(timePickerString(context, duration)),
                        action: () =>
                            ref.read(clientSettingsProvider.notifier).setUpdateNotificationsInterval(duration),
                      );
                    }).toList();
                  },
                ),
                if (lastUpdateAt != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        context.localized.lastUpdateAt(lastUpdateAt, lastUpdateAt),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).textTheme.bodyMedium?.color?.withAlpha(155),
                        ),
                      ),
                    ),
                  ),
                SettingsMessageBox(
                  context.localized.notificationsIntervalClientReminder,
                  messageType: MessageType.info,
                ),
                if (enabledBatteryOptimization == true)
                  SettingsMessageBox(
                    context.localized.batteryOptimizationDesc,
                    messageType: MessageType.warning,
                    onTap: () async {
                      await BatteryOptimization.openBatteryOptimizationSettings();
                      if (!mounted) return;
                      await checkBatteryOptimization();
                    },
                  ),
                if (!kIsWeb && Platform.isIOS)
                  SettingsMessageBox(context.localized.notificationTimerIOSWarning, messageType: MessageType.info),
              ],
            ),
            SettingsListTileCheckbox(
              label: Text(context.localized.showNewItemNotificationTitle),
              value: user?.updateNotificationsEnabled ?? false,
              onChanged: (val) async {
                final current = ref.read(userProvider);
                if (current == null || val == null) return;

                ref.read(userProvider.notifier).userState = current.copyWith(updateNotificationsEnabled: val);

                if (val) {
                  await NotificationService.requestPermission();
                  await ref.read(updateNotificationsProvider).registerBackgroundTask();
                } else {
                  await ref.read(updateNotificationsProvider).conditionallyUnregisterBackgroundTask();
                }
              },
            ),
            SettingsListTileCheckbox(
              label: Text(context.localized.includeHiddenItems),
              subLabel: Text(context.localized.includeHiddenItemsDesc),
              value: user?.includeHiddenViews ?? false,
              onChanged: user?.updateNotificationsEnabled ?? false
                  ? (val) async {
                      final current = ref.read(userProvider);
                      if (current == null || val == null) return;
                      ref.read(userProvider.notifier).userState = current.copyWith(includeHiddenViews: val);
                      await ref.read(updateNotificationsProvider).registerBackgroundTask();
                    }
                  : null,
            ),
            if (kDebugMode) ...[
              SettingsListTile(
                label: const Text('Show notification (debug)'),
                onTap: () async => await ref.read(updateNotificationsProvider).executeBackgroundTask(),
              ),
              SettingsListTile(
                label: const Text('Cancel all tasks (debug)'),
                onTap: () async => await ref.read(updateNotificationsProvider).cancelAllTasks(),
              ),
            ],
          ]),
        ],
        const SizedBox(height: 16),
        ...settingsListGroup(context, const SettingsLabelDivider(label: "Seerr"), [
          SettingsListTile(
            label: Text(context.localized.seerr),
            subLabel: Text(_seerrStatusLabel(context, user?.seerrCredentials, seerrUser)),
            onTap: () => showSeerrConnectionDialog(context),
          ),
          if (seerrUser?.canManageRequests ?? false)
            SettingsListTileCheckbox(
              label: Text(context.localized.seerrRequestNotifications),
              value: user?.seerrRequestsEnabled ?? false,
              onChanged: (val) async {
                final current = ref.read(userProvider);
                if (current == null || val == null) return;

                ref.read(userProvider.notifier).userState = current.copyWith(seerrRequestsEnabled: val);

                if (val) {
                  await NotificationService.requestPermission();
                  await ref.read(updateNotificationsProvider).registerBackgroundTask();
                } else {
                  await ref.read(updateNotificationsProvider).conditionallyUnregisterBackgroundTask();
                }
              },
            ),
        ]),
        // Not behind supportsNotificationsProvider: the in-app list and tab dot also work on web.
        const JellybotNotificationSettings(),
        const SizedBox(height: 16),
        const LibraryOrderEditor(),
        const SizedBox(height: 16),
        ...settingsListGroup(context, SettingsLabelDivider(label: context.localized.advanced), [
          SettingsListTile(
            label: Text(context.localized.server),
            subLabel: Text(user?.credentials.url.isNotEmpty == true ? user!.credentials.url : context.localized.none),
            onTap: () {
              openSimpleTextInput(
                context,
                user?.credentials.url,
                (value) async {
                  final messenger = ScaffoldMessenger.of(context);
                  final failedMessage = context.localized.unableToConnectHost;
                  final success = await ref.read(userProvider.notifier).setServerURL(value);
                  if (!success) {
                    messenger.showSnackBar(SnackBar(content: Text(failedMessage)));
                  }
                },
                context.localized.server,
                context.localized.settingsServerUrlSetDesc,
              );
            },
          ),
          SettingsListTile(
            label: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 8,
              children: [
                if (user?.credentials.localUrl?.isNotEmpty == true)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: ref.watch(localConnectionAvailableProvider)
                          ? Colors.greenAccent
                          : Theme.of(context).colorScheme.error,
                      shape: BoxShape.circle,
                    ),
                  ),
                Text(context.localized.settingsLocalUrlTitle),
              ],
            ),
            subLabel: Text(user?.credentials.localUrl ?? context.localized.none),
            onTap: () {
              openSimpleTextInput(
                context,
                user?.credentials.localUrl,
                (value) => ref.read(userProvider.notifier).setLocalURL(value),
                context.localized.settingsLocalUrlSetTitle,
                context.localized.settingsLocalUrlSetDesc,
              );
            },
          ),
          SettingsListTileCheckbox(
            label: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: 8,
              children: [Text(context.localized.incognitoModeLocal)],
            ),
            value: user?.incognitoMode ?? false,
            subLabel: Text(context.localized.incognitoModeDesc),
            onChanged: (value) => ref.read(userProvider.notifier).toggleIncognitoMode(),
          ),
        ]),
      ],
    );
  }
}

/// An Accueil section: its on/off switch row, then move up / down buttons (D-pad reaches them in that order).
class _DashboardSectionRow extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onToggle;
  final FocusNode upFocusNode;
  final FocusNode downFocusNode;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  const _DashboardSectionRow({
    required this.label,
    required this.enabled,
    required this.onToggle,
    required this.upFocusNode,
    required this.downFocusNode,
    this.onUp,
    this.onDown,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SettingsListTile(
            label: Text(label),
            onTap: onToggle,
            trailing: Switch(value: enabled, onChanged: (_) => onToggle()),
          ),
        ),
        IconButton(
          focusNode: upFocusNode,
          tooltip: context.localized.moveUp,
          onPressed: onUp,
          icon: const Icon(Icons.arrow_upward_rounded),
        ),
        IconButton(
          focusNode: downFocusNode,
          tooltip: context.localized.moveDown,
          onPressed: onDown,
          icon: const Icon(Icons.arrow_downward_rounded),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}
