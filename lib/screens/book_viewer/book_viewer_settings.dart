import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/providers/book_reading_mode_provider.dart';
import 'package:fladder/providers/book_viewer_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/screens/book_viewer/book_viewer_texts.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/enum_selection.dart';
import 'package:fladder/widgets/shared/fladder_slider.dart';
import 'package:fladder/widgets/shared/item_actions.dart';
import 'package:fladder/widgets/shared/modal_side_sheet.dart';

Future<void> showBookViewerSettings(BuildContext context) async {
  if (AdaptiveLayout.of(context).isDesktop) {
    return showModalSideSheet(context, content: const BookViewerSettingsScreen());
  } else {
    return showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => const BookViewerSettingsScreen(),
    );
  }
}

class BookViewerSettingsScreen extends ConsumerWidget {
  const BookViewerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(bookViewerSettingsProvider);
    final l10n = context.localized;
    String zoomLabel(InitZoomState zoom) => switch (zoom) {
      InitZoomState.contained => l10n.bookReaderZoomContained,
      InitZoomState.covered => l10n.bookReaderZoomCovered,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(l10n.bookReaderSettings, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        const Divider(),
        if (!AdaptiveLayout.of(context).isDesktop && !kIsWeb) ...{
          ListTile(
            title: Row(
              children: [
                Text(l10n.bookReaderBrightness),
                Flexible(
                  child: Opacity(
                    opacity: settings.screenBrightness == null ? 0.5 : 1,
                    child: FladderSlider(
                      value: settings.screenBrightness ?? 1.0,
                      min: 0,
                      max: 1,
                      onChanged: (value) => ref.read(bookViewerSettingsProvider.notifier).setScreenBrightness(value),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => ref.read(bookViewerSettingsProvider.notifier).setScreenBrightness(null),
                  icon: Opacity(
                    opacity: settings.screenBrightness != null ? 0.5 : 1,
                    child: Icon(Icons.brightness_auto_rounded, color: Theme.of(context).colorScheme.primary),
                  ),
                ),
              ],
            ),
          ),
        },
        ListTile(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: EnumSelection(
                  label: Text(l10n.bookReaderMode),
                  current: bookModeLabel(l10n, ref.watch(currentBookReadingModeProvider)),
                  itemBuilder: (context) => BookReadingMode.values
                      .map(
                        (value) => ItemActionButton(
                          label: Text(bookModeLabel(l10n, value)),
                          action: () {
                            final series = ref.read(bookViewerProvider).series;
                            if (series != null) {
                              ref.read(bookReadingModesProvider.notifier).choose(series, value);
                            }
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
        ListTile(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: EnumSelection(
                  label: Text(l10n.bookReaderInitialZoom),
                  current: zoomLabel(settings.initZoomState),
                  itemBuilder: (context) => InitZoomState.values
                      .map(
                        (value) => ItemActionButton(
                          label: Text(zoomLabel(value)),
                          action: () => ref
                              .read(bookViewerSettingsProvider.notifier)
                              .update((state) => state.copyWith(initZoomState: value)),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
        ListTile(
          onTap: () => ref
              .read(bookViewerSettingsProvider.notifier)
              .update((state) => state.copyWith(disableScrollOnZoom: !settings.disableScrollOnZoom)),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(flex: 3, child: Text(l10n.bookReaderLockWhenZoomed)),
              const Spacer(),
              ReaderSwitch(
                value: settings.disableScrollOnZoom,
                onChanged: (value) => ref
                    .read(bookViewerSettingsProvider.notifier)
                    .update((state) => state.copyWith(disableScrollOnZoom: value)),
              ),
            ],
          ),
        ),
        ListTile(
          onTap: () => ref
              .read(bookViewerSettingsProvider.notifier)
              .update((state) => state.copyWith(cachePageZoom: !settings.cachePageZoom)),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(flex: 3, child: Text(l10n.bookReaderRememberZoom)),
              const Spacer(),
              ReaderSwitch(
                value: settings.cachePageZoom,
                onChanged: (value) => ref
                    .read(bookViewerSettingsProvider.notifier)
                    .update((incoming) => incoming.copyWith(cachePageZoom: value)),
              ),
            ],
          ),
        ),
        ListTile(
          onTap: () => ref
              .read(bookViewerSettingsProvider.notifier)
              .update((state) => state.copyWith(keepPageZoom: !settings.keepPageZoom)),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(flex: 3, child: Text(l10n.bookReaderKeepZoom)),
              const Spacer(),
              ReaderSwitch(
                value: settings.keepPageZoom,
                onChanged: (value) => ref
                    .read(bookViewerSettingsProvider.notifier)
                    .update((incoming) => incoming.copyWith(keepPageZoom: value)),
              ),
            ],
          ),
        ),
        SizedBox(height: MediaQuery.of(context).padding.bottom),
      ],
    );
  }
}

/// The row around it already takes the remote's focus and toggles it.
class ReaderSwitch extends StatelessWidget {
  const ReaderSwitch({required this.value, required this.onChanged, super.key});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: Switch(value: value, onChanged: onChanged),
  );
}
