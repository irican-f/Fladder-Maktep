import 'package:auto_route/auto_route.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/jellybot/jellybot_add_results.dart';
import 'package:fladder/models/jellybot/jellybot_add_title.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_add_flow_provider.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/jellybot_search_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/jellybot/widgets/adaptive_results_view.dart';
import 'package:fladder/screens/jellybot/widgets/add_flow_sheet.dart';
import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';
import 'package:fladder/screens/jellybot/widgets/book_language_badge.dart';
import 'package:fladder/screens/jellybot/widgets/book_add_parts.dart';
import 'package:fladder/screens/jellybot/widgets/book_sites_dialog.dart';
import 'package:fladder/screens/jellybot/widgets/provider_search_parts.dart';
import 'package:fladder/screens/jellybot/widgets/scroll_hint_row.dart';
import 'package:fladder/screens/jellybot/widgets/search_advanced_controls.dart';
import 'package:fladder/screens/library_search/widgets/library_control_strip.dart';
import 'package:fladder/screens/shared/outlined_text_field.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/position_provider.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';
import 'package:fladder/widgets/shared/filter_menu.dart';

/// The Ajouter tab (spec §6): search field, type tabs, then one poster card per title. JellyBot groups the
/// releases and picks the best one; the user only sees titles.
class JellybotAddView extends ConsumerStatefulWidget {
  final String? initialQuery;
  final AddSearchTab initialTab;

  /// "Voir mes ajouts" in the success dialog.
  final VoidCallback onViewMyAdds;

  /// Shown left of the search field (the page pushed over the library search).
  final Widget? leading;

  const JellybotAddView({
    required this.onViewMyAdds,
    this.initialQuery,
    this.initialTab = AddSearchTab.all,
    this.leading,
    super.key,
  });

  @override
  ConsumerState<JellybotAddView> createState() => _JellybotAddViewState();
}

class _JellybotAddViewState extends ConsumerState<JellybotAddView> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialQuery ?? '');
  late String _query = widget.initialQuery?.trim() ?? '';
  late AddSearchTab _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    if (ref.read(jellybotAddAdvancedSearchProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncAdvanced());
    }
  }

  /// "Réessayer" stays in place while it runs, with the focus.
  final _retryFocus = FocusNode();

  void _retry() {
    final search = jellybotAddSearchProvider(_query, _tab);
    if (!ref.read(search).isLoading) {
      ref.invalidate(search);
    }
  }

  @override
  void dispose() {
    _retryFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  JellybotSearchController get _advanced => ref.read(jellybotSearchControllerProvider.notifier);

  /// The per-provider search has no "all types": "Tout" searches films, its default category.
  static MediaCategory _categoryOf(AddSearchTab tab) => switch (tab) {
    AddSearchTab.all || AddSearchTab.movies => MediaCategory.movie,
    AddSearchTab.series => MediaCategory.show,
    AddSearchTab.anime => MediaCategory.anime,
    AddSearchTab.books => MediaCategory.book,
  };

  /// Hands the field's query and the tab to the per-provider search, starting on "Tous les fournisseurs".
  void _syncAdvanced() {
    // No provider search for a user who can't add: JellyBot would refuse it.
    if (!mounted || !canAddTitles(ref.read(jellybotCanAddProvider))) {
      return;
    }
    final ctrl = _advanced;
    final state = ctrl.searchState;
    final category = _categoryOf(_tab);
    ctrl.setQuery(_query);
    if (state.provider == null && !state.allProviders) {
      ctrl
        ..setCategory(category)
        ..setAllProviders(true);
    } else if (state.category != category) {
      ctrl.setCategory(category);
    } else {
      ctrl.search();
    }
    setState(() {});
  }

  void _toggleAdvanced() {
    ref.read(jellybotAddAdvancedSearchProvider.notifier).toggle();
    if (ref.read(jellybotAddAdvancedSearchProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncAdvanced());
    }
  }

  void _submit(String value) {
    setState(() => _query = value.trim());
    if (ref.read(jellybotAddAdvancedSearchProvider)) {
      _syncAdvanced();
    }
  }

  void _selectTab(AddSearchTab tab) {
    setState(() => _tab = tab);
    if (ref.read(jellybotAddAdvancedSearchProvider)) {
      _advanced.setCategory(_categoryOf(tab));
    }
  }

  Future<void> _addRelease(ProviderSearchItemDto item) async {
    final exit = await showAddFlowSheet(context, ref, item);
    if (exit == AddFlowExit.viewMyAdds) {
      widget.onViewMyAdds();
    }
  }

  /// Books added since the search, by card: their tile says so without searching again.
  final _followed = <String>{};

  AddTitleDto _withFollowed(AddResultCard card) => _followed.contains(card.id)
      ? card.title.copyWith(book: bookOf(card.title)?.copyWith(followed: true))
      : card.title;

  /// What the grid shows, completed as the sites answer; of one search and one user.
  List<AddResultCard> _cards = const [];
  Object? _cardsOf;
  AddSearchResponseDto? _merged;

  /// The card whose summary is open.
  String? _adding;
  final _gridKey = GlobalKey();
  final _cardKeys = <String, GlobalKey>{};

  void _merge(AddSearchResponseDto? response, Object search) {
    if (identical(response, _merged) && search == _cardsOf) {
      return;
    }
    if (search != _cardsOf) {
      _cards = const [];
      _cardKeys.clear();
      _followed.clear();
    }
    final (:notToMove, :looked, :top) = _whereTheUserIs();
    _cards = mergeAddResults(_cards, response?.groups ?? const [], frozen: notToMove);
    _cardsOf = search;
    _merged = response;
    if (_cards.where((card) => card.id == _adding).firstOrNull case final card?) {
      final addFlow = ref.read(jellybotAddFlowProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) => addFlow.completeGroup(card.title));
    }
    if (looked != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bringBack(looked, top));
    }
  }

  /// A card above got taller: the one the user looks at goes back where it was.
  void _bringBack(String card, double top) {
    final cardContext = _cardKeys[card]?.currentContext;
    if (!mounted || cardContext == null) {
      return;
    }
    final scrollable = Scrollable.of(cardContext);
    final moved = _topOf(cardContext.findRenderObject()! as RenderBox, scrollable) - top;
    if (moved.abs() > 0.5 && !scrollable.position.isScrollingNotifier.value) {
      scrollable.position.jumpTo(scrollable.position.pixels + moved);
    }
  }

  double _topOf(RenderBox card, ScrollableState scrollable) =>
      card.localToGlobal(Offset.zero, ancestor: scrollable.context.findRenderObject()).dy;

  /// How many cards must not move: down to the last one on screen or holding the focus, as a title that comes above would push
  /// them. And the card looked at, the focused one or else the first on screen, with its place.
  ({int notToMove, String? looked, double top}) _whereTheUserIs() {
    const ({int notToMove, String? looked, double top}) nowhere = (notToMove: 0, looked: null, top: 0);
    final gridContext = _gridKey.currentContext;
    final scrollable = gridContext == null ? null : Scrollable.maybeOf(gridContext);
    final viewport = scrollable?.context.findRenderObject();
    if (scrollable == null || viewport is! RenderBox || !viewport.hasSize) {
      return nowhere;
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    var where = nowhere;
    for (final (index, card) in _cards.indexed) {
      final cardContext = _cardKeys[card.id]?.currentContext;
      final box = cardContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) {
        continue;
      }
      var holdsFocus = false;
      focused?.visitAncestorElements((element) => !(holdsFocus = element == cardContext));
      final top = _topOf(box, scrollable);
      final onScreen = top < viewport.size.height && top + box.size.height > 0;
      if (holdsFocus || top < viewport.size.height) {
        final isLooked = holdsFocus || (where.looked == null && onScreen);
        where = (notToMove: index + 1, looked: isLooked ? card.id : where.looked, top: isLooked ? top : where.top);
      }
    }
    return where;
  }

  /// Shown on screen right now: the page stays alive behind the other tabs.
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && !_shown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          retryKnowsBooks(ref);
        }
      });
    }
    _shown = shown;
  }

  Future<void> _add(AddResultCard card) async {
    final group = card.title;
    _adding = card.id;
    final exit = await showAddTitleFlow(
      context,
      ref,
      group,
      onAdded: !isBookTitle(group)
          ? null
          : () {
              if (mounted) {
                setState(() => _followed.add(card.id));
              }
            },
    );
    _adding = null;
    if (exit == AddFlowExit.viewMyAdds) {
      widget.onViewMyAdds();
    }
  }

  void _watch(AddTitleDto group) {
    final id = group.jellyfinItemId;
    if (id == null || id.isEmpty) {
      return;
    }
    context.router.push(DetailsRoute(id: id.replaceAll('-', '')));
  }

  Future<void> _otherVersions(AddTitleDto group) async {
    if (isBookTitle(group)) {
      // What is followed changed.
      return showBookSitesDialog(context, group, () {
        if (mounted) {
          ref.invalidate(jellybotAddSearchProvider(_query, _tab));
        }
      });
    }
    final exit = await showOtherVersionsDialog(context, ref, group);
    if (exit == AddFlowExit.viewMyAdds) {
      widget.onViewMyAdds();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    // Every entry to this view is hidden then; still reachable by its address.
    if (!canAddTitles(ref.watch(jellybotCanAddProvider))) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?widget.leading,
          Expanded(
            child: Center(
              child: Text(l10n.jellybotAddNotAllowed, style: muted, textAlign: TextAlign.center),
            ),
          ),
        ],
      );
    }
    final isAdmin = ref.watch(userProvider.select((user) => user?.policy?.isAdministrator ?? false));
    final knowsBooks = ref.watch(jellybotKnowsBooksProvider).value ?? false;
    final isPhone = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
    final advanced = ref.watch(jellybotAddAdvancedSearchProvider);
    if (advanced) {
      // Keeps the auto-dispose search controller alive while the advanced view shows it.
      ref.watch(jellybotSearchControllerProvider);
    }
    final search = advanced || _query.length < 2 ? null : ref.watch(jellybotAddSearchProvider(_query, _tab));
    if (search != null) {
      ref.listen(jellybotAddSearchProvider(_query, _tab), (_, next) {
        // "Réessayer" goes: to what is just above it.
        final canRetry = next.hasError || addSearchProgressOf(next.value) == AddSearchProgress.interrupted;
        if (!canRetry && _retryFocus.hasFocus) {
          _retryFocus.previousFocus();
        }
      });
    }

    Widget message(String text, {Widget? action}) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          spacing: 16,
          children: [
            Text(text, style: muted, textAlign: TextAlign.center),
            ?action,
          ],
        ),
      ),
    );

    final List<Widget> results = switch (search) {
      null when advanced && _query.isNotEmpty => [
        ProviderSearchResults(hasQuery: true, onCategoryTap: (_) {}, onAdd: _addRelease, horizontalPadding: 0),
      ],
      null => [message(knowsBooks ? l10n.bookAddEmpty : l10n.jellybotAddEmpty)],
      AsyncLoading() => [
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      ],
      AsyncError() => [
        message(
          l10n.jellybotAddSearchFailed,
          action: _RetryButton(focusNode: _retryFocus, isRunning: search.isLoading, onPressed: _retry),
        ),
      ],
      AsyncData(:final value, :final isLoading) => _resultSlivers(context, value, isAdmin, isLoading: isLoading),
    };

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    ?widget.leading,
                    // Same look as the global search field (SuggestionSearchBar in library_search_screen).
                    Expanded(
                      child: PositionRoundedClip(
                        child: ColoredBox(
                          color: theme.colorScheme.surfaceContainerLow,
                          child: OutlinedTextField(
                            controller: _controller,
                            // Desktop/web: typing right away. TV: focus on the field, keyboard closed until OK.
                            autoFocus: true,
                            placeHolder: l10n.jellybotAddSearchHint,
                            textInputAction: TextInputAction.search,
                            onSubmitted: _submit,
                            decoration: InputDecoration(
                              hintText: l10n.jellybotAddSearchHint,
                              prefixIcon: const Icon(IconsaxPlusLinear.search_normal),
                              contentPadding: const EdgeInsets.only(top: 13),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // On a phone its chip would hide half of the tabs.
                    if (isPhone)
                      IconButton(
                        tooltip: l10n.jellybotAddAdvancedSearch,
                        isSelected: advanced,
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(48),
                          foregroundColor: advanced ? theme.colorScheme.primary : null,
                          backgroundColor: advanced ? theme.colorScheme.secondaryContainer : null,
                        ),
                        onPressed: _toggleAdvanced,
                        icon: const Icon(IconsaxPlusLinear.setting_4),
                      ),
                  ],
                ),
                _TypeTabs(
                  current: _tab,
                  onChanged: _selectTab,
                  books: knowsBooks,
                  trailing: isPhone
                      ? null
                      : FilterChip(
                          avatar: const Icon(IconsaxPlusLinear.setting_4, size: 18),
                          showCheckmark: false,
                          label: Text(l10n.jellybotAddAdvancedSearch),
                          selected: advanced,
                          onSelected: (_) => _toggleAdvanced(),
                        ),
                ),
                if (advanced) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ProviderSearchChips(showCategories: false, onChanged: () => setState(() {})),
                  ),
                  if (!_advanced.searchState.allProviders) const SearchAdvancedControls(),
                ],
              ],
            ),
          ),
        ),
        ...results,
        const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
      ],
    );
  }

  List<Widget> _resultSlivers(
    BuildContext context,
    AddSearchResponseDto? response,
    bool isAdmin, {
    required bool isLoading,
  }) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    _merge(response, (_query, _tab, ref.watch(userProvider.select((user) => user?.id))));
    // Known by at least one book, or there is nothing to choose, and nothing is hidden.
    final languages = _tab == AddSearchTab.books
        ? bookLanguagesOf(_cards.map((card) => card.title))
        : const <BookLanguage, int>{};
    final language = languages.isEmpty ? null : ref.watch(bookAddLanguageProvider);
    final cards = language == null ? _cards : _cards.where((card) => bookLanguageOf(card.title) == language).toList();
    final progress = addSearchProgressOf(response);
    final isRetrying = progress == AddSearchProgress.interrupted && isLoading;
    final status = isRetrying ? l10n.jellybotAddSitesAwaited(0) : _statusOf(context, response);
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              if (_cards.isNotEmpty)
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // On the left, above the first card: Up from it comes here, and Down from the tabs goes to the cards.
                    if (languages.isNotEmpty) _LanguageFilter(languages: languages, total: _cards.length),
                    if (cards.isNotEmpty)
                      Text(
                        _tab == AddSearchTab.books
                            ? l10n.bookAddResultsLine(cards.length)
                            : l10n.jellybotAddResultsLine(cards.length),
                        style: muted,
                      ),
                  ],
                )
              else if (progress == AddSearchProgress.complete)
                Text(l10n.jellybotAddNoResults(_query), style: theme.textTheme.bodyLarge),
              // Partial failure: never a bare "no results". The line stays, empty, when it has nothing more to say: the grid
              // below does not move.
              if (status.isNotEmpty || response?.complete != null) _SearchStatusLine(text: status, style: muted),
            ],
          ),
        ),
      ),
      if (_cards.isNotEmpty && cards.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              spacing: 16,
              children: [
                Text(l10n.bookAddNoneInLanguage, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                FilledButton.tonal(onPressed: _showAllLanguages, child: Text(l10n.bookAddShowAllLanguages)),
              ],
            ),
          ),
        ),
      if (_cards.isEmpty && progress == AddSearchProgress.running)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ),
      if (cards.isNotEmpty)
        SliverLayoutBuilder(
          builder: (context, constraints) {
            const gap = 24.0;
            final width = constraints.crossAxisExtent;
            final columns = ((width + gap) / (width < 600 ? 160 + gap : 220 + gap)).floor().clamp(2, 8);
            final cardWidth = (width - gap * (columns - 1)) / columns;
            return SliverToBoxAdapter(
              child: Wrap(
                key: _gridKey,
                spacing: gap,
                runSpacing: 32,
                children: cards.map((card) {
                  final group = _withFollowed(card);
                  return SizedBox(
                    key: _cardKeys.putIfAbsent(card.id, GlobalKey.new),
                    width: cardWidth,
                    child: AddTitleCard(
                      title: group,
                      isAdmin: isAdmin,
                      onAdd: () => _add(card),
                      onWatch: () => _watch(group),
                      onOtherVersions: () => _otherVersions(group),
                    ),
                  );
                }).toList(),
              ),
            );
          },
        ),
      if (progress == AddSearchProgress.interrupted)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: _RetryButton(focusNode: _retryFocus, isRunning: isRetrying, onPressed: _retry),
            ),
          ),
        ),
    ];
  }

  void _showAllLanguages() {
    ref.read(bookAddLanguageProvider.notifier).choose(null);
    if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad) return;
    // The button is gone with its focus: to the first book.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        FocusScope.of(context).traversalDescendants
            .where((node) => node.context?.findAncestorWidgetOfExactType<AddTitleCard>() != null)
            .firstOrNull
            ?.requestFocus();
      }
    });
  }

  String _statusOf(BuildContext context, AddSearchResponseDto? response) {
    final l10n = context.localized;
    return switch (addSearchProgressOf(response)) {
      AddSearchProgress.running => l10n.jellybotAddSitesAwaited(response?.sitesAwaited ?? 0),
      AddSearchProgress.interrupted => l10n.jellybotAddInterrupted,
      AddSearchProgress.complete => switch (response?.failedSites) {
        // Admins are told which.
        [final site] => l10n.jellybotAddSiteSilent(site),
        [final first, final second] => l10n.jellybotAddTwoSitesSilent(first, second),
        _ when (response?.failedProviders ?? 0) > 0 => l10n.jellybotAddSourcesFailed(response!.failedProviders!),
        _ => '',
      },
    };
  }
}

/// Disabled while it runs, but for the focus: a disabled button would lose it, and the remote with it.
class _RetryButton extends StatelessWidget {
  final FocusNode focusNode;
  final bool isRunning;
  final VoidCallback onPressed;
  const _RetryButton({required this.focusNode, required this.isRunning, required this.onPressed});

  @override
  Widget build(BuildContext context) => Semantics(
    enabled: !isRunning,
    child: Opacity(
      opacity: isRunning ? 0.6 : 1,
      child: FilledButton.tonalIcon(
        focusNode: focusNode,
        onPressed: isRunning ? () {} : onPressed,
        icon: isRunning
            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(IconsaxPlusLinear.refresh),
        label: Text(context.localized.retry),
      ),
    ),
  );
}

/// Toutes · Français · Anglais, with how many books each has so far. The one chosen stays, even at 0.
class _LanguageFilter extends ConsumerWidget {
  final Map<BookLanguage, int> languages;
  final int total;
  const _LanguageFilter({required this.languages, required this.total});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final selected = ref.watch(bookAddLanguageProvider);
    return FilterMenu<BookLanguage?>(
      current: l10n.liveTvFilterLanguage(selected?.label(l10n) ?? l10n.bookLanguageAll),
      selected: selected,
      options: [
        (value: null, label: l10n.bookLanguageAll, count: total),
        for (final language in BookLanguage.values)
          (value: language, label: language.label(l10n), count: languages[language] ?? 0),
      ],
      onChosen: ref.read(bookAddLanguageProvider.notifier).choose,
    );
  }
}

/// What the search is doing, or which site did not answer.
class _SearchStatusLine extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const _SearchStatusLine({required this.text, this.style});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    // An empty text still takes its line.
    child: Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

/// Tout · Films · Séries · Animes · Livres, left-aligned underline tabs as in the global search control strip.
class _TypeTabs extends StatelessWidget {
  final AddSearchTab current;
  final ValueChanged<AddSearchTab> onChanged;

  /// Whether JellyBot knows books.
  final bool books;

  /// At the right end of the row ("Recherche avancée").
  final Widget? trailing;
  const _TypeTabs({required this.current, required this.onChanged, required this.books, this.trailing});

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    String label(AddSearchTab tab) => switch (tab) {
      AddSearchTab.all => l10n.jellybotAddTabAll,
      AddSearchTab.movies => l10n.jellybotAddTabMovies,
      AddSearchTab.series => l10n.jellybotAddTabSeries,
      AddSearchTab.anime => l10n.jellybotAddTabAnime,
      AddSearchTab.books => l10n.bookTab,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: ScrollHintRow(
                spacing: 4,
                children: AddSearchTab.values
                    // Stays while selected, if JellyBot stops answering.
                    .where((tab) => tab != AddSearchTab.books || books || tab == current)
                    .map(
                      (tab) => Builder(
                        builder: (context) => UnderlineTab(
                          selected: tab == current,
                          label: label(tab),
                          onPressed: () {
                            onChanged(tab);
                            // A tab cut at the edge comes fully into view.
                            context.ensureVisible();
                          },
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            ?trailing,
          ],
        ),
        Divider(height: 1, thickness: 1, color: Theme.of(context).colorScheme.outlineVariant.withAlpha(90)),
      ],
    );
  }
}

/// One title: poster (with its type or "Déjà disponible"), title, meta line, then its buttons. The buttons are the
/// D-pad stops; the poster rings while one of them has focus.
class AddTitleCard extends StatefulWidget {
  final AddTitleDto title;
  final bool isAdmin;
  final VoidCallback onAdd;
  final VoidCallback onWatch;
  final VoidCallback onOtherVersions;

  const AddTitleCard({
    required this.title,
    required this.isAdmin,
    required this.onAdd,
    required this.onWatch,
    required this.onOtherVersions,
    super.key,
  });

  @override
  State<AddTitleCard> createState() => _AddTitleCardState();
}

class _AddTitleCardState extends State<AddTitleCard> {
  bool _focused = false;

  /// Of the first button, whichever it is: "Ajouter" can become "Regarder" under the focus.
  final _firstButton = FocusNode();
  final _card = FocusNode();

  static bool _hasButton(AddTitleCard card) {
    final actions = addCardActionsOf(card.title);
    return actions.canAdd || actions.canWatch || showOtherVersions(card.title, isAdmin: card.isAdmin);
  }

  @override
  void didUpdateWidget(AddTitleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hadFocus = _firstButton.hasFocus || _card.hasFocus;
    if (hadFocus && _hasButton(widget) != _hasButton(oldWidget)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          (_hasButton(widget) ? _firstButton : _card).requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _firstButton.dispose();
    _card.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.localized;
    final actions = addCardActionsOf(title);
    final versions = title.versions?.length ?? 0;
    final otherVersions = showOtherVersions(title, isAdmin: widget.isAdmin);
    final book = bookOf(title);
    final language = bookLanguageOf(title);
    final shownTitle = titleBesideLanguage(title.title, language);
    final focusable = book != null && !_hasButton(widget);
    final titleStyle = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600);
    final metaStyle = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    const buttonSize = Size.fromHeight(48);

    final followed = book?.followed == true;
    final done = followed || actions.available;
    final badge = DecoratedBox(
      decoration: BoxDecoration(
        color: done ? scheme.tertiaryContainer : scheme.surfaceContainerHighest.withAlpha(230),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          followed
              ? l10n.bookFollowed
              : actions.available
              ? l10n.jellybotAddAvailable
              : addTitleLabel(context, title),
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: done ? scheme.onTertiaryContainer : scheme.onSurface,
          ),
        ),
      ),
    );

    return Focus(
      focusNode: _card,
      // A book already followed has no button, but still takes a stop: the remote can reach it and read its state.
      canRequestFocus: focusable,
      skipTraversal: !focusable,
      onFocusChange: (value) => setState(() => _focused = value),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(width: 3, color: _focused ? scheme.primary : Colors.transparent),
            ),
            child: AddTitlePoster(
              title: shownTitle,
              posterUrl: title.posterUrl,
              // Under the other one: the bottom holds the title of a cover without an image, and a phone has no room beside.
              badge: language == null
                  ? badge
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [badge, BookLanguageBadge(language)],
                    ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              // Always two lines tall, so the buttons of a row line up whether the title wraps or not.
              SizedBox(
                height: _twoLinesHeight(context, titleStyle),
                child: Text(shownTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
              ),
              // Two lines as well for a book: its tomes add up while the sites answer, and must not push the button. The summary
              // says it in full.
              SizedBox(
                height: book == null ? null : _twoLinesHeight(context, metaStyle),
                child: Text(
                  addTitleMeta(context, title),
                  maxLines: book == null ? null : 2,
                  overflow: book == null ? null : TextOverflow.ellipsis,
                  style: metaStyle,
                ),
              ),
              if (book != null) BookStatusLine(book: book),
            ],
          ),
          if (actions.canAdd)
            FilledButton.icon(
              focusNode: _firstButton,
              style: FilledButton.styleFrom(minimumSize: buttonSize),
              onPressed: widget.onAdd,
              icon: const Icon(IconsaxPlusLinear.add),
              label: Text(l10n.jellybotAddButton),
            ),
          if (actions.canWatch)
            OutlinedButton.icon(
              focusNode: actions.canAdd ? null : _firstButton,
              style: OutlinedButton.styleFrom(minimumSize: buttonSize),
              onPressed: widget.onWatch,
              icon: Icon(book != null ? IconsaxPlusLinear.book_1 : IconsaxPlusLinear.play),
              label: Text(book != null ? l10n.bookRead : l10n.watch),
            ),
          if (otherVersions)
            TextButton(
              focusNode: actions.canAdd || actions.canWatch ? null : _firstButton,
              onPressed: widget.onOtherVersions,
              child: Text(l10n.jellybotAddOtherVersions(versions)),
            ),
        ],
      ),
    );
  }
}

/// Admins: today's release list for one title (provider, quality, score), each with today's add flow and its
/// rename field.
Future<AddFlowExit?> showOtherVersionsDialog(BuildContext context, WidgetRef ref, AddTitleDto group) {
  final versions = group.versions ?? const <AddReleaseDto>[];
  final items = versions.map(releaseAsSearchItem).toList();
  final providers = versions
      .map((v) => v.providerId == null ? null : IProvider(id: v.providerId, displayName: v.providerName))
      .toList();
  return showDialog<AddFlowExit>(
    context: context,
    builder: (dialogContext) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1000, maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.85),
        child: CustomScrollView(
          shrinkWrap: true,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${group.title ?? ''} · ${dialogContext.localized.jellybotAddOtherVersions(versions.length)}',
                        style: Theme.of(dialogContext).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: dialogContext.localized.close,
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
            AdaptiveResultsView(
              items: items,
              provider: null,
              itemProviders: providers,
              onAdd: (item) async {
                final exit = await showAddFlowSheet(
                  dialogContext,
                  ref,
                  item,
                  category: mediaCategoryOf(group.type),
                  posterUrl: group.posterUrl,
                );
                if (exit == AddFlowExit.viewMyAdds && dialogContext.mounted) {
                  Navigator.of(dialogContext).pop(exit);
                }
              },
            ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 16)),
          ],
        ),
      ),
    ),
  );
}

/// Height of two lines of [style] at the current text scale.
double _twoLinesHeight(BuildContext context, TextStyle? style) {
  final painter = TextPainter(
    text: TextSpan(text: 'A\nA', style: style),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final height = painter.height;
  painter.dispose();
  return height;
}
