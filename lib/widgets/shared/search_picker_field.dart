import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/util/localization_helper.dart';

const _accents = {
  'a': 'àáâãäåā',
  'c': 'çćč',
  'e': 'èéêëēě',
  'i': 'ìíîïī',
  'n': 'ñń',
  'o': 'òóôõöøō',
  'u': 'ùúûüū',
  'y': 'ýÿ',
  's': 'š',
  'z': 'ž',
};
final _fold = {
  for (final entry in _accents.entries)
    for (final char in entry.value.split('')) char: entry.key,
};

/// Lower case without accents: "Éloïse" → "eloise".
String foldAccents(String text) => text.toLowerCase().split('').map((char) => _fold[char] ?? char).join();

/// The first [limit] of [options] whose [label] contains [query], ignoring case and accents.
List<T> matchOptions<T>(Iterable<T> options, String query, String Function(T) label, {int limit = 8}) {
  final needle = foldAccents(query.trim());
  if (needle.isEmpty) return const [];
  return options.where((option) => foldAccents(label(option)).contains(needle)).take(limit).toList();
}

/// One dropdown row: [value] null is the "no results" row.
class _Row<T> {
  final T? value;
  const _Row(this.value);
}

/// A text field that searches as you type and shows the matches in a dropdown under it.
/// Picking one calls [onPicked], clears the field and keeps the focus for the next pick.
class SearchPickerField<T extends Object> extends StatefulWidget {
  final Future<List<T>> Function(String query) search;
  final String Function(T option) title;
  final String? Function(T option)? subtitle;
  final Widget? Function(T option)? leading;

  /// Already chosen: shown with a check and not pickable again.
  final bool Function(T option)? isChosen;
  final ValueChanged<T> onPicked;
  final String? labelText;
  final Duration debounce;

  const SearchPickerField({
    required this.search,
    required this.title,
    required this.onPicked,
    this.subtitle,
    this.leading,
    this.isChosen,
    this.labelText,
    this.debounce = const Duration(milliseconds: 300),
    super.key,
  });

  @override
  State<SearchPickerField<T>> createState() => _SearchPickerFieldState<T>();
}

class _SearchPickerFieldState<T extends Object> extends State<SearchPickerField<T>> {
  final controller = TextEditingController();
  final focusNode = FocusNode();
  int generation = 0;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    // Leaving the field without a pick drops what was typed.
    focusNode.addListener(() {
      if (!focusNode.hasFocus) controller.clear();
    });
  }

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  bool _chosen(T value) => widget.isChosen?.call(value) ?? false;

  Future<Iterable<_Row<T>>> _options(TextEditingValue value) async {
    final current = ++generation;
    final query = value.text.trim();
    if (query.isEmpty) {
      if (loading) setState(() => loading = false);
      return const [];
    }
    await Future.delayed(widget.debounce);
    // A newer keystroke took over; RawAutocomplete drops this result anyway.
    if (current != generation || !mounted) return const [];
    setState(() => loading = true);
    try {
      final results = await widget.search(query);
      return results.isEmpty ? [_Row<T>(null)] : results.map(_Row<T>.new);
    } catch (_) {
      return [_Row<T>(null)];
    } finally {
      if (current == generation && mounted) setState(() => loading = false);
    }
  }

  void _picked(_Row<T> row) {
    final value = row.value;
    if (value == null || _chosen(value)) return;
    widget.onPicked(value);
    // After RawAutocomplete's own selection handling, so the clear refreshes the options.
    scheduleMicrotask(() {
      controller.clear();
      focusNode.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RawAutocomplete<_Row<T>>(
      textEditingController: controller,
      focusNode: focusNode,
      optionsBuilder: _options,
      // The field keeps what was typed; _picked clears it.
      displayStringForOption: (_) => controller.text,
      onSelected: _picked,
      optionsViewOpenDirection: OptionsViewOpenDirection.mostSpace,
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        // Escape with text clears it, which also closes the dropdown; on an empty field it goes on (closes the dialog).
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape || controller.text.isEmpty) {
            return KeyEventResult.ignored;
          }
          controller.clear();
          return KeyEventResult.handled;
        },
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          onSubmitted: (_) => onSubmitted(),
          decoration: InputDecoration(
            labelText: widget.labelText,
            prefixIcon: const Icon(IconsaxPlusLinear.search_normal_1),
            suffixIcon: loading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : null,
          ),
        ),
      ),
      // RawAutocomplete aligns this to the field, above or below.
      optionsViewBuilder: (context, onSelected, options) => Material(
        elevation: 4,
        shape: theme.popupMenuTheme.shape,
        color: theme.popupMenuTheme.color,
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          // ponytail: every row is built (8 at most) so the keyboard highlight can scroll to rows off screen;
          // a lazy ListView.builder never builds them, so ensureVisible never runs.
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            shrinkWrap: true,
            children: List.generate(
              options.length,
              (index) => Builder(
                builder: (context) {
                  final value = options.elementAt(index).value;
                  if (value == null) {
                    return ListTile(dense: true, title: Text(context.localized.noResults));
                  }
                  final chosen = _chosen(value);
                  final subtitle = widget.subtitle?.call(value);
                  final highlighted = AutocompleteHighlightedOption.of(context) == index;
                  if (highlighted) {
                    SchedulerBinding.instance.addPostFrameCallback((_) {
                      if (context.mounted) Scrollable.ensureVisible(context, alignment: 0.5);
                    });
                  }
                  return ListTile(
                    selected: highlighted,
                    selectedTileColor: theme.colorScheme.onSurface.withValues(alpha: 0.08),
                    enabled: !chosen,
                    leading: widget.leading?.call(value),
                    title: Text(widget.title(value), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: subtitle == null ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: chosen ? const Icon(IconsaxPlusLinear.tick_circle) : null,
                    onTap: () => onSelected(options.elementAt(index)),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
