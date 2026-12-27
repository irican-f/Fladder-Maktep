import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.enums.swagger.dart' as enums;
import 'package:fladder/models/items/media_segments_model.dart';
import 'package:fladder/models/settings/video_player_settings.dart';
import 'package:fladder/providers/arguments_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart';
import 'package:fladder/providers/cultures_provider.dart';
import 'package:fladder/providers/settings/video_player_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/settings/settings_list_tile.dart';
import 'package:fladder/screens/settings/settings_scaffold.dart';
import 'package:fladder/screens/settings/widgets/key_listener.dart';
import 'package:fladder/screens/settings/widgets/preferred_audio_track_setting.dart';
import 'package:fladder/screens/settings/widgets/book_reading_settings.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/settings/widgets/settings_list_group.dart';
import 'package:fladder/screens/settings/widgets/settings_message_box.dart';
import 'package:fladder/screens/settings/widgets/subtitle_editor.dart';
import 'package:fladder/screens/shared/animated_fade_size.dart';
import 'package:fladder/screens/shared/input_fields.dart';
import 'package:fladder/screens/video_player/components/video_player_options_sheet.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/bitrate_helper.dart';
import 'package:fladder/util/box_fit_extension.dart';
import 'package:fladder/util/jellyfin_extension.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/fladder_slider.dart';
import 'package:fladder/widgets/shared/item_actions.dart';
import 'package:fladder/wrappers/pip_manager.dart';
import 'package:fladder/wrappers/players/rtx_super_resolution.dart';

/// Jellyfin subtitle modes offered in Langues, in the order users read them.
const _subtitleModes = [
  enums.SubtitlePlaybackMode.$default,
  enums.SubtitlePlaybackMode.always,
  enums.SubtitlePlaybackMode.onlyforced,
  enums.SubtitlePlaybackMode.none,
  enums.SubtitlePlaybackMode.smart,
];

/// The choices of the "Pour tout" segment setting.
const _segmentSkipForAllOptions = [SegmentSkip.askToSkip, SegmentSkip.skip, SegmentSkip.none];

@RoutePage()
class PlayerSettingsPage extends ConsumerStatefulWidget {
  const PlayerSettingsPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _PlayerSettingsPageState();
}

class _PlayerSettingsPageState extends ConsumerState<PlayerSettingsPage> {
  @override
  Widget build(BuildContext context) {
    final videoSettings = ref.watch(videoPlayerSettingsProvider);
    final provider = ref.read(videoPlayerSettingsProvider.notifier);

    final connectionState = ref.watch(connectivityStatusProvider);

    final user = ref.watch(userProvider);
    final userSettings = user?.userSettings;
    final cultures = ref.watch(culturesProvider);

    final currentPlayer = videoSettings.wantedPlayer;
    final crossfadeSupported = videoSettings.canUseCrossfade;

    final subtitleLanguagePreference = user?.userConfiguration?.subtitleLanguagePreference?.trim().toLowerCase();
    final hasSubtitleLanguagePreference = subtitleLanguagePreference?.isNotEmpty == true;
    final currentSubtitleCulture = cultures.firstWhereOrNull((e) => e.matchesLanguageCode(subtitleLanguagePreference));

    final segmentSkipForAll = videoSettings.segmentSkipForAll;

    return SettingsScaffold(
      label: context.localized.settingsPlayerTitle,
      items: [
        ...settingsListGroup(context, SettingsLabelDivider(label: context.localized.playerSettingsLanguages), [
          PreferredAudioTrackSetting(autoFocus: AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad),
          SettingsListTileEnum(
            label: Text(context.localized.settingsProfileSubtitleLanguage),
            subLabel: Text(context.localized.subtitleLanguageWhenAvailableDesc),
            current: !hasSubtitleLanguagePreference
                ? context.localized.anyLanguage
                : currentSubtitleCulture?.displayName ?? context.localized.unknown,
            itemBuilder: (context) => [
              ItemActionButton(
                selected: !hasSubtitleLanguagePreference,
                label: Text(context.localized.anyLanguage),
                action: () => ref.read(userProvider.notifier).updateSubtitleLanguagePreference(null),
              ),
              ...cultures.map(
                (e) => ItemActionButton(
                  selected: e.matchesLanguageCode(subtitleLanguagePreference),
                  label: Text(e.displayName ?? e.name ?? context.localized.unknown),
                  action: () => ref
                      .read(userProvider.notifier)
                      .updateSubtitleLanguagePreference(
                        e.threeLetterISOLanguageName?.toLowerCase() ?? e.twoLetterISOLanguageName?.toLowerCase(),
                      ),
                ),
              ),
            ],
          ),
          SettingsListTileEnum(
            label: Text(context.localized.settingsProfileSubtitleMode),
            current: user?.userConfiguration?.subtitleMode?.label(context) ?? context.localized.none,
            itemBuilder: (context) => _subtitleModes
                .map(
                  (mode) => ItemActionButton(
                    selected: user?.userConfiguration?.subtitleMode == mode,
                    label: Text(mode.label(context)),
                    action: () => ref.read(userProvider.notifier).updateSubtitleMode(mode),
                  ),
                )
                .toList(),
          ),
          SettingsListTile(
            label: Text(context.localized.rememberAudioSelections),
            subLabel: Text(context.localized.rememberAudioSelectionsDesc),
            onTap: () => ref.read(userProvider.notifier).setRememberAudioSelections(),
            trailing: Switch(
              value: user?.userConfiguration?.rememberAudioSelections ?? true,
              onChanged: (_) => ref.read(userProvider.notifier).setRememberAudioSelections(),
            ),
          ),
          SettingsListTile(
            label: Text(context.localized.rememberSubtitleSelections),
            subLabel: Text(context.localized.rememberSubtitleSelectionsDesc),
            onTap: () => ref.read(userProvider.notifier).setRememberSubtitleSelections(),
            trailing: Switch(
              value: user?.userConfiguration?.rememberSubtitleSelections ?? true,
              onChanged: (_) => ref.read(userProvider.notifier).setRememberSubtitleSelections(),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        ...settingsListGroup(context, SettingsLabelDivider(label: context.localized.playerSettingsSegmentsTitle), [
          SettingsListTileEnum(
            label: Text(context.localized.segmentSkipForAll),
            subLabel: Text(context.localized.segmentSkipForAllDesc),
            current: segmentSkipForAll?.label(context) ?? context.localized.segmentSkipCustom,
            itemBuilder: (context) => _segmentSkipForAllOptions
                .map(
                  (value) => ItemActionButton(
                    selected: segmentSkipForAll == value,
                    label: Text(value.label(context)),
                    action: () => provider.state = ref.read(videoPlayerSettingsProvider).withSegmentSkipForAll(value),
                  ),
                )
                .toList(),
          ),
          _CollapsibleSection(
            title: context.localized.details,
            children: videoSettings.segmentSkipSettings.entries
                .sorted((a, b) => b.key.index.compareTo(a.key.index))
                .map(
                  (entry) => SettingsListTileEnum(
                    label: Text(entry.key.label(context)),
                    current: entry.value.label(context),
                    itemBuilder: (context) => SegmentSkip.values
                        .map(
                          (value) => ItemActionButton(
                            selected: entry.value == value,
                            label: Text(value.label(context)),
                            action: () => provider.state = ref
                                .read(videoPlayerSettingsProvider)
                                .copyWith(
                                  segmentSkipSettings: ref
                                      .read(videoPlayerSettingsProvider)
                                      .segmentSkipSettings
                                      .map(
                                        (key, currentValue) => MapEntry(key, key == entry.key ? value : currentValue),
                                      ),
                                ),
                          ),
                        )
                        .toList(),
                  ),
                )
                .toList(),
          ),
        ]),
        const SizedBox(height: 12),
        _CollapsibleSection(
          card: true,
          title: context.localized.video(1),
          subtitle: context.localized.playerSettingsVideoDesc,
          children: [
            if (!AdaptiveLayout.of(context).isDesktop && !kIsWeb)
              Column(
                children: [
                  SettingsListTile(
                    label: Text(context.localized.videoScalingFillScreenTitle),
                    subLabel: Text(context.localized.videoScalingFillScreenDesc),
                    onTap: () => provider.setFillScreen(!videoSettings.fillScreen),
                    trailing: Switch(
                      value: videoSettings.fillScreen,
                      onChanged: (value) => provider.setFillScreen(value),
                    ),
                  ),
                  AnimatedFadeSize(
                    child: videoSettings.fillScreen
                        ? SettingsMessageBox(
                            context.localized.videoScalingFillScreenNotif,
                            messageType: MessageType.warning,
                          )
                        : Container(),
                  ),
                ],
              ),
            if (pipPlatformSupported)
              SettingsListTile(
                label: Text(context.localized.pictureInPictureAutoTitle),
                subLabel: Text(context.localized.pictureInPictureSubtitle),
                onTap: () => provider.setEnablePictureInPicture(!videoSettings.enablePictureInPicture),
                trailing: Switch(
                  value: videoSettings.enablePictureInPicture,
                  onChanged: (value) => provider.setEnablePictureInPicture(value),
                ),
              ),
            SettingsListTileEnum(
              label: Text(context.localized.videoScaling),
              current: videoSettings.videoFit.label(context),
              itemBuilder: (context) => BoxFit.values
                  .map(
                    (entry) =>
                        ItemActionButton(label: Text(entry.label(context)), action: () => provider.setFitType(entry)),
                  )
                  .toList(),
            ),
            SettingsListTileEnum(
              label: _StatusIndicator(
                homeInternet: connectionState.homeInternet,
                label: Text(context.localized.homeStreamingQualityTitle),
              ),
              subLabel: Text(context.localized.homeStreamingQualityDesc),
              current: videoSettings.maxHomeBitrate.label(context),
              itemBuilder: (context) => Bitrate.values
                  .map(
                    (entry) => ItemActionButton(
                      label: Text(entry.label(context)),
                      action: () =>
                          provider.state = ref.read(videoPlayerSettingsProvider).copyWith(maxHomeBitrate: entry),
                    ),
                  )
                  .toList(),
            ),
            SettingsListTileEnum(
              label: _StatusIndicator(
                homeInternet: !connectionState.homeInternet,
                label: Text(context.localized.internetStreamingQualityTitle),
              ),
              subLabel: Text(context.localized.internetStreamingQualityDesc),
              current: videoSettings.maxInternetBitrate.label(context),
              itemBuilder: (context) => Bitrate.values
                  .map(
                    (entry) => ItemActionButton(
                      label: Text(entry.label(context)),
                      action: () =>
                          provider.state = ref.read(videoPlayerSettingsProvider).copyWith(maxInternetBitrate: entry),
                    ),
                  )
                  .toList(),
            ),
            if (!AdaptiveLayout.of(context).isDesktop && !kIsWeb && !ref.read(argumentsStateProvider).htpcMode)
              SettingsListTile(
                label: Text(context.localized.playerSettingsOrientationTitle),
                subLabel: Text(context.localized.playerSettingsOrientationDesc),
                onTap: () => showOrientationOptions(context, ref),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _CollapsibleSection(
          card: true,
          title: context.localized.playerSettingsUpNextTitle,
          subtitle: context.localized.playerSettingsUpNextDesc,
          children: [
            SettingsListTileEnum(
              label: Text(context.localized.settingsAutoNextTitle),
              subLabel: Text(context.localized.settingsAutoNextDesc),
              current: videoSettings.nextVideoType.label(context),
              itemBuilder: (context) => AutoNextType.values
                  .map(
                    (entry) => ItemActionButton(
                      label: Text(entry.label(context)),
                      action: () =>
                          provider.state = ref.read(videoPlayerSettingsProvider).copyWith(nextVideoType: entry),
                    ),
                  )
                  .toList(),
            ),
            AnimatedFadeSize(
              child: switch (videoSettings.nextVideoType) {
                AutoNextType.smart => SettingsMessageBox(AutoNextType.smart.desc(context)),
                AutoNextType.static => SettingsMessageBox(AutoNextType.static.desc(context)),
                _ => const SizedBox.shrink(),
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        _CollapsibleSection(
          card: true,
          title: context.localized.playerSettingsShortcutsGesturesTitle,
          subtitle: context.localized.playerSettingsShortcutsGesturesDesc,
          children: [
            if (userSettings != null) ...[
              SettingsListTile(
                label: Text(context.localized.skipBackLength),
                trailing: IntInputField(
                  suffix: context.localized.seconds(10),
                  controller: TextEditingController(text: userSettings.skipBackDuration.inSeconds.toString()),
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(userProvider.notifier).setBackwardSpeed(value);
                    }
                  },
                  onSubmitted: (value) {
                    if (value != null) {
                      ref.read(userProvider.notifier).setBackwardSpeed(value);
                    }
                  },
                ),
              ),
              SettingsListTile(
                label: Text(context.localized.skipForwardLength),
                trailing: IntInputField(
                  suffix: context.localized.seconds(10),
                  controller: TextEditingController(text: userSettings.skipForwardDuration.inSeconds.toString()),
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(userProvider.notifier).setForwardSpeed(value);
                    }
                  },
                  onSubmitted: (value) {
                    if (value != null) {
                      ref.read(userProvider.notifier).setForwardSpeed(value);
                    }
                  },
                ),
              ),
            ],
            if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.touch)
              ExpansionTile(
                title: Text(context.localized.keyboardShortCuts, style: Theme.of(context).textTheme.titleLarge),
                children: VideoHotKeys.values
                    .map(
                      (entry) => Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            Expanded(child: Text(entry.label(context), style: Theme.of(context).textTheme.titleMedium)),
                            Flexible(
                              child: KeyCombinationWidget(
                                currentKey: videoSettings.hotKeys[entry],
                                defaultKey: videoSettings.defaultShortCuts[entry]!,
                                onChanged: (value) => provider.setShortcuts(MapEntry(entry, value)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            if (AdaptiveLayout.inputDeviceOf(context) == InputDevice.touch) ...[
              SettingsListTile(
                label: Text(context.localized.enableDoubleTapSeekTitle),
                subLabel: Text(context.localized.enableDoubleTapSeekDesc),
                onTap: () => provider.setEnableDoubleTapSeek(!videoSettings.enableDoubleTapSeek),
                trailing: Switch(
                  value: videoSettings.enableDoubleTapSeek,
                  onChanged: (value) => provider.setEnableDoubleTapSeek(value),
                ),
              ),
              SettingsListTile(
                label: Text(context.localized.enableEdgeGesturesTitle),
                subLabel: Text(context.localized.enableEdgeGesturesDesc),
                onTap: () => provider.setEnableEdgeGestures(!videoSettings.enableEdgeGestures),
                trailing: Switch(
                  value: videoSettings.enableEdgeGestures,
                  onChanged: (value) => provider.setEnableEdgeGestures(value),
                ),
              ),
              SettingsListTile(
                label: Text(context.localized.reverseEdgeGesturesTitle),
                subLabel: Text(context.localized.reverseEdgeGesturesDesc),
                onTap: () => provider.setReverseEdgeGestures(!videoSettings.reverseEdgeGestures),
                trailing: Switch(
                  value: videoSettings.reverseEdgeGestures,
                  onChanged: (value) => provider.setReverseEdgeGestures(value),
                ),
              ),
            ],
            SettingsListTile(
              label: Text(context.localized.enableSpeedBoostTitle),
              subLabel: Text(context.localized.enableSpeedBoostDesc),
              onTap: () => provider.setEnableSpeedBoost(!videoSettings.enableSpeedBoost),
              trailing: Switch(
                value: videoSettings.enableSpeedBoost,
                onChanged: (value) => provider.setEnableSpeedBoost(value),
              ),
            ),
            if (videoSettings.enableSpeedBoost)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.localized.speedBoostRateTitle, style: Theme.of(context).textTheme.titleLarge),
                    if (context.localized.speedBoostRateDesc.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          context.localized.speedBoostRateDesc,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: FladderSlider(
                            min: 0.25,
                            max: 3.0,
                            value: videoSettings.speedBoostRate,
                            divisions: 55,
                            onChanged: (value) => provider.setSpeedBoostRate(value),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          "${videoSettings.speedBoostRate.toStringAsFixed(2)}x",
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _CollapsibleSection(
          card: true,
          title: context.localized.playerSettingsWatchTogetherTitle,
          subtitle: context.localized.playerSettingsWatchTogetherDesc,
          children: [
            SettingsListTile(
              label: Text(context.localized.syncPlayEnableCorrection),
              subLabel: Text(context.localized.syncPlayEnableCorrectionDesc),
              onTap: () => provider.setEnableSyncPlayCorrection(!videoSettings.enableSyncPlayCorrection),
              trailing: Switch(
                value: videoSettings.enableSyncPlayCorrection,
                onChanged: (value) => provider.setEnableSyncPlayCorrection(value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _CollapsibleSection(
          card: true,
          title: context.localized.advanced,
          subtitle: context.localized.playerSettingsAdvancedDesc,
          children: [
            SettingsListTile(
              label: Text(context.localized.showTechnicalInfoTitle),
              subLabel: Text(context.localized.showTechnicalInfoDesc),
              onTap: () => provider.state = ref
                  .read(videoPlayerSettingsProvider)
                  .copyWith(showTechnicalInfo: !videoSettings.showTechnicalInfo),
              trailing: Switch(
                value: videoSettings.showTechnicalInfo,
                onChanged: (value) =>
                    provider.state = ref.read(videoPlayerSettingsProvider).copyWith(showTechnicalInfo: value),
              ),
            ),
            if (PlayerOptions.available.length != 1)
              SettingsListTileEnum(
                label: Text(context.localized.playerSettingsBackendTitle),
                subLabel: Text(context.localized.playerSettingsBackendDesc),
                current: videoSettings.playerOptions == null
                    ? "${context.localized.defaultLabel} (${PlayerOptions.platformDefaults.label(context)})"
                    : videoSettings.wantedPlayer.label(context),
                itemBuilder: (context) => [
                  ItemActionButton(
                    label: Text("${context.localized.defaultLabel} (${PlayerOptions.platformDefaults.label(context)})"),
                    action: () => provider.state = ref.read(videoPlayerSettingsProvider).copyWith(playerOptions: null),
                  ),
                  ...PlayerOptions.available.map(
                    (entry) => ItemActionButton(
                      label: Text(entry.label(context)),
                      action: () =>
                          provider.state = ref.read(videoPlayerSettingsProvider).copyWith(playerOptions: entry),
                    ),
                  ),
                ],
              ),
            if (!kIsWeb && currentPlayer != PlayerOptions.nativePlayer)
              Column(
                children: [
                  SettingsListTileCheckbox(
                    label: Text(context.localized.playerSettingsAmbientBlurTitle),
                    subLabel: Text(context.localized.playerSettingsAmbientBlurDesc),
                    value: videoSettings.ambientBlur,
                    onChanged: (value) => provider.setAmbientBlur(value == true),
                  ),
                  AnimatedFadeSize(
                    child: videoSettings.ambientBlur
                        ? SettingsMessageBox(
                            context.localized.playerSettingsAmbientBlurDescWarning,
                            messageType: MessageType.warning,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            if (currentPlayer == PlayerOptions.libMPV) ...[
              SettingsLabelDivider(label: context.localized.video(1)),
              SettingsListTile(
                label: Text(context.localized.settingsPlayerVideoHWAccelTitle),
                subLabel: Text(context.localized.settingsPlayerVideoHWAccelDesc),
                onTap: () => provider.setHardwareAccel(!videoSettings.hardwareAccel),
                trailing: Switch(
                  value: videoSettings.hardwareAccel,
                  onChanged: (value) => provider.setHardwareAccel(value),
                ),
              ),
              if (rtxSuperResolutionSupported && videoSettings.hardwareAccel)
                SettingsListTile(
                  label: Text(context.localized.settingsPlayerRtxSuperResolutionTitle),
                  subLabel: Text(context.localized.settingsPlayerRtxSuperResolutionDesc),
                  onTap: () => provider.setRtxSuperResolution(!videoSettings.rtxSuperResolution),
                  trailing: Switch(
                    value: videoSettings.rtxSuperResolution,
                    onChanged: (value) => provider.setRtxSuperResolution(value),
                  ),
                ),
              if (!kIsWeb)
                SettingsListTile(
                  label: Text(context.localized.settingsPlayerNativeLibassAccelTitle),
                  subLabel: Text(context.localized.settingsPlayerNativeLibassAccelDesc),
                  onTap: () => provider.setUseLibass(!videoSettings.useLibass),
                  trailing: Switch(value: videoSettings.useLibass, onChanged: (value) => provider.setUseLibass(value)),
                ),
            ],
            if (currentPlayer == PlayerOptions.nativePlayer) ...[
              SettingsListTile(
                label: Text(context.localized.mediaTunnelingTitle),
                subLabel: Text(context.localized.mediaTunnelingDesc),
                onTap: () => provider.setMediaTunneling(!videoSettings.enableTunneling),
                trailing: Switch(
                  value: videoSettings.enableTunneling,
                  onChanged: (value) => provider.setMediaTunneling(value),
                ),
              ),
              SettingsListTile(
                label: Text(context.localized.refreshRateSwitchingTitle),
                subLabel: Text(context.localized.refreshRateSwitchingDesc),
                onTap: () => provider.setRefreshRateSwitching(!videoSettings.refreshRateSwitching),
                trailing: Switch(
                  value: videoSettings.refreshRateSwitching,
                  onChanged: (value) => provider.setRefreshRateSwitching(value),
                ),
              ),
            ],
            if (ref.read(argumentsStateProvider).leanBackMode)
              SettingsListTileEnum(
                label: Text(context.localized.playerSettingsScreensaverTitle),
                subLabel: Text(context.localized.playerSettingsScreensaverDesc),
                current: videoSettings.screensaver.label(context),
                itemBuilder: (context) => Screensaver.values
                    .map(
                      (entry) => ItemActionButton(
                        label: Text(entry.label(context)),
                        action: () => provider.setScreensaver(entry),
                      ),
                    )
                    .toList(),
              ),
            SettingsListTile(
              label: Text(context.localized.settingsPlayerCustomSubtitlesTitle),
              subLabel: Text(context.localized.settingsPlayerCustomSubtitlesDesc),
              onTap: () {
                showDialog(
                  context: context,
                  barrierDismissible: true,
                  useSafeArea: false,
                  builder: (context) => const SubtitleEditor(),
                );
              },
            ),
            if (currentPlayer == PlayerOptions.libMPV) ...[
              SettingsListTile(
                label: Text(context.localized.settingsPlayerPlayPauseFadeTitle),
                subLabel: Text(context.localized.settingsPlayerPlayPauseFadeDesc),
                onTap: () => provider.setEnablePlayPauseFade(!videoSettings.enablePlayPauseFade),
                trailing: Switch(
                  value: videoSettings.enablePlayPauseFade,
                  onChanged: (value) => provider.setEnablePlayPauseFade(value),
                ),
              ),
              SettingsListTile(
                label: Text(context.localized.settingsPlayerBufferSizeTitle),
                subLabel: Text(context.localized.settingsPlayerBufferSizeDesc),
                trailing: IntInputField(
                  // "{size} Mo" with an empty size leaves the localised unit.
                  suffix: context.localized.sizeMegabytes('').trim(),
                  controller: TextEditingController(text: videoSettings.bufferSize.toString()),
                  onSubmitted: (value) {
                    if (value != null) {
                      provider.setBufferSize(value);
                    }
                  },
                ),
              ),
              SettingsLabelDivider(label: context.localized.audio(1)),
            ],
            SettingsListTile(
              label: Text(context.localized.playerSettingsReplayGainTitle),
              subLabel: Text(context.localized.playerSettingsReplayGainDesc),
              onTap: () => provider.setEnableReplayGain(!videoSettings.enableReplayGain),
              trailing: Switch(
                value: videoSettings.enableReplayGain,
                onChanged: (value) => provider.setEnableReplayGain(value),
              ),
            ),
            if (videoSettings.enableReplayGain)
              SettingsListTileEnum(
                label: Text(context.localized.playerSettingsReplayGainLevelTitle),
                subLabel: Text(context.localized.playerSettingsReplayGainLevelDesc),
                current: videoSettings.replayGainVolumeLevel.label(context),
                itemBuilder: (context) => ReplayGainVolumeLevel.values
                    .map(
                      (entry) => ItemActionButton(
                        label: Text(entry.label(context)),
                        action: () => provider.setReplayGainVolumeLevel(entry),
                      ),
                    )
                    .toList(),
              ),
            if (currentPlayer == PlayerOptions.libMPV && crossfadeSupported)
              SettingsListTile(
                label: Text(context.localized.settingsPlayerCrossfadeTitle),
                subLabel: Text(context.localized.settingsPlayerCrossfadeDesc),
                onTap: () => provider.setEnableCrossfade(!videoSettings.enableCrossfade),
                trailing: Switch(
                  value: videoSettings.enableCrossfade,
                  onChanged: (value) => provider.setEnableCrossfade(value),
                ),
              ),
            if (currentPlayer == PlayerOptions.libMPV && crossfadeSupported && videoSettings.enableCrossfade)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.localized.settingsPlayerCrossfadeDurationTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        context.localized.settingsPlayerCrossfadeDurationDesc,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: FladderSlider(
                            min: 200,
                            max: 3000,
                            value: videoSettings.crossfadeDurationMs.toDouble(),
                            divisions: 28,
                            onChanged: (value) => provider.setCrossfadeDurationMs(value.round()),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('${videoSettings.crossfadeDurationMs} ms', style: Theme.of(context).textTheme.bodyLarge),
                      ],
                    ),
                  ],
                ),
              ),
            if (currentPlayer == PlayerOptions.libMDK)
              SettingsListTile(
                label: Text(context.localized.advancedVideoOptionsTitle),
                subLabel: Text(context.localized.advancedVideoOptionsDesc),
                onTap: () {
                  provider.setEnableAdvancedVideoOptions(!videoSettings.enableAdvancedVideoOptions);
                  ref.read(videoPlayerProvider.notifier).init();
                },
                trailing: Switch(
                  value: videoSettings.enableAdvancedVideoOptions,
                  onChanged: (value) {
                    provider.setEnableAdvancedVideoOptions(value);
                    ref.read(videoPlayerProvider.notifier).init();
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ...buildBookReadingSettings(context, ref),
      ],
    );
  }
}

/// A titled group of settings, collapsed until opened. With [card], it is drawn as its own settings card.
class _CollapsibleSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final bool card;

  const _CollapsibleSection({required this.title, this.subtitle, required this.children, this.card = false});

  @override
  Widget build(BuildContext context) {
    final tile = ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(title, style: card ? Theme.of(context).textTheme.titleLarge : null),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      children: children,
    );
    if (!card) {
      return tile;
    }
    return SettingsListChild(isFirst: true, isLast: true, child: tile);
  }
}

class _StatusIndicator extends StatelessWidget {
  final bool homeInternet;
  final Widget label;
  const _StatusIndicator({required this.homeInternet, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (homeInternet) ...[
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(child: label),
      ],
    );
  }
}
