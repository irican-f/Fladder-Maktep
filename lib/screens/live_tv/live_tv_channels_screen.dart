import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/jellybot/live_tv_channels.dart';
import 'package:fladder/models/media_playback_model.dart';
import 'package:fladder/providers/jellybot_live_tv_provider.dart';
import 'package:fladder/providers/live_tv_opening_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/screens/live_tv/widgets/live_tv_filter_bar.dart';
import 'package:fladder/screens/live_tv/widgets/live_tv_tile.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/focus_helper.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/sliver_list_padding.dart';
import 'package:fladder/widgets/full_screen_helpers/full_screen_wrapper.dart';
import 'package:fladder/widgets/shared/back_intent_dpad.dart';
import 'package:fladder/widgets/shared/ensure_visible.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

/// JellyBot's live TV: the channels watched last and the favourites, then all of them, found by name, language or
/// category.
@RoutePage()
class JellybotLiveTvChannelsScreen extends ConsumerStatefulWidget {
  const JellybotLiveTvChannelsScreen({super.key});

  @override
  ConsumerState<JellybotLiveTvChannelsScreen> createState() => _JellybotLiveTvChannelsScreenState();
}

class _JellybotLiveTvChannelsScreenState extends ConsumerState<JellybotLiveTvChannelsScreen> {
  /// The grid follows once the typing pauses.
  static const _typingPause = Duration(milliseconds: 250);

  /// Up, held this long, goes back to the top instead of climbing every row.
  static const _holdToTop = Duration(milliseconds: 800);

  final _refreshKey = GlobalKey<RefreshIndicatorState>();
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _upHeld = Stopwatch();
  Timer? _typing;
  String _query = '';

  /// With a remote, the first channel takes the focus once, not each time it is built again.
  bool _hasLanded = false;

  /// Whether Back has something to do here before it leaves the page, with a remote.
  final _keepsBack = ValueNotifier(false);

  void _updateBack() => _keepsBack.value = _isDown || _query.isNotEmpty;

  bool get _isDown => _scroll.hasClients && _scroll.offset > 1;

  bool get _isDPad => AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateBack);
    // Not the field's onChanged: the keyboard drawn on TV only tells the end of the typing.
    _search.addListener(_onTyped);
    // Without the refresh ring: the channels known already are there meanwhile.
    Future.microtask(() {
      if (mounted) {
        ref.read(jellybotLiveTvChannelsProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _scroll.dispose();
    _keepsBack.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onTyped() {
    _typing?.cancel();
    _typing = Timer(_typingPause, () => _searchFor(_search.text));
  }

  void _searchFor(String text) {
    _typing?.cancel();
    if (!mounted || text.trim() == _query) return;
    setState(() => _query = text.trim());
    if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
    _updateBack();
  }

  void _clearSearch() {
    _search.clear();
    _searchFor('');
  }

  void _searchEverywhere() {
    setState(() => _hasLanded = false);
    ref.read(liveTvMemoriesProvider.notifier).clearFilters();
  }

  /// To the search and the filters, however deep the grid was.
  void _toTop() {
    _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // The frame of the field, not the text in it: the keyboard only opens on OK.
        _searchFocus.ancestors
            .where((node) => node.canRequestFocus && node is! FocusScopeNode)
            .firstOrNull
            ?.requestFocus();
      }
    });
  }

  /// The search is as wide as the page: above most tiles, Up would skip the filters.
  bool _focusFiltersFromFirstRow() {
    final focused = FocusManager.instance.primaryFocus;
    if (focused?.context?.findAncestorWidgetOfExactType<LiveTvTile>() == null) return false;
    final nodes = FocusScope.of(context).traversalDescendants.toList();
    final top = focused!.rect.top;
    final isFirstRow = !nodes.any(
      (node) => node.context?.findAncestorWidgetOfExactType<LiveTvTile>() != null && node.rect.bottom <= top,
    );
    final filter = isFirstRow
        ? nodes.where((node) => node.context?.findAncestorWidgetOfExactType<LiveTvFilterButtons>() != null).firstOrNull
        : null;
    filter?.requestFocus();
    return filter != null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_isDPad || !_scroll.hasClients || isEditableTextFocused()) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      switch (event) {
        case KeyDownEvent():
          _upHeld
            ..reset()
            ..start();
          if (_focusFiltersFromFirstRow()) return KeyEventResult.handled;
        case KeyUpEvent():
          _upHeld.stop();
        case KeyRepeatEvent() when _upHeld.elapsed >= _holdToTop:
          if (_isDown) _toTop();
          return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent && backKeys.contains(event.logicalKey) && _keepsBack.value) {
      _back();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// First to the top, then out of the search. A key on a TV browser; Android asks to leave the page instead.
  void _back() {
    if (!_isDown) {
      _clearSearch();
    }
    _toTop();
  }

  Future<void> _open(LiveTvEntry entry) async {
    final opened = await ref.read(liveTvOpeningProvider.notifier).open(entry.channel, stillWanted: () => mounted);
    if (!mounted) return;
    if (opened.message(context.localized) case final message?) {
      FladderSnack.show(message, context: context);
    }
    if (opened != LiveTvOpened.playing) return;

    ref.read(mediaPlaybackProvider.notifier).update((state) => state.copyWith(state: VideoPlayerState.fullScreen));
    await ref.read(videoPlayerProvider.notifier).openPlayer(context);
    if (!mounted) return;
    if (AdaptiveLayout.of(context).isDesktop) {
      fullScreenHelper.closeFullScreen(ref);
    }
    // The channel just joined the ones watched last, and pushed the others down.
    if (_isDPad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          FocusManager.instance.primaryFocus?.context?.ensureVisible();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final channels = ref.watch(jellybotLiveTvChannelsProvider);
    final listed = ref.watch(liveTvListedProvider(_query));
    final hasChannels = channels.value?.isNotEmpty ?? false;
    final padding = AdaptiveLayout.adaptivePadding(context, horizontalPadding: 16);
    final dPad = _isDPad;

    final bar = LiveTvFilterBar(
      controller: _search,
      searchFocus: _searchFocus,
      onSubmitted: _searchFor,
      onClear: _clearSearch,
      count: hasChannels ? listed.length : null,
    );
    if (hasChannels && !_hasLanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _hasLanded = true);
        }
      });
    }

    return ValueListenableBuilder(
      valueListenable: _keepsBack,
      builder: (context, keepsBack, child) => PopScope(
        canPop: !(dPad && keepsBack),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            _back();
          }
        },
        child: child!,
      ),
      child: NestedScaffold(
        body: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: _onKey,
          child: PullToRefresh(
            refreshOnStart: false,
            refreshKey: _refreshKey,
            onRefresh: () => ref.read(jellybotLiveTvChannelsProvider.notifier).refresh(),
            child: (context) => CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              // A remote moves focus only to rows that exist.
              scrollCacheExtent: dPad ? const ScrollCacheExtent.viewport(1.5) : null,
              slivers: [
                if (dPad) ...[
                  const DefaultSliverTopBadding(),
                  SliverPadding(
                    padding: padding.copyWith(top: 8, bottom: 8),
                    sliver: SliverToBoxAdapter(child: bar),
                  ),
                ] else
                  PinnedHeaderSliver(
                    child: ColoredBox(
                      color: Theme.of(context).colorScheme.surface,
                      child: Padding(
                        padding: padding.copyWith(
                          top:
                              math.max(MediaQuery.paddingOf(context).top, AdaptiveLayout.of(context).statusBarHeight) +
                              8,
                          bottom: 12,
                        ),
                        child: bar,
                      ),
                    ),
                  ),
                if (hasChannels)
                  SliverPadding(
                    padding: padding.copyWith(top: 0, bottom: 0),
                    sliver: _Channels(
                      query: _query,
                      autofocus: dPad && !_hasLanded,
                      onOpen: _open,
                      onSearchEverywhere: _searchEverywhere,
                    ),
                  )
                else
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: channels.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : _Message(
                            text: context.localized.noChannelsAvailable,
                            actionLabel: context.localized.retry,
                            onAction: () => ref.read(jellybotLiveTvChannelsProvider.notifier).refresh(),
                          ),
                  ),
                const DefaultSliverBottomPadding(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Channels extends ConsumerWidget {
  final String query;
  final bool autofocus;
  final ValueChanged<LiveTvEntry> onOpen;
  final VoidCallback onSearchEverywhere;

  const _Channels({
    required this.query,
    required this.autofocus,
    required this.onOpen,
    required this.onSearchEverywhere,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final listed = ref.watch(liveTvListedProvider(query));
    final isSearching = query.isNotEmpty;
    final recent = isSearching ? const <LiveTvEntry>[] : ref.watch(liveTvRecentProvider);
    final category = ref.watch(liveTvFiltersProvider.select((filters) => filters.category));
    final favourites = isSearching ? const <LiveTvEntry>[] : ref.watch(liveTvFavouritesProvider);

    if (isSearching && listed.isEmpty) {
      final isFiltered = ref.watch(
        liveTvFiltersProvider.select((filters) => filters.language != null || filters.category != null),
      );
      return SliverToBoxAdapter(
        child: _Message(
          text: l10n.liveTvNoMatch,
          actionLabel: isFiltered ? l10n.liveTvSearchEverywhere : null,
          onAction: onSearchEverywhere,
        ),
      );
    }

    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final layout = LiveTvGridLayout.of(context, constraints.crossAxisExtent);
        // One row, two where only two channels fit.
        final shownRecent = recent.take(layout.columns < 4 ? layout.columns * 2 : layout.columns).toList();
        final sections = [
          if (shownRecent.isNotEmpty) (l10n.liveTvRecent, shownRecent),
          if (favourites.isNotEmpty) (l10n.favorites, favourites),
          (isSearching ? null : (category == null ? l10n.liveTvAll : liveTvCategoryLabel(l10n, category)), listed),
        ];
        return SliverMainAxisGroup(
          slivers: [
            for (final (index, (title, entries)) in sections.indexed) ...[
              SliverToBoxAdapter(
                key: ValueKey('title $title'),
                child: title == null ? const SizedBox(height: 12) : _SectionTitle(title),
              ),
              LiveTvSliverGrid(
                key: ValueKey(title),
                entries: entries,
                layout: layout,
                autofocusFirst: autofocus && index == 0,
                onOpen: onOpen,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The tiles of [entries], built as they come near the screen.
class LiveTvSliverGrid extends StatelessWidget {
  final List<LiveTvEntry> entries;
  final LiveTvGridLayout layout;
  final bool autofocusFirst;
  final ValueChanged<LiveTvEntry> onOpen;

  const LiveTvSliverGrid({
    required this.entries,
    required this.layout,
    required this.onOpen,
    this.autofocusFirst = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) => SliverGrid.builder(
    gridDelegate: layout.delegate,
    itemCount: entries.length,
    // A channel that changes place, watched again, keeps the focus.
    findChildIndexCallback: (key) {
      final index = entries.indexWhere((entry) => ValueKey(entry.id) == key);
      return index < 0 ? null : index;
    },
    itemBuilder: (context, index) {
      final entry = entries[index];
      return LiveTvTile(
        key: ValueKey(entry.id),
        entry: entry,
        layout: layout,
        autofocus: autofocusFirst && index == 0,
        onOpen: () => onOpen(entry),
      );
    },
  );
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Semantics(header: true, child: Text(text, style: Theme.of(context).textTheme.titleLarge)),
  );
}

class _Message extends StatelessWidget {
  final String text;
  final String? actionLabel;
  final VoidCallback onAction;
  const _Message({required this.text, required this.actionLabel, required this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 20,
      children: [
        Icon(IconsaxPlusLinear.monitor, size: 40, color: Theme.of(context).colorScheme.onSurfaceVariant),
        Text(text, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
        if (actionLabel != null) FilledButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    ),
  );
}
