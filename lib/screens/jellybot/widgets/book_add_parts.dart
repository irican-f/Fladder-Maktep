import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/util/book_texts.dart';
import 'package:fladder/util/localization_helper.dart';

/// Under a book's meta line in the Ajouter grid: "3 tomes sur le serveur". Nothing when none is.
class BookStatusLine extends StatelessWidget {
  final AddBookDto book;
  const BookStatusLine({required this.book, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = bookOnServerText(context.localized, book);
    return text == null
        ? const SizedBox.shrink()
        : Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.tertiary));
  }
}

/// The confirm sheet's text for a book: what the server has, that the next ones follow, when it is ready.
/// How many there are is in the meta line above.
class BookConfirmBody extends ConsumerWidget {
  final AddTitleDto title;
  final AddBookDto book;
  const BookConfirmBody({required this.title, required this.book, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final style = Theme.of(context).textTheme.bodyLarge;
    final onServer = bookOnServerText(l10n, book);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        if (onServer != null) Text(onServer, style: style),
        if (book.unknownContent == true)
          Text(
            // Only admins know the sites: no request for the others.
            title.versions?.isNotEmpty == true &&
                    listsOnlyChapters(title, ref.watch(jellybotProvidersProvider).value ?? const [])
                ? l10n.bookUnknownChapters
                : l10n.bookUnknownContent,
            style: style,
          ),
        if (book.fromPacks == true) Text(l10n.bookFromPacks, style: style),
        // Without a number there may be no next one.
        if ((book.tomes ?? 0) + (book.chapters ?? 0) > 0) Text(l10n.bookAddNextOnes, style: style),
        Text(l10n.bookAddConfirmBody, style: style),
      ],
    );
  }
}

/// After an add where some sites failed: how many, and for admins which ones and why. Nothing when none did.
class BookFailedSites extends ConsumerWidget {
  final AddBookResultDto result;
  const BookFailedSites({required this.result, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failed = result.failed ?? 0;
    if (failed == 0) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final isAdmin = ref.watch(userProvider.select((user) => user?.policy?.isAdministrator ?? false));
    final sites = (result.sites ?? const <AddBookSiteDto>[]).where((site) => site.outcome == AddBookOutcome.failed);
    return Column(
      spacing: 4,
      children: [
        Text(context.localized.bookAddSitesFailed(failed), textAlign: TextAlign.center, style: style),
        if (isAdmin)
          for (final site in sites)
            Text([?site.providerName, ?site.error].join(' : '), textAlign: TextAlign.center, style: style),
      ],
    );
  }
}
