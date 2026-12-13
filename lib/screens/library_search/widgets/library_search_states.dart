import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/library_search/library_search_status.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/seerr/seerr_models.dart';
import 'package:fladder/util/localization_helper.dart';

/// The library/search screen's non-result states (spec §6, States), as one sliver.
class LibrarySearchStateSliver extends StatelessWidget {
  final LibrarySearchStatus status;
  final String query;
  final String libraryName;
  final ValueChanged<String> onSearch;
  final VoidCallback onClearFilters;
  final VoidCallback onRetry;

  /// "Demander « X »"; the button is hidden while null.
  final ValueChanged<String>? onRequest;

  const LibrarySearchStateSliver({
    required this.status,
    required this.query,
    required this.libraryName,
    required this.onSearch,
    required this.onClearFilters,
    required this.onRetry,
    this.onRequest,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    return switch (status) {
      LibrarySearchStatus.idle => SliverToBoxAdapter(child: RecentSearches(onSearch: onSearch)),
      LibrarySearchStatus.loading => const _SkeletonGrid(),
      LibrarySearchStatus.noMatchFilters => _Message(
        text: l10n.noTitlesForFilters,
        actions: [FilledButton.tonal(onPressed: onClearFilters, child: Text(l10n.clearFilters))],
      ),
      LibrarySearchStatus.notOnServer => _NotOnServer(query: query, onRequest: onRequest),
      LibrarySearchStatus.noMatchInLibrary => _Message(
        text: l10n.noTitleInLibrary(query, libraryName),
        actions: [
          FilledButton.tonal(
            onPressed: () => context.pushRoute(LibrarySearchRoute(query: query)),
            child: Text(l10n.searchEverywhere),
          ),
        ],
      ),
      LibrarySearchStatus.error => _Message(
        text: l10n.libraryLoadError,
        actions: [FilledButton.tonal(onPressed: onRetry, child: Text(l10n.retry))],
      ),
      LibrarySearchStatus.emptyLibrary => _Message(text: l10n.emptyLibrary),
      LibrarySearchStatus.results => const SliverToBoxAdapter(),
    };
  }
}

class _Message extends StatelessWidget {
  final String text;
  final List<Widget> actions;
  const _Message({required this.text, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [
              Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              if (actions.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: actions),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotOnServer extends ConsumerWidget {
  final String query;
  final ValueChanged<String>? onRequest;
  const _NotOnServer({required this.query, this.onRequest});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final seerrConfigured = ref.watch(userProvider.select((user) => user?.seerrCredentials?.isConfigured ?? false));
    return _Message(
      text: l10n.notOnServer(query),
      actions: [
        if (onRequest != null) FilledButton(onPressed: () => onRequest!(query), child: Text(l10n.requestTitle(query))),
        if (seerrConfigured)
          OutlinedButton.icon(
            onPressed: () => context.pushRoute(SeerrSearchRoute(mode: SeerrSearchMode.search, query: query)),
            icon: const Icon(IconsaxPlusLinear.discover),
            label: Text(l10n.discover),
          ),
      ],
    );
  }
}

/// "Recherches récentes" chips; a chip runs that search again.
class RecentSearches extends ConsumerWidget {
  final ValueChanged<String> onSearch;
  const RecentSearches({required this.onSearch, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(userProvider.select((user) => user?.searchQueryHistory ?? const <String>[]));
    if (history.isEmpty) {
      return const SizedBox.shrink();
    }
    // History is appended, so the newest search is last.
    final recent = history.reversed.take(8).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(context.localized.recentSearches, style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: recent
                .map(
                  (query) => ActionChip(
                    avatar: const Icon(IconsaxPlusLinear.clock),
                    label: Text(query),
                    onPressed: () => onSearch(query),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _SkeletonGrid extends StatelessWidget {
  const _SkeletonGrid();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 160,
          childAspectRatio: 2 / 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemCount: 12,
        itemBuilder: (context, index) => DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }
}

/// Below the global search results: "Vous ne trouvez pas « X » ?" and the same "Demander « X »" button as the
/// zero-results state.
class SearchRequestFooter extends StatelessWidget {
  final String query;
  final ValueChanged<String> onRequest;
  const SearchRequestFooter({required this.query, required this.onRequest, super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Text(l10n.notFoundPrompt(query), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          FilledButton(onPressed: () => onRequest(query), child: Text(l10n.requestTitle(query))),
        ],
      ),
    );
  }
}
