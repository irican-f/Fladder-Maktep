import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/util/localization_helper.dart';

/// "Français" or "Anglais", in full: the same series can be listed in both, on two cards.
class BookLanguageBadge extends StatelessWidget {
  final BookLanguage language;
  const BookLanguageBadge(this.language, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          language.label(context.localized),
          maxLines: 1,
          style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer),
        ),
      ),
    );
  }
}
