import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/dashboard_provider.dart';
import 'package:fladder/providers/friends_provider.dart';
import 'package:fladder/providers/notification_feed_provider.dart';
import 'package:fladder/providers/reviews_provider.dart';
import 'package:fladder/providers/server_address_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/shared/default_alert_dialog.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/input_fields.dart';
import 'package:fladder/util/localization_helper.dart';

/// Asks for the new address of the server of [account], checks it and says what came of it.
Future<void> editServerAddress(BuildContext context, AccountModel account) {
  final container = ProviderScope.containerOf(context, listen: false);
  return openSimpleTextInput(
    context,
    account.credentials.url,
    (value) => _changeAddress(context, container, account, value),
    context.localized.serverAddress,
    context.localized.settingsServerUrlSetDesc,
  );
}

Future<void> _changeAddress(
  BuildContext context,
  ProviderContainer container,
  AccountModel account,
  String value, {
  bool confirmed = false,
}) async {
  if (value.trim().isEmpty || value.trim() == account.credentials.url) return;
  final l10n = context.localized;
  FladderSnack.show(l10n.serverAddressChecking);
  final result = await container.read(serverAddressProvider).change(account, value, confirmed: confirmed);
  if (result == ServerAddressResult.needsConfirmation) {
    if (!context.mounted) return;
    return showDefaultActionDialog(
      context,
      l10n.serverAddressConfirmTitle,
      l10n.serverAddressConfirmDesc(value.trim()),
      (context) {
        Navigator.of(context).pop();
      },
      l10n.cancel,
      (dialog) {
        Navigator.of(dialog).pop();
        if (context.mounted) {
          _changeAddress(context, container, account, value, confirmed: true);
        }
      },
      l10n.serverAddressConfirm,
    );
  }
  FladderSnack.show(switch (result) {
    ServerAddressResult.saved => l10n.serverAddressSaved,
    ServerAddressResult.otherServer => l10n.serverAddressOther,
    ServerAddressResult.unknownSession => l10n.serverAddressUnknownSession,
    _ => l10n.serverAddressNoAnswer,
  }, duration: const Duration(seconds: 6));
  if (result == ServerAddressResult.saved && container.read(userProvider) != null) {
    await container.read(connectivityStatusProvider.notifier).waitForProbe();
    // Asked once per session: without an answer at the old address, their tabs are hidden.
    container
      ..invalidate(friendsOverviewProvider)
      ..invalidate(notificationFeedProvider)
      ..invalidate(myScoresProvider);
    await container.read(dashboardProvider.notifier).refreshDashboard();
  }
}

/// The server does not answer although the device has a network: its new address can be given right here.
class ServerUnreachableNotice extends StatelessWidget {
  final AccountModel account;
  const ServerUnreachableNotice({required this.account, super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final name = account.credentials.serverName;
    return Card(
      color: colors.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Text(
              name.isEmpty ? context.localized.serverUnreachable : '${context.localized.serverUnreachable} ($name)',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(context.localized.serverMoved, textAlign: TextAlign.center),
            FilledButton.tonal(
              onPressed: () => editServerAddress(context, account),
              child: Text(context.localized.serverAddressChange),
            ),
          ],
        ),
      ),
    );
  }
}
