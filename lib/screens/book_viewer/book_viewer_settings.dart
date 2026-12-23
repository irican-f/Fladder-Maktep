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

Future<void> showBookViewerSettings(BuildContext context) async {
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
          ReaderChoice(
            autofocus: true,
            label: l10n.bookReaderMode,
            values: {for (final mode in BookReadingMode.values) mode: bookModeLabel(l10n, mode)},
            selected: ref.watch(currentBookReadingModeProvider),
            onSelected: (mode) {
              final series = ref.read(bookViewerProvider).series;
              if (series != null) {
                ref.read(bookReadingModesProvider.notifier).choose(series, mode);
              }
            },
          ),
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
