import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:intl/intl.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/friends/friends_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/friends_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/screens/shared/flat_button.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/nested_sliver_appbar.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/custom_cache_manager.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/sliver_list_padding.dart';
import 'package:fladder/util/string_extensions.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

/// "Amis": a search field for users of the server (results in place), then requests received (Accepter /
/// Refuser), requests sent (cancellable) and my friends. A friend's row opens their profile.
@RoutePage()
class FriendsPage extends ConsumerStatefulWidget {
  const FriendsPage({super.key});

  @override
  ConsumerState<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends ConsumerState<FriendsPage> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final padding = AdaptiveLayout.adaptivePadding(context);
    final overview = ref.watch(friendsOverviewProvider).value ?? const FriendsOverview();
    final query = search.text.trim();
    final searching = query.length >= friendSearchMinLength;
    final results = searching ? ref.watch(friendSearchProvider(query)) : null;
    final nobody = overview.friends.isEmpty && overview.received.isEmpty && overview.sent.isEmpty;
    return PullToRefresh(
      refreshOnStart: false,
      contextRefresh: false,
      onRefresh: () async => ref.invalidate(friendsOverviewProvider),
      child: (context) => NestedScaffold(
        body: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          controller: AdaptiveLayout.scrollOf(context, HomeTabs.friends),
          slivers: [
            if (AdaptiveLayout.viewSizeOf(context) == ViewSize.phone)
              NestedSliverAppBar(parent: context, route: LibrarySearchRoute())
            else
              const DefaultSliverTopBadding(),
            SliverPadding(
              padding: padding,
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 16,
                  children: [
                    Text(l10n.friends, style: theme.textTheme.headlineSmall),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: TextField(
                        controller: search,
                        autofocus: nobody,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: l10n.friendSearchHint,
                          prefixIcon: const Icon(IconsaxPlusLinear.search_normal_1),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: l10n.clearFilters,
                                  onPressed: () => setState(search.clear),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (results != null)
              SliverPadding(
                padding: padding.copyWith(top: 8),
                sliver: switch (results) {
                  AsyncValue(:final value?) when value.isEmpty => SliverToBoxAdapter(
                    child: Text(
                      l10n.friendSearchNone,
                      style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                  AsyncValue(:final value?) => SliverList.list(
                    children: [
                      for (final user in value)
                        FriendRow(
                          user: user,
                          showState: true,
                          onChanged: () => ref.invalidate(friendSearchProvider(query)),
                        ),
                    ],
                  ),
                  AsyncValue(:final error?) => SliverToBoxAdapter(
                    child: SelectableText.rich(
                      TextSpan(
                        text: '$error',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ),
                  _ => const SliverToBoxAdapter(child: LinearProgressIndicator()),
                },
              ),
            for (final (title, users, emphasized) in [
              (l10n.friendsReceived, overview.received, true),
              (l10n.friendsSent, overview.sent, false),
              (l10n.myFriends, overview.friends, false),
            ])
              if (users.isNotEmpty)
                SliverPadding(
                  padding: padding.copyWith(top: 24),
                  sliver: SliverList.list(
                    children: [
                      _SectionTitle(title: title, count: users.length, emphasized: emphasized),
                      for (final user in users) FriendRow(user: user),
                    ],
                  ),
                ),
            if (nobody && results == null)
              SliverPadding(
                padding: padding.copyWith(top: 32),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    spacing: 12,
                    children: [
                      Icon(IconsaxPlusLinear.profile_2user, size: 32, color: theme.colorScheme.onSurfaceVariant),
                      Flexible(child: Text(l10n.friendsEmpty, style: theme.textTheme.titleMedium)),
                    ],
                  ),
                ),
              ),
            const DefaultSliverBottomPadding(),
          ],
        ),
      ),
    );
  }
}

/// `Demandes reçues · 2`: the count in the accent colour when [emphasized].
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.count, this.emphasized = false});

  final String title;
  final int count;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          text: '$title · ',
          children: [
            TextSpan(
              text: '$count',
              style: TextStyle(color: emphasized ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        style: (emphasized ? theme.textTheme.titleLarge : theme.textTheme.titleMedium)?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// One user, no card: avatar, name, a subtitle, then the buttons of their state. A friend's row is one focusable
/// button to their profile, with a chevron.
class FriendRow extends ConsumerStatefulWidget {
  const FriendRow({required this.user, this.showState = false, this.onChanged, super.key});

  final FriendUser user;

  /// Search results: say where we stand (Ami, en attente).
  final bool showState;

  /// After an action, for lists the overview does not hold (search results).
  final VoidCallback? onChanged;

  @override
  ConsumerState<FriendRow> createState() => _FriendRowState();
}

class _FriendRowState extends ConsumerState<FriendRow> {
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final user = widget.user;
    final friend = user.state == FriendState.friend;
    final subtitle = switch (user.state) {
      FriendState.friend when user.since != null && !widget.showState => l10n.friendsSince(
        DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(user.since!.toLocal()),
      ),
      FriendState.friend when widget.showState => l10n.friendIsFriend,
      FriendState.sent when widget.showState => l10n.friendPending,
      _ => null,
    };
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        spacing: 16,
        children: [
          FriendAvatar(user: user, radius: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.name, style: theme.textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (friend)
            Icon(IconsaxPlusLinear.arrow_right_3, color: theme.colorScheme.onSurfaceVariant)
          else
            for (final action in friendActions(user.state))
              action == FriendAction.decline || action == FriendAction.cancel
                  ? TextButton(onPressed: busy ? null : () => run(action), child: Text(friendActionLabel(action, l10n)))
                  : FilledButton.tonal(
                      onPressed: busy ? null : () => run(action),
                      child: Text(friendActionLabel(action, l10n)),
                    ),
        ],
      ),
    );
    if (!friend) {
      return row;
    }
    return FlatButton(
      borderRadiusGeometry: BorderRadius.circular(12),
      onTap: () => context.router.push(FriendProfileRoute(userId: user.userId)),
      child: row,
    );
  }

  Future<void> run(FriendAction action) async {
    setState(() => busy = true);
    await runFriendAction(context, ref, action, widget.user);
    widget.onChanged?.call();
    if (mounted) {
      setState(() => busy = false);
    }
  }
}

String friendActionLabel(FriendAction action, AppLocalizations l10n) => switch (action) {
  FriendAction.request => l10n.friendActionRequest,
  FriendAction.accept => l10n.friendActionAccept,
  FriendAction.decline => l10n.friendActionDecline,
  FriendAction.cancel => l10n.friendActionCancel,
  FriendAction.remove => l10n.friendActionRemove,
};

/// Sends [action] for [user], refreshes the overview and says so; true when it went through.
Future<bool> runFriendAction(BuildContext context, WidgetRef ref, FriendAction action, FriendUser user) async {
  final l10n = context.localized;
  try {
    final state = await ref.read(friendsClientProvider).act(action, user.userId);
    ref.invalidate(friendsOverviewProvider);
    FladderSnack.show(switch (action) {
      // They had asked me: the request made us friends.
      FriendAction.request when state == FriendState.friend => l10n.friendDoneAccept,
      FriendAction.request => l10n.friendDoneRequest,
      FriendAction.accept => l10n.friendDoneAccept,
      FriendAction.decline => l10n.friendDoneDecline,
      FriendAction.cancel => l10n.friendDoneCancel,
      FriendAction.remove => l10n.friendDoneRemove,
    });
    return true;
  } catch (e, stackTrace) {
    FladderSnack.showException(e, stackTrace: stackTrace);
    return false;
  }
}

/// The user's Jellyfin picture, or their initials.
class FriendAvatar extends ConsumerWidget {
  const FriendAvatar({required this.user, this.radius = 20, super.key});

  final FriendUser user;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initials = Text(user.name.getInitials());
    // Jellyfin's user image, as the plugin documents it.
    final url = user.imageTag == null
        ? null
        : buildServerUriFromBase(
            ref.read(serverUrlProvider) ?? '',
            pathSegments: const ['UserImage'],
            queryParameters: {'userId': user.userId, 'tag': user.imageTag},
          );
    if (url == null) {
      return CircleAvatar(radius: radius, child: initials);
    }
    return CircleAvatar(
      radius: radius,
      foregroundImage: CachedNetworkImageProvider('$url', cacheManager: CustomCacheManager.instance),
      child: initials,
    );
  }
}
