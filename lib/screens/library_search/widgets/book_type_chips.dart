import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/screens/jellybot/widgets/scroll_hint_row.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';

/// Tout · Manga · BD… and Toutes · Français · Anglais: the types and languages of a books library, one or several at
/// once. Nothing elsewhere; no types when no book has one, no languages when there is only one.
class LibraryBookTypes extends ConsumerWidget {
  final Key uniqueKey;
  const LibraryBookTypes({required this.uniqueKey, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = librarySearchProvider(uniqueKey);
    if (!ref.watch(provider.select((value) => value.isBooksLibrary))) {
      return const SizedBox.shrink();
    }
    return BookTypeChips(
      tags: ref.watch(provider.select((value) => value.filters.tags)),
      onChanged: ref.read(provider.notifier).setTags,
    );
  }
}

class BookTypeChips extends StatelessWidget {
  /// The library's tag filter.
  final Map<String, bool> tags;
  final ValueChanged<Map<String, bool>> onChanged;
  const BookTypeChips({required this.tags, required this.onChanged, super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final types = tags.bookTypes;
    final languages = tags.bookLanguages;
    final selectedTypes = tags.selectedBookTypes;
    final selectedLanguages = tags.selectedBookLanguages;
    return Wrap(
      spacing: 32,
      children: [
        if (types.isNotEmpty)
          _ChipRow(
            label: l10n.type(1),
            children: [
              _TypeChip(
                label: l10n.jellybotAddTabAll,
                selected: selectedTypes.isEmpty,
                onPressed: () => onChanged(tags.clearBookTags<BookType>()),
              ),
              for (final type in types) _chip(l10n, type, selectedTypes.contains(type)),
            ],
          ),
        // A single one selected by a link must be shown, to be removed.
        if (languages.length > 1 || selectedLanguages.isNotEmpty)
          _ChipRow(
            label: l10n.bookLanguage,
            children: [
              _TypeChip(
                label: l10n.bookLanguageAll,
                selected: selectedLanguages.isEmpty,
                onPressed: () => onChanged(tags.clearBookTags<BookLanguage>()),
              ),
              for (final language in languages) _chip(l10n, language, selectedLanguages.contains(language)),
            ],
          ),
      ],
    );
  }

  Widget _chip(AppLocalizations l10n, BookTag tag, bool selected) =>
      _TypeChip(label: tag.label(l10n), selected: selected, onPressed: () => onChanged(tags.toggleBookTag(tag)));
}

class _ChipRow extends StatelessWidget {
  final String label;
  final List<Widget> children;
  const _ChipRow({required this.label, required this.children});

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    child: FocusTraversalGroup(
      child: ScrollHintRow(
        spacing: 8,
        children: [
          if (AdaptiveLayout.viewSizeOf(context) != ViewSize.phone)
            ExcludeSemantics(
              child: Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ),
          ...children,
        ],
      ),
    ),
  );
}

class _TypeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onPressed;
  const _TypeChip({required this.label, required this.selected, required this.onPressed});

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    // A chip cut at the edge comes into view, with a remote as with a finger.
    onFocusChange: (focused) {
      if (focused) {
        context.ensureVisible();
      }
    },
    child: FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      // The ring of the other controls of the page: the chip's own focus tint can't be seen from a couch. Outside, so
      // that the next chips don't move.
      side: WidgetStateBorderSide.resolveWith((states) {
        final scheme = Theme.of(context).colorScheme;
        return states.contains(WidgetState.focused)
            ? BorderSide(width: 3, color: scheme.onPrimaryContainer, strokeAlign: BorderSide.strokeAlignOutside)
            : BorderSide(color: selected ? scheme.primary : scheme.outlineVariant);
      }),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: (_) {
        onPressed();
        context.ensureVisible();
      },
    ),
  );
}
