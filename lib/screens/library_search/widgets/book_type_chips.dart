import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/library_search/library_search_model.dart';
import 'package:fladder/providers/library_search_provider.dart';
import 'package:fladder/screens/jellybot/widgets/scroll_hint_row.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';

/// Tout · Manga · BD…: the types of a books library, one or several at once. Nothing elsewhere, or when no book has a
/// type.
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
    final types = tags.bookTypes;
    if (types.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = context.localized;
    final selected = tags.selectedBookTypes;
    return Semantics(
      container: true,
      label: l10n.type(1),
      child: FocusTraversalGroup(
        child: ScrollHintRow(
          spacing: 8,
          children: [
            if (AdaptiveLayout.viewSizeOf(context) != ViewSize.phone)
              ExcludeSemantics(
                child: Text(
                  l10n.type(1),
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
            _TypeChip(
              label: l10n.jellybotAddTabAll,
              selected: selected.isEmpty,
              onPressed: () => onChanged(tags.clearBookTypes()),
            ),
            for (final type in types)
              _TypeChip(
                label: type.label(l10n),
                selected: selected.contains(type),
                onPressed: () => onChanged(tags.toggleBookType(type)),
              ),
          ],
        ),
      ),
    );
  }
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
