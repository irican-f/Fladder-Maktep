import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_texts.dart';
import 'package:fladder/screens/book_viewer/reader_choice.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/fladder_slider.dart';
import 'package:fladder/widgets/shared/modal_side_sheet.dart';
import 'package:fladder/widgets/shared/tv_focus_card.dart';

Future<void> showBookViewerSettings(
  BuildContext context,
) async {
  if (AdaptiveLayout.of(context).isDesktop) {
    return showModalSideSheet(context, content: const BookViewerSettingsScreen());
  } else {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => const BookViewerSettingsScreen(),
    );
  }
}

class BookViewerSettingsScreen extends ConsumerWidget {
  const BookViewerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(bookViewerSettingsProvider);
    final notifier = ref.read(bookViewerSettingsProvider.notifier);
    final l10n = context.localized;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.bookReaderSettings, style: Theme.of(context).textTheme.titleLarge),
          const Divider(),
          const SizedBox(height: 8),
          const _ReadingMode(),
          const SizedBox(height: 20),
          ReaderChoice(
            label: l10n.bookReaderInitialZoom,
            values: {
              InitZoomState.contained: l10n.bookReaderZoomContained,
              InitZoomState.covered: l10n.bookReaderZoomCovered,
            },
            selected: settings.initZoomState,
            onSelected: (zoom) => notifier.update((state) => state.copyWith(initZoomState: zoom)),
          ),
          const SizedBox(height: 12),
          _SwitchRow(
            label: l10n.bookReaderDoubleTapZoom,
            value: settings.doubleTapZoom,
            onChanged: (value) => notifier.update((state) => state.copyWith(doubleTapZoom: value)),
          ),
          _SwitchRow(
            label: l10n.bookReaderTapSides,
            value: settings.tapSides,
            onChanged: (value) => notifier.update((state) => state.copyWith(tapSides: value)),
          ),
          _SwitchRow(
            label: l10n.bookReaderLockWhenZoomed,
            value: settings.disableScrollOnZoom,
            onChanged: (value) => notifier.update((state) => state.copyWith(disableScrollOnZoom: value)),
          ),
          _SwitchRow(
            label: l10n.bookReaderRememberZoom,
            value: settings.cachePageZoom,
            onChanged: (value) => notifier.update((state) => state.copyWith(cachePageZoom: value)),
          ),
          _SwitchRow(
            label: l10n.bookReaderKeepZoom,
            value: settings.keepPageZoom,
            onChanged: (value) => notifier.update((state) => state.copyWith(keepPageZoom: value)),
          ),
          if (!AdaptiveLayout.of(context).isDesktop && !kIsWeb)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                spacing: 12,
                children: [
                  Text(l10n.bookReaderBrightness),
                  Flexible(
                    child: Opacity(
                      opacity: settings.screenBrightness == null ? 0.5 : 1,
                      child: FladderSlider(
                        value: settings.screenBrightness ?? 1.0,
                        min: 0,
                        max: 1,
                        onChanged: notifier.setScreenBrightness,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => notifier.setScreenBrightness(null),
                    icon: Opacity(
                      opacity: settings.screenBrightness != null ? 0.5 : 1,
                      child: Icon(Icons.brightness_auto_rounded, color: Theme.of(context).colorScheme.primary),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The mode of this series, and its link with the default of its type.
class _ReadingMode extends ConsumerStatefulWidget {
  const _ReadingMode();

  @override
  ConsumerState<_ReadingMode> createState() => _ReadingModeState();
}

class _ReadingModeState extends ConsumerState<_ReadingMode> {
  final FocusNode _modes = FocusNode(canRequestFocus: false, skipTraversal: true);

  @override
  void dispose() {
    _modes.dispose();
    super.dispose();
  }

  /// The row that was pressed goes away: a remote must not be left without a place.
  void _follow(String series) {
    _modes.traversalDescendants.firstOrNull?.requestFocus();
    ref.read(bookReadingModesProvider.notifier).follow(series);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final mode = ref.watch(currentBookReadingModeProvider);
    final choices = ref.watch(bookReadingModesProvider);
    final notifier = ref.read(bookReadingModesProvider.notifier);
    final (series, type) = ref.watch(bookViewerProvider.select((value) => (value.series, value.type)));
    final isTypeDefault = choices.ofType(type) == mode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Focus(
          focusNode: _modes,
          canRequestFocus: false,
          skipTraversal: true,
          child: ReaderChoice(
            autofocus: true,
            label: l10n.bookReaderMode,
            values: {for (final mode in BookReadingMode.values) mode: bookModeLabel(l10n, mode)},
            selected: mode,
            // Pressing the mode already followed is not a choice.
            onSelected: (value) => series == null || value == mode ? null : notifier.choose(series, value),
          ),
        ),
        const SizedBox(height: 8),
        if (type != null)
          _ActionRow(
            icon: isTypeDefault ? Icons.check_rounded : Icons.done_all_rounded,
            label: l10n.bookReadingUseForType(type.name),
            detail: l10n.bookReadingSeriesKeep,
            onTap: () {
              notifier.chooseForType(type, mode);
              if (series != null) {
                notifier.follow(series);
              }
            },
          ),
        if (series != null && choices.series.containsKey(series))
          _ActionRow(
            icon: Icons.undo_rounded,
            label: l10n.bookReadingFollowType(type?.name ?? ''),
            detail: bookModeLabel(l10n, choices.ofType(type)),
            onTap: () => _follow(series),
          ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.label, required this.detail, required this.onTap});

  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TvFocusCard(
      margin: const EdgeInsets.symmetric(vertical: 2),
      color: Colors.transparent,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          spacing: 12,
          children: [
            Icon(icon, size: 20, color: theme.colorScheme.primary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  Text(detail, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The whole row toggles; the switch itself takes no focus.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => TvFocusCard(
    margin: const EdgeInsets.symmetric(vertical: 2),
    color: Colors.transparent,
    onTap: () => onChanged(!value),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          ExcludeFocus(
            child: Switch(value: value, onChanged: onChanged),
          ),
        ],
      ),
    ),
  );
}
