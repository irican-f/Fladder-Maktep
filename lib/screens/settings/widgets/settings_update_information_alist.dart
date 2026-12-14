import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:markdown_widget/widget/markdown.dart';

import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/update_downloader_provider.dart';
import 'package:fladder/providers/update_provider_alist.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/widgets/update_card_kind.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/humanize_duration.dart';
import 'package:fladder/util/list_padding.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/size_formatting.dart';
import 'package:fladder/util/theme_extensions.dart';
import 'package:fladder/util/update_checker.dart';

bool get _isSupportedPlatform {
  if (kIsWeb) return false;
  return Platform.isAndroid || Platform.isWindows;
}

String get _currentPlatformKey {
  if (Platform.isAndroid) return 'android';
  if (Platform.isWindows) return 'windows_installer';
  return '';
}

String get _filenameForCurrentPlatform {
  if (Platform.isAndroid) return 'CineMaktep-Android.apk';
  if (Platform.isWindows) return 'CineMaktep-Windows-Setup.exe';
  return 'CineMaktep-Update.bin';
}

class SettingsUpdateInformationAlist extends ConsumerStatefulWidget {
  const SettingsUpdateInformationAlist({super.key});

  @override
  ConsumerState<SettingsUpdateInformationAlist> createState() => _SettingsUpdateInformationAlistState();
}

class _SettingsUpdateInformationAlistState extends ConsumerState<SettingsUpdateInformationAlist> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final latest = ref.read(updateAlistProvider.select((v) => v.latestRelease));
      if (latest == null) return;
      final lastViewed = ref.read(clientSettingsProvider.select((value) => value.lastViewedUpdate));
      if (lastViewed != latest.version) {
        ref.read(clientSettingsProvider.notifier).update((value) => value.copyWith(lastViewedUpdate: latest.version));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isSupportedPlatform) return const SizedBox.shrink();

    final updates = ref.watch(updateAlistProvider);
    final latest = updates.latestRelease;
    final checkForUpdate = ref.watch(clientSettingsProvider.select((value) => value.checkForUpdates));
    // On TV the history pushes everything else far down the D-pad path; hide it there.
    final showHistory = AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad && updates.lastRelease.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          const Divider(),
          SettingsListTile(
            label: Text(context.localized.latestReleases),
            subLabel: Text(context.localized.autoCheckForUpdates),
            onTap: () => ref
                .read(clientSettingsProvider.notifier)
                .update((value) => value.copyWith(checkForUpdates: !checkForUpdate)),
            trailing: Switch(
              value: checkForUpdate,
              onChanged: (value) =>
                  ref.read(clientSettingsProvider.notifier).update((v) => v.copyWith(checkForUpdates: !checkForUpdate)),
            ),
          ),
          if (checkForUpdate || latest != null) _UpdateCard(latest: latest, updates: updates),
          if (showHistory) _History(releases: updates.lastRelease, updates: updates),
        ].addInBetween(const SizedBox(height: 12)),
      ),
    );
  }
}

class _UpdateCard extends ConsumerStatefulWidget {
  final ReleaseInfo? latest;
  final UpdatesModelAlist updates;

  const _UpdateCard({required this.latest, required this.updates});

  @override
  ConsumerState<_UpdateCard> createState() => _UpdateCardState();
}

class _UpdateCardState extends ConsumerState<_UpdateCard> {
  final Map<UpdateCardKind, FocusNode> _nodes = {};
  final UpdateCardFocusHandOver _handOver = UpdateCardFocusHandOver();
  UpdateCardKind? _kind;

  FocusNode _nodeFor(UpdateCardKind kind) => _nodes.putIfAbsent(kind, () => FocusNode(debugLabel: 'update-$kind'));

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// The button changes with the state. Removing the focused one sends the focus back to the row above, so the new
  /// button claims it after the frame (see [UpdateCardFocusHandOver]).
  void _trackKind(UpdateCardKind kind) {
    final previous = _kind;
    _kind = kind;
    if (previous == null || previous == kind) {
      return;
    }
    _handOver.kindChanged(oldButtonHadFocus: _nodes[previous]?.hasPrimaryFocus ?? false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final current = _kind;
      if (!mounted || current == null) {
        return;
      }
      final focused = FocusManager.instance.primaryFocus;
      if (current.hasAction) {
        if (_handOver.claim(focused)) {
          _nodeFor(current).requestFocus();
        }
      } else {
        _handOver.parked(focused);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final latest = widget.latest;
    final updates = widget.updates;
    final l10n = context.localized;
    final download = ref.watch(updateDownloaderProvider);
    final notifier = ref.read(updateDownloaderProvider.notifier);

    final release = latest;
    final url = release?.downloads[_currentPlatformKey];
    final extras = release == null ? null : updates.extrasFor(release.version);
    final size = extras?.size[_currentPlatformKey];
    final sha256 = extras?.sha256[_currentPlatformKey];
    final kind = updateCardKind(hasNewerDownload: url != null, download: download.kind);
    _trackKind(kind);

    void start() => notifier.start(
      version: release!.version,
      url: url!,
      filename: _filenameForCurrentPlatform,
      expectedSha256: sha256,
    );

    final String title;
    final String? subtitle;
    switch (kind) {
      case UpdateCardKind.newVersion:
        title = l10n.updateAvailableTitle(release!.version);
        subtitle = [size.localizedByteFormat(l10n), _publishedLabel(context, extras?.publishedAt)].nonNulls.join(' · ');
      case UpdateCardKind.downloading:
        title = l10n.updateDownloadingProgress((download.progress * 100).round());
        subtitle = size == null
            ? null
            : l10n.updateDownloadedOf(
                (download.progress * size).round().localizedByteFormat(l10n)!,
                size.localizedByteFormat(l10n)!,
              );
      case UpdateCardKind.verifying:
        title = l10n.updateVerifying;
        subtitle = null;
      case UpdateCardKind.ready:
        title = l10n.updateReadyTitle;
        subtitle = sha256 != null && sha256.isNotEmpty ? l10n.updateReadyVerifiedDesc : l10n.updateReadyDesc;
      case UpdateCardKind.installing:
        title = l10n.updateInstalling;
        subtitle = null;
      case UpdateCardKind.failed:
        title = download.failure == DownloadFailure.installRefused
            ? l10n.updateInstallFailedTitle
            : l10n.updateFailedTitle;
        subtitle = switch (download.failure) {
          DownloadFailure.network => l10n.updateFailedNetwork,
          DownloadFailure.integrity => l10n.updateFailedIntegrity,
          DownloadFailure.installRefused => l10n.updateFailedInstallRefused,
          DownloadFailure.cancelled => l10n.updateFailedCancelled,
          DownloadFailure.unsupported => l10n.updateFailedUnsupported,
          null => l10n.updateFailedUnknown,
        };
      case UpdateCardKind.upToDate:
        title = l10n.updateUpToDate;
        final checked = updates.checkedAt.timeAgo(context);
        subtitle = checked == null ? null : l10n.updateLastChecked(checked);
    }

    final background = switch (kind) {
      UpdateCardKind.newVersion || UpdateCardKind.ready => context.colors.primaryContainer,
      UpdateCardKind.failed => context.colors.errorContainer,
      _ => context.colors.surfaceContainer,
    };

    final Widget? action = switch (kind) {
      UpdateCardKind.newVersion => FilledButton.icon(
        focusNode: _nodeFor(kind),
        icon: const Icon(Icons.download),
        label: Text(l10n.updateDownload),
        onPressed: start,
      ),
      UpdateCardKind.downloading => OutlinedButton(
        focusNode: _nodeFor(kind),
        onPressed: () => notifier.cancel(),
        child: Text(l10n.cancel),
      ),
      UpdateCardKind.ready => FilledButton.icon(
        focusNode: _nodeFor(kind),
        icon: const Icon(Icons.install_mobile),
        label: Text(l10n.updateInstall),
        onPressed: () => notifier.install(),
      ),
      UpdateCardKind.failed => FilledButton.icon(
        focusNode: _nodeFor(kind),
        icon: const Icon(Icons.refresh),
        label: Text(l10n.retry),
        onPressed: start,
      ),
      _ => null,
    };

    return Card(
      color: background,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  if (subtitle != null && subtitle.isNotEmpty) Text(subtitle),
                  if (kind == UpdateCardKind.downloading) LinearProgressIndicator(value: download.progress),
                  if (kind == UpdateCardKind.verifying || kind == UpdateCardKind.installing)
                    const LinearProgressIndicator(),
                ].addInBetween(const SizedBox(height: 6)),
              ),
            ),
            if (action != null) ...[const SizedBox(width: 16), KeyedSubtree(key: ValueKey(kind), child: action)],
          ],
        ),
      ),
    );
  }
}

String? _publishedLabel(BuildContext context, DateTime? publishedAt) {
  if (publishedAt == null) return null;
  final l10n = context.localized;
  final local = publishedAt.toLocal();
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(local.year, local.month, local.day)).inDays;
  if (days <= 0) {
    return l10n.updatePublishedToday;
  }
  if (days == 1) {
    return l10n.updatePublishedYesterday;
  }
  return l10n.updatePublishedOn(DateFormat.yMMMMd(l10n.localeName).format(local));
}

class _History extends StatelessWidget {
  final List<ReleaseInfo> releases;
  final UpdatesModelAlist updates;

  const _History({required this.releases, required this.updates});

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      backgroundColor: context.colors.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(context.localized.updateHistory),
      childrenPadding: const EdgeInsets.all(16),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: releases
          .map(
            (release) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    release.version,
                    _publishedLabel(context, updates.extrasFor(release.version)?.publishedAt),
                  ].nonNulls.join(' · '),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (release.changelog.isNotEmpty) MarkdownWidget(data: release.changelog, shrinkWrap: true),
              ],
            ),
          )
          .toList()
          .addInBetween(const SizedBox(height: 16)),
    );
  }
}
