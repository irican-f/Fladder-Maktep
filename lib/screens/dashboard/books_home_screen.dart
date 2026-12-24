import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/models/books/book_type.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/settings/home_settings_model.dart';
import 'package:fladder/providers/books_home_provider.dart';
import 'package:fladder/providers/books_page_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart' show offlineStateProvider, serverUnreachableProvider;
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/providers/server_return_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/settings/home_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/dashboard/dashboard_states.dart';
import 'package:fladder/screens/dashboard/home_banner_widget.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/screens/library_search/widgets/book_type_chips.dart';
import 'package:fladder/screens/shared/media/poster_row.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/nested_sliver_appbar.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/focus_helper.dart';
import 'package:fladder/util/focus_provider.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/sliver_list_padding.dart';
import 'package:fladder/widgets/navigation_scaffold/components/background_image.dart';
import 'package:fladder/widgets/navigation_scaffold/components/page_cover.dart';
import 'package:fladder/widgets/shared/keep_alive.dart';
import 'package:fladder/widgets/shared/pinch_poster_zoom.dart';
import 'package:fladder/util/sticky_header_text.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';
import 'package:fladder/widgets/shared/server_address.dart';

/// "Livres": the Accueil of the books, when they have a page of their own.
@RoutePage()
class BooksHomeScreen extends ConsumerStatefulWidget {
  const BooksHomeScreen({super.key});

  @override
  ConsumerState<BooksHomeScreen> createState() => _BooksHomeScreenState();
}

class _BooksHomeScreenState extends ConsumerState<BooksHomeScreen> {
  late final BooksHome _books = ref.read(booksHomeProvider.notifier);
  late final AppLifecycleListener _lifecycle;
  final _refreshKey = GlobalKey<RefreshIndicatorState>();
  final _selected = ValueNotifier<ItemBaseModel?>(null);
  bool _isVisible = true;

  @override
  void initState() {
    super.initState();
    _books.isShown = true;
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_isVisible) {
          ref.read(booksHomeProvider).isLoaded ? _books.refreshSoon() : _books.refresh();
        }
      },
    );
    ref.listenManual(serverReturnProvider, (_, _) {});
    ref.listenManual(offlineStateProvider, (wasOffline, isOffline) {
      if (wasOffline == true && !isOffline && ref.read(userProvider) != null) {
        askPluginAgain(ProviderScope.containerOf(context, listen: false));
        _refresh(isBack: true);
      }
    });
    ref.listenManual(booksPageIsGoneProvider, (_, _) => _leaveIfGone(), fireImmediately: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = context.watchRouter.topRoute.name == BooksHomeRoute.name;
    final entered = isVisible && !_isVisible;
    _isVisible = isVisible;
    _books
      ..isShown = isVisible
      ..isCovered = PageCover.isCovered(context);
    if (entered) {
      Future.microtask(_books.refresh);
      _leaveIfGone();
    }
    // Opened here: the Accueil takes the first place once it is shown, so that Back from it leaves the app.
    final stack = context.router.stack;
    if (!isVisible && _isFirst && stack.any((page) => page.name == DashboardRoute.name)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.router.removeWhere((page) => page.name == BooksHomeRoute.name);
        }
      });
    }
  }

  bool get _isFirst => context.router.stack.firstOrNull?.name == BooksHomeRoute.name;

  void _leaveIfGone() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _isVisible && ref.read(userProvider) != null && ref.read(booksPageIsGoneProvider)) {
      HomeTabs.dashboard.navigate(context);
    }
  });

  void _keepFocusVisible() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_isVisible || !(ModalRoute.isCurrentOf(context) ?? true)) {
      return;
    }
    // Still sliding back in: nothing is where it will be.
    if (ModalRoute.of(context)?.secondaryAnimation?.isDismissed == false) {
      return _keepFocusVisible();
    }
    focusSomethingVisible(context);
  });

  Future<void> _refresh({bool isBack = false}) async {
    if (!mounted) {
      return;
    }
    // The Accueil does it, and the app may have opened here.
    if (_isFirst) {
      ref.read(userProvider.notifier).updateInformation().ignore();
    }
    await _books.refresh(isBack: isBack);
  }

  @override
  void dispose() {
    _books.isShown = false;
    _lifecycle.dispose();
    _selected.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dPad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    if (dPad) {
      // A book finished leaves Reprendre, and can have had the focus.
      ref.listen(booksHomeProvider, (_, _) => _keepFocusVisible());
    }

    final l10n = context.localized;
    final padding = AdaptiveLayout.adaptivePadding(context);
    final books = ref.watch(booksHomeProvider);
    final bannerType = ref.watch(homeSettingsProvider.select((value) => value.homeBanner));
    final tvMode = ref.watch(clientSettingsProvider.select((value) => value.useTVExpandedLayout));
    final account = ref.watch(serverUnreachableProvider) ? ref.watch(userProvider) : null;
    final canAdd = ref.watch(jellybotKnowsBooksProvider).value ?? false;

    // There it is the button of the menu.
    final isPhone = AdaptiveLayout.viewSizeOf(context) == ViewSize.phone;
    final resume = books.resume ?? const [];
    final showsBanner = bannerType != HomeBanner.hide && resume.isNotEmpty;

    PosterRow row(String label, List<ItemBaseModel> posters, {String? Function(int index)? posterSubtitle}) =>
        PosterRow(
          tvMode: tvMode,
          contentPadding: padding,
          label: label,
          inBooksLibrary: true,
          posterSubtitle: posterSubtitle,
          posters: posters,
        );

    // In this order as they come: a row does not push down one already shown.
    final settled = !books.loading;
    final rows = <Widget>[
      if (!showsBanner && resume.isNotEmpty) row(l10n.booksResume, resume),
      if (books.next case final next? when next.isNotEmpty && (books.resume != null || settled))
        row(l10n.booksNext, next),
      if (books.recent case final recent? when recent.isNotEmpty && (books.next != null || settled))
        row(l10n.booksRecent, recent, posterSubtitle: (index) => books.news[recent[index].id]?.text(l10n)),
    ];
    final hasContent = showsBanner || rows.isNotEmpty;

    final addButton = canAdd
        ? FilledButton.tonalIcon(
            onPressed: () => context.pushRoute(JellybotAddRoute(books: true)),
            icon: const Icon(IconsaxPlusLinear.add),
            label: Text(l10n.booksAdd),
          )
        : null;

    return NestedScaffold(
      background: ValueListenableBuilder(
        valueListenable: _selected,
        builder: (_, selected, _) => BackgroundImage(
          images: (selected != null ? [selected] : [...resume, ...?books.next]).map((e) => e.images).nonNulls.toList(),
        ),
      ),
      body: PullToRefresh(
        refreshKey: _refreshKey,
        contextRefresh: false,
        displacement: 80 + MediaQuery.viewPaddingOf(context).top,
        onRefresh: _refresh,
        child: (context) => PinchPosterZoom(
          scaleDifference: (difference) => ref.read(clientSettingsProvider.notifier).addPosterSize(difference),
          child: CustomScrollView(
            controller: AdaptiveLayout.scrollOf(context, HomeTabs.books),
            physics: const AlwaysScrollableScrollPhysics(),
            // A remote moves focus only to rows that exist.
            scrollCacheExtent: dPad ? const ScrollCacheExtent.viewport(1.5) : null,
            slivers: [
              if (!showsBanner || bannerType != HomeBanner.detailedBanner) const DefaultSliverTopBadding(),
              if (isPhone) NestedSliverAppBar(route: LibrarySearchRoute(), parent: context),
              if (account != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: padding.copyWith(top: 0, bottom: 16),
                    child: ServerUnreachableNotice(account: account),
                  ),
                ),
              if (showsBanner)
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (bannerType != HomeBanner.detailedBanner)
                        Padding(
                          padding: padding.copyWith(top: 0, bottom: 8),
                          child: ExcludeFocus(child: StickyHeaderText(label: l10n.booksResume)),
                        ),
                      Padding(
                        padding: AdaptiveLayout.adaptivePadding(context, horizontalPadding: 0),
                        child: HomeBannerWidget(posters: resume, onSelect: (poster) => _selected.value = poster),
                      ),
                    ],
                  ),
                ),
              if (!hasContent)
                if (books.error != null || settled && ref.watch(offlineStateProvider))
                  DashboardMessageSliver(
                    text: l10n.serverUnreachable,
                    actions: [FilledButton(autofocus: dPad, onPressed: _refresh, child: Text(l10n.retry))],
                  )
                else if (settled && (books.resume ?? books.next ?? books.recent) != null)
                  DashboardMessageSliver(text: l10n.booksEmpty, actions: [?addButton])
                else
                  DashboardSkeletonSliver(padding: padding),
              if (rows.isNotEmpty)
                SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) => KeepAliveChild(
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: FocusProvider(autoFocus: !showsBanner && index == 0, child: rows[index]),
                    ),
                  ),
                ),
              if (hasContent && (books.recent != null || settled) && books.libraryIds.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: padding.copyWith(top: 8, bottom: 16),
                    child: _Collection(
                      libraryIds: books.libraryIds,
                      tags: books.tags,
                      addButton: isPhone ? null : addButton,
                    ),
                  ),
                ),
              // Nothing stays under the floating button.
              if (isPhone) const SliverToBoxAdapter(child: SizedBox(height: 72)),
              const DefaultSliverBottomPadding(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The types of the user's library, each opening it on them, and the whole of it.
class _Collection extends StatelessWidget {
  final List<String> libraryIds;
  final Map<String, bool> tags;
  final Widget? addButton;
  const _Collection({required this.libraryIds, required this.tags, this.addButton});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 12,
    children: [
      if (tags.bookTypes.isNotEmpty)
        BookTypeChips(
          tags: tags,
          onChanged: (chosen) => LibrarySearchRoute(
            parentId: libraryIds,
            tags: {
              for (final MapEntry(:key, :value) in chosen.entries)
                if (value) key: true,
            },
          ).push(context),
        ),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          FilledButton.tonalIcon(
            onPressed: () => LibrarySearchRoute(parentId: libraryIds).push(context),
            icon: const Icon(IconsaxPlusLinear.book_1),
            label: Text(context.localized.booksAll),
          ),
          ?addButton,
        ],
      ),
    ],
  );
}
