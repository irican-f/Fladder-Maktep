import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/friends/friends_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/reviews/review_model.dart';
import 'package:fladder/providers/friends_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/providers/views_provider.dart';
import 'package:fladder/screens/friends/friends_page.dart';
import 'package:fladder/screens/reviews/review_button.dart';
import 'package:fladder/screens/shared/media/poster_widget.dart';
import 'package:fladder/screens/shared/media/ratings_section.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/user_avatar_editor.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/router_extension.dart';
import 'package:fladder/util/sliver_list_padding.dart';
import 'package:fladder/widgets/shared/item_actions.dart';
import 'package:fladder/widgets/shared/modal_bottom_sheet.dart';

/// A friend's profile, or mine: avatar, name, ratings count, friends since, and their ratings as posters with their
/// score. Sorting, filters and paging are done by the plugin (`/JellyMaktep/Items?reviewsOf=`); a poster opens their
/// score and comment.
@RoutePage()
class FriendProfilePage extends ConsumerStatefulWidget {
  const FriendProfilePage({@QueryParam('userId') this.userId = '', super.key});

  final String userId;

  @override
  ConsumerState<FriendProfilePage> createState() => _FriendProfilePageState();
}

class _FriendProfilePageState extends ConsumerState<FriendProfilePage> {
  static const _pageSize = 60;

  RatingsSort sort = RatingsSort.theirScore;
  bool descending = true;

  /// One of my movie or series libraries (Films, Séries, Animés...); null is Tout.
  String? libraryId;
  String? genre;
  bool notSeen = false;

  /// The "···" button, focused again when its dialog is cancelled, so the remote is not left on nothing.
  final menuFocus = FocusNode();

  @override
  void dispose() {
    menuFocus.dispose();
    super.dispose();
  }

  final items = <ItemBaseModel>[];
  final reviews = <String, Review>{};
  int? total;
  bool loading = false;
  Object? error;

  /// Bumped on each reload, so a page that answers after the query changed is dropped.
  int generation = 0;

  bool get hasFilters => libraryId != null || genre != null || notSeen;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _reload() {
    generation++;
    items.clear();
    reviews.clear();
    total = null;
    loading = false;
    error = null;
    _load();
  }

  Future<void> _load() async {
    if (loading || error != null || (total != null && items.length >= total!)) {
      return;
    }
    final run = generation;
    setState(() => loading = true);
    // The service is autoDispose and its interceptors use its Ref across the request: listen while it runs, or a
    // plain read lets it be disposed mid-request ("Cannot use the Ref ... after it has been disposed").
    final service = ref.listenManual(friendRatingsServiceProvider(widget.userId, sort), (_, _) {});
    try {
      final response = await service.read().itemsGet(
        recursive: true,
        // By library, not by type: Animés and Séries are both series. The types stay so a library never lists more.
        parentId: libraryId,
        includeItemTypes: const [BaseItemKind.movie, BaseItemKind.series],
        genres: [?genre],
        filters: notSeen ? const [ItemFilter.isunplayed] : null,
        sortOrder: [descending ? SortOrder.descending : SortOrder.ascending],
        startIndex: items.length,
        limit: _pageSize,
        fields: const [ItemFields.genres, ItemFields.overview, ItemFields.primaryimageaspectratio],
      );
      if (!response.isSuccessful) {
        throw Exception('Ratings request failed (${response.statusCode}): ${response.error}');
      }
      final page = response.body?.items ?? const <ItemBaseModel>[];
      final pageReviews = await ref.read(friendsClientProvider).reviews(widget.userId, [
        for (final item in page) item.id,
      ]);
      if (run != generation || !mounted) {
        return;
      }
      setState(() {
        items.addAll(page);
        reviews.addAll(pageReviews);
        total = page.isEmpty ? items.length : (response.body?.totalRecordCount ?? items.length);
        loading = false;
      });
    } catch (e) {
      if (run == generation && mounted) {
        setState(() {
          error = e;
          loading = false;
        });
      }
    } finally {
      if (mounted) {
        service.close();
      }
    }
  }

  void _set(VoidCallback change) {
    change();
    _reload();
  }

  void _retry() {
    setState(() => error = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final padding = AdaptiveLayout.adaptivePadding(context);
    final isMe = ref.watch(userProvider.select((user) => user?.id)) == widget.userId;
    final profile = ref.watch(friendProfileProvider(widget.userId)).value;
    final columns =
        (MediaQuery.sizeOf(context).width /
                (AdaptiveLayout.poster(context).gridRatio *
                    ref.watch(clientSettingsProvider.select((s) => s.posterSize))))
            .toInt()
            .clamp(1, 100);
    final skeletons = loading ? (items.isEmpty ? columns * 2 : columns) : 0;
    return NestedScaffold(
      body: CustomScrollView(
        slivers: [
          const DefaultSliverTopBadding(),
          SliverPadding(
            padding: padding,
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 24,
                children: [
                  _header(context, profile, isMe: isMe),
                  _controls(context),
                ],
              ),
            ),
          ),
          if (items.isEmpty && total == 0)
            SliverFillRemaining(hasScrollBody: false, child: _empty(context, profile, isMe: isMe))
          else
            SliverPadding(
              padding: padding.copyWith(top: 16),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: AdaptiveLayout.poster(context).ratio,
                ),
                itemCount: items.length + skeletons,
                itemBuilder: (context, index) {
                  if (index >= items.length) {
                    return const _PosterSkeleton();
                  }
                  if (index == items.length - 1) {
                    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
                  }
                  final item = items[index];
                  final review = reviews[item.id];
                  return PosterWidget(
                    poster: item,
                    subTitle: review == null
                        ? null
                        : MyScoreLine(item: item, score: review.score, hasComment: review.comment != null),
                    onPressed: (_, item) => _showReview(item, review),
                  );
                },
              ),
            ),
          if (error != null)
            SliverPadding(
              padding: padding.copyWith(top: 16),
              sliver: SliverToBoxAdapter(child: _error(context)),
            ),
          const DefaultSliverBottomPadding(),
        ],
      ),
    );
  }

  /// Avatar, name with the "···" menu, `4 notes · amis depuis le 16 déc. 2026`.
  Widget _header(BuildContext context, FriendUser? profile, {required bool isMe}) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final meta = [
      if (profile?.ratingCount case final count?) l10n.profileRatingCount(count),
      if (profile?.since case final since? when !isMe)
        l10n.friendsSince(DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(since.toLocal())),
    ].join(' · ');
    return Row(
      spacing: 16,
      children: [
        if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad) ?context.router.backButton(),
        if (profile != null) FriendAvatar(user: profile, radius: 36),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Flexible(
                    child: Text(
                      profile?.name ?? '',
                      style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!isMe && profile != null)
                    // A wrapper that never takes focus itself: on cancel, its button (the child) gets it back.
                    Focus(
                      focusNode: menuFocus,
                      canRequestFocus: false,
                      skipTraversal: true,
                      child: PopupMenuButton<void>(
                        tooltip: l10n.moreOptions,
                        icon: const Icon(IconsaxPlusLinear.more),
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            onTap: () => _remove(profile),
                            // The item is the focus stop: a ListTile takes focus on TV even without onTap, and OK
                            // then did nothing.
                            child: ExcludeFocus(
                              child: ListTile(
                                leading: const Icon(IconsaxPlusLinear.user_remove),
                                title: Text(l10n.friendActionRemove),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Text(meta, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              // My own profile: change my picture where I see it.
              if (isMe)
                if (ref.watch(userProvider) case final me?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: UserAvatarEditor(
                      user: me,
                      showAvatar: false,
                      onChanged: () async => ref.invalidate(friendProfileProvider(widget.userId)),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  /// The library toolbar's vocabulary in three groups: sort, type, "pas vus" and genres.
  Widget _controls(BuildContext context) {
    final l10n = context.localized;
    final scheme = Theme.of(context).colorScheme;
    final genres = ref.watch(ratingGenresProvider).value ?? const <String>[];
    String sortLabel(RatingsSort value) => switch (value) {
      RatingsSort.theirScore => l10n.ratingsSortTheirScore,
      RatingsSort.dateRated => l10n.ratingsSortDateRated,
      RatingsSort.sortName => l10n.name,
      RatingsSort.productionYear => l10n.year(1),
    };

    // Tout · Films · Séries · Animés: my own movie and series libraries in my order, styled like the library's
    // grid/list segments, with a visible D-pad focus ring. Hidden with a single such library.
    final libraries = ref
        .watch(viewsProvider.select((value) => value.views))
        .where((view) => const {CollectionType.movies, CollectionType.tvshows}.contains(view.collectionType))
        .toList();
    const radius = Radius.circular(20);
    Widget segment(String? value, String label, BorderRadius borderRadius) {
      final selected = libraryId == value;
      return Semantics(
        selected: selected,
        child: TextButton(
          onPressed: () => _set(() => libraryId = value),
          style:
              TextButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: borderRadius),
                backgroundColor: selected ? scheme.secondaryContainer : scheme.secondaryContainer.withAlpha(80),
                foregroundColor: selected ? scheme.primary : scheme.onSurfaceVariant,
              ).copyWith(
                side: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.focused)
                      ? BorderSide(width: 3, color: scheme.onPrimaryContainer)
                      : BorderSide.none,
                ),
              ),
          child: Text(label, style: TextStyle(fontWeight: selected ? FontWeight.bold : null)),
        ),
      );
    }

    return Wrap(
      spacing: 24,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _SortPills(
          label: sortLabel(sort),
          direction: ratingsDirectionLabel(sort, descending: descending, l10n: l10n),
          natural: descending == sort.descendingByDefault,
          onFlip: () => _set(() => descending = !descending),
          items: () => [
            for (final value in RatingsSort.values)
              _menuItem(
                context,
                sortLabel(value),
                selected: value == sort,
                onPick: () => _set(() {
                  if (value == sort) {
                    descending = !descending;
                  } else {
                    sort = value;
                    descending = value.descendingByDefault;
                  }
                }),
              ),
          ].popupMenuItems(useIcons: true),
        ),
        if (libraries.length > 1)
          Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              segment(null, l10n.searchTabAll, const BorderRadius.horizontal(left: radius)),
              for (final (index, view) in libraries.indexed)
                segment(
                  view.id,
                  view.name,
                  index == libraries.length - 1 ? const BorderRadius.horizontal(right: radius) : BorderRadius.zero,
                ),
            ],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Semantics(
              toggled: notSeen,
              child: OutlinedButton.icon(
                style: _pillStyle(context, active: notSeen),
                onPressed: () => _set(() => notSeen = !notSeen),
                icon: Icon(notSeen ? Icons.check_rounded : IconsaxPlusLinear.eye_slash, size: 18),
                label: Text(l10n.ratingsNotSeenByMe),
              ),
            ),
            if (genres.isNotEmpty)
              Builder(
                builder: (buttonContext) => OutlinedButton(
                  style: _pillStyle(context, active: genre != null),
                  onPressed: () => _showMenuUnder(
                    buttonContext,
                    [
                      _menuItem(
                        context,
                        l10n.searchTabAll,
                        selected: genre == null,
                        onPick: () => _set(() => genre = null),
                      ),
                      for (final name in genres)
                        _menuItem(context, name, selected: genre == name, onPick: () => _set(() => genre = name)),
                    ].popupMenuItems(useIcons: true),
                  ),
                  child: Text('${genre ?? l10n.genre(2)} ▾'),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Nothing rated at all, or nothing left after the filters (with the way out).
  Widget _empty(BuildContext context, FriendUser? profile, {required bool isMe}) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Icon(IconsaxPlusLinear.star_1, size: 40, color: theme.colorScheme.onSurfaceVariant),
          Text(
            hasFilters
                ? l10n.ratingsNoMatch
                : (isMe ? l10n.ratingsEmptyMe : l10n.ratingsEmptyFriend(profile?.name ?? '')),
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (hasFilters)
            OutlinedButton.icon(
              style: _pillStyle(context),
              onPressed: () => _set(() {
                libraryId = null;
                genre = null;
                notSeen = false;
              }),
              icon: const Icon(Icons.close_rounded, size: 18),
              label: Text(l10n.clearRatingsFilters),
            ),
        ],
      ),
    );
  }

  /// A plain sentence, the technical detail after it, and "Réessayer".
  Widget _error(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        SelectableText.rich(
          TextSpan(
            style: TextStyle(color: theme.colorScheme.error),
            children: [
              TextSpan(
                text: l10n.ratingsLoadError,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(
                text: '\n$error',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
              ),
            ],
          ),
        ),
        FilledButton.tonalIcon(
          onPressed: _retry,
          icon: const Icon(IconsaxPlusLinear.refresh, size: 18),
          label: Text(l10n.retry),
        ),
      ],
    );
  }

  /// Their score (coloured like the review sheet), date and comment, with "Voir le titre".
  Future<void> _showReview(ItemBaseModel item, Review? review) {
    final l10n = context.localized;
    return showBottomSheetPill(
      context: context,
      content: (sheetContext, controller) {
        final theme = Theme.of(sheetContext);
        final reviewedAt = review?.reviewedAt;
        return ListView(
          controller: controller,
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(item.name, style: theme.textTheme.titleLarge),
            if (review != null) ...[
              const SizedBox(height: 12),
              Row(
                spacing: 12,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      child: Text(
                        myScoreLabel(review.score),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scoreBandColor(review.score),
                        ),
                      ),
                    ),
                  ),
                  if (reviewedAt != null)
                    Text(
                      DateFormat.yMMMd(
                        Localizations.localeOf(sheetContext).toLanguageTag(),
                      ).format(reviewedAt.toLocal()),
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                review.comment ?? l10n.reviewNoComment,
                style: theme.textTheme.bodyLarge?.copyWith(fontStyle: review.comment == null ? FontStyle.italic : null),
              ),
            ],
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                autofocus: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  item.navigateTo(context, ref: ref);
                },
                child: Text(l10n.openTitle),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _remove(FriendUser profile) async {
    final l10n = context.localized;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.friendRemoveConfirm(profile.name)),
        actions: [
          TextButton(
            autofocus: AdaptiveLayout.inputDeviceOf(dialogContext) == InputDevice.dPad,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(l10n.friendActionRemove)),
        ],
      ),
    );
    if (confirmed != true) {
      menuFocus.descendants.firstOrNull?.requestFocus();
      return;
    }
    if (mounted && await runFriendAction(context, ref, FriendAction.remove, profile) && mounted) {
      context.router.maybePop();
    }
  }
}

/// A poster-shaped placeholder while a page of ratings loads.
class _PosterSkeleton extends StatelessWidget {
  const _PosterSkeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)),
            child: const SizedBox.expand(),
          ),
        ),
        FractionallySizedBox(
          widthFactor: 0.7,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
            child: const SizedBox(height: 12),
          ),
        ),
      ],
    );
  }
}

// ponytail: the four helpers below mirror the library toolbar (sort_menu.dart SortMenu, library_control_strip.dart
// _pillStyle) so the profile looks the same without touching those upstream files; keep them in step if those change.

/// Outlined pill, 40 high, accent-tinted when [active], 3 px ring on focus (library_control_strip.dart _pillStyle).
ButtonStyle _pillStyle(BuildContext context, {bool active = false}) {
  final scheme = Theme.of(context).colorScheme;
  return OutlinedButton.styleFrom(
    shape: const StadiumBorder(),
    minimumSize: const Size(0, 40),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    foregroundColor: active ? scheme.primary : scheme.onSurface,
    backgroundColor: active ? scheme.primary.withAlpha(30) : null,
  ).copyWith(
    side: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(width: 3, color: scheme.onPrimaryContainer)
          : BorderSide(color: active ? scheme.primary : scheme.outlineVariant),
    ),
  );
}

/// A menu row with a check on the current choice (sort_menu.dart item).
ItemActionButton _menuItem(
  BuildContext context,
  String label, {
  required bool selected,
  required VoidCallback onPick,
}) => ItemActionButton(
  selected: selected,
  icon: selected ? const Icon(Icons.check_rounded) : const SizedBox(width: 24),
  label: Semantics(selected: selected, child: Text(label)),
  action: onPick,
);

/// [items] as a menu under the button of [buttonContext], the button's width (sort_menu.dart open).
Future<void> _showMenuUnder(BuildContext buttonContext, List<PopupMenuEntry> items) {
  final button = buttonContext.findRenderObject()! as RenderBox;
  final overlay = Navigator.of(buttonContext).overlay!.context.findRenderObject()! as RenderBox;
  final position = RelativeRect.fromRect(
    Rect.fromPoints(
      button.localToGlobal(button.size.bottomLeft(Offset.zero), ancestor: overlay),
      button.localToGlobal(button.size.bottomRight(Offset.zero), ancestor: overlay),
    ),
    Offset.zero & overlay.size,
  );
  return showMenu(context: buttonContext, position: position, items: items);
}

/// `[Trier : {label} ▾]` joined to the direction button that names the current direction (sort_menu.dart SortMenu).
class _SortPills extends StatelessWidget {
  final String label;
  final String direction;

  /// The sort's starting order: arrow down.
  final bool natural;
  final VoidCallback onFlip;
  final List<PopupMenuEntry> Function() items;

  const _SortPills({
    required this.label,
    required this.direction,
    required this.natural,
    required this.onFlip,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    const radius = Radius.circular(20);
    final minimumSize = AdaptiveLayout.maybeOf(context)?.data.viewSize == ViewSize.phone ? const Size(0, 44) : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Builder(
            builder: (buttonContext) => FilledButton.tonal(
              // The page's first stop on TV, so the remote starts somewhere visible.
              autofocus: AdaptiveLayout.inputDeviceOf(buttonContext) == InputDevice.dPad,
              style: FilledButton.styleFrom(
                minimumSize: minimumSize,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: radius)),
              ),
              onPressed: () => _showMenuUnder(buttonContext, items()),
              child: Text('${l10n.sortByValue(label)} ▾', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
        const SizedBox(width: 2),
        Semantics(
          button: true,
          label: l10n.flipSortDirection(direction),
          excludeSemantics: true,
          onTap: onFlip,
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              minimumSize: minimumSize,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(right: radius)),
            ),
            onPressed: onFlip,
            icon: Icon(natural ? IconsaxPlusLinear.arrow_down : IconsaxPlusLinear.arrow_up, size: 18),
            label: Text(direction),
          ),
        ),
      ],
    );
  }
}
