import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/books/epub/epub_book.dart';
import 'package:fladder/models/books/epub/epub_reader_settings.dart';
import 'package:fladder/providers/epub_reader_provider.dart';
import 'package:fladder/screens/shared/default_title_bar.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/modal_side_sheet.dart';
import 'package:fladder/widgets/shared/tv_focus_card.dart';

/// Where the reader is, for display.
typedef EpubReadingStatus = ({double fraction, int tocIndex});

/// Bars above and below the text.
class EpubReaderControls extends StatelessWidget {
  final String title;
  final EpubBook book;
  final ValueListenable<EpubReadingStatus> status;

  /// The button that gets the focus when a remote opens the controls.
  final FocusNode firstFocus;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<EpubLocation> onOpen;

  const EpubReaderControls({
    required this.title,
    required this.book,
    required this.status,
    required this.firstFocus,
    required this.onPrevious,
    required this.onNext,
    required this.onOpen,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final padding = MediaQuery.viewPaddingOf(context);
    final bar = theme.colorScheme.surfaceContainer.withValues(alpha: 0.97);
    return Column(
      children: [
        Material(
          color: bar,
          child: Padding(
            padding: EdgeInsets.fromLTRB(padding.left + 8, padding.top + 4, padding.right + 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (AdaptiveLayout.of(context).isDesktop) DefaultTitleBar(brightness: theme.brightness),
                Row(
                  children: [
                    const BackButton(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: theme.textTheme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ValueListenableBuilder(
                            valueListenable: status,
                            builder: (context, value, _) => value.tocIndex < 0
                                ? const SizedBox.shrink()
                                : Text(
                                    book.toc[value.tocIndex].title,
                                    style: theme.textTheme.bodyMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        Material(
          color: bar,
          child: Padding(
            padding: EdgeInsets.fromLTRB(padding.left + 8, 8, padding.right + 8, padding.bottom + 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: onPrevious,
                  tooltip: context.localized.bookEpubPreviousSection,
                  icon: const Icon(IconsaxPlusLinear.arrow_left_1),
                ),
                if (book.toc.isNotEmpty)
                  IconButton(
                    focusNode: firstFocus,
                    onPressed: () => showEpubToc(context, book: book, current: status.value.tocIndex, onOpen: onOpen),
                    tooltip: context.localized.bookEpubToc,
                    icon: const Icon(Icons.format_list_bulleted_rounded),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ValueListenableBuilder(
                      valueListenable: status,
                      builder: (context, value, _) => Row(
                        children: [
                          Expanded(
                            child: ExcludeSemantics(
                              child: LinearProgressIndicator(
                                value: value.fraction,
                                minHeight: 6,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            context.localized.bookEpubPercent((value.fraction * 100).floor()),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  focusNode: book.toc.isEmpty ? firstFocus : null,
                  onPressed: () => showEpubDisplaySettings(context),
                  tooltip: context.localized.bookEpubDisplay,
                  icon: const Icon(Icons.text_fields_rounded),
                ),
                IconButton(
                  onPressed: onNext,
                  tooltip: context.localized.bookEpubNextSection,
                  icon: const Icon(IconsaxPlusLinear.arrow_right_3),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _showSheet(BuildContext context, {required String title, required Widget child}) {
  if (AdaptiveLayout.of(context).isDesktop) {
    return showModalSideSheet(context, header: Text(title), content: child);
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          Flexible(child: child),
        ],
      ),
    ),
  );
}

Future<void> showEpubToc(
  BuildContext context, {
  required EpubBook book,
  required int current,
  required ValueChanged<EpubLocation> onOpen,
}) => _showSheet(
  context,
  title: context.localized.bookEpubToc,
  child: _Toc(book: book, current: current, onOpen: onOpen),
);

class _Toc extends StatefulWidget {
  final EpubBook book;
  final int current;
  final ValueChanged<EpubLocation> onOpen;
  const _Toc({required this.book, required this.current, required this.onOpen});

  @override
  State<_Toc> createState() => _TocState();
}

class _TocState extends State<_Toc> {
  /// Two lines of text, whatever the system text size.
  late final double _rowHeight = 8 + MediaQuery.textScalerOf(context).scale(48);
  late final _scroll = ScrollController(
    initialScrollOffset: widget.current > 2 ? (widget.current - 2) * _rowHeight : 0,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final focused = widget.current < 0 ? 0 : widget.current;
    return ListView.builder(
      controller: _scroll,
      shrinkWrap: widget.book.toc.length < 30,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      itemExtent: _rowHeight,
      itemCount: widget.book.toc.length,
      itemBuilder: (context, index) {
        final entry = widget.book.toc[index];
        final isCurrent = index == widget.current;
        return TvFocusCard(
          autofocus: index == focused,
          margin: const EdgeInsets.symmetric(vertical: 2),
          color: isCurrent ? theme.colorScheme.secondaryContainer : Colors.transparent,
          onTap: () {
            Navigator.of(context).pop();
            widget.onOpen(entry.target);
          },
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: 12 + 16.0 * entry.depth.clamp(0, 5), end: 12),
              child: Text(
                entry.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: isCurrent ? theme.colorScheme.onSecondaryContainer : theme.colorScheme.onSurface,
                  fontWeight: isCurrent ? FontWeight.bold : null,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> showEpubDisplaySettings(BuildContext context) =>
    _showSheet(context, title: context.localized.bookEpubDisplay, child: const _DisplaySettings());

class _DisplaySettings extends ConsumerWidget {
  const _DisplaySettings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final settings = ref.watch(epubReaderPreferencesProvider);
    final change = ref.read(epubReaderPreferencesProvider.notifier).change;
    void resize(int step) => change(settings.copyWith(fontSize: settings.fontSize + step));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.bookEpubTextSize, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          // Never disabled: a remote would lose its place on reaching the last size.
          Row(
            children: [
              IconButton.filledTonal(
                autofocus: AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad,
                onPressed: () => resize(-EpubReaderSettings.fontSizeStep),
                tooltip: l10n.bookEpubSmallerText,
                icon: const Icon(IconsaxPlusLinear.minus),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  '${settings.fontSize}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton.filledTonal(
                onPressed: () => resize(EpubReaderSettings.fontSizeStep),
                tooltip: l10n.bookEpubLargerText,
                icon: const Icon(IconsaxPlusLinear.add),
              ),
            ],
          ),
          _Choice(
            label: l10n.bookEpubColors,
            values: {
              EpubColors.light: l10n.bookEpubLight,
              EpubColors.sepia: l10n.bookEpubSepia,
              EpubColors.dark: l10n.bookEpubDark,
            },
            selected: settings.colors,
            onSelected: (value) => change(settings.copyWith(colors: value)),
          ),
          _Choice(
            label: l10n.bookEpubMargins,
            values: {
              EpubMargins.small: l10n.bookEpubMarginSmall,
              EpubMargins.medium: l10n.bookEpubMarginMedium,
              EpubMargins.large: l10n.bookEpubMarginLarge,
            },
            selected: settings.margins,
            onSelected: (value) => change(settings.copyWith(margins: value)),
          ),
        ],
      ),
    );
  }
}

class _Choice<T> extends StatelessWidget {
  final String label;
  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onSelected;
  const _Choice({required this.label, required this.values, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 20),
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: value, value: name) in values.entries)
              Semantics(
                selected: value == selected,
                child: TvFocusCard(
                  margin: EdgeInsets.zero,
                  color: value == selected ? colors.primary : colors.surfaceContainerHighest,
                  onTap: () => onSelected(value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text(name, style: TextStyle(color: value == selected ? colors.onPrimary : colors.onSurface)),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
