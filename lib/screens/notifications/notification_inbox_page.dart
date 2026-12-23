import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:markdown_widget/widget/markdown.dart';

import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/providers/notification_feed_provider.dart';
import 'package:fladder/providers/video_player_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/home_screen.dart';
import 'package:fladder/screens/shared/media/external_urls.dart';
import 'package:fladder/screens/shared/nested_scaffold.dart';
import 'package:fladder/screens/shared/nested_sliver_appbar.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/humanize_duration.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/sliver_list_padding.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';
import 'package:fladder/widgets/shared/tv_focus_card.dart';

/// The JellyMaktep inbox: every source, newest first. A row opens its title or its message and marks it read.
@RoutePage()
class NotificationInboxPage extends ConsumerWidget {
  const NotificationInboxPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final padding = AdaptiveLayout.adaptivePadding(context);
    final page = ref.watch(notificationFeedProvider).value;
    final items = page?.items ?? const <FeedItem>[];
    return PullToRefresh(
      refreshOnStart: false,
      contextRefresh: false,
      onRefresh: () async => ref.invalidate(notificationFeedProvider),
      child: (context) => NestedScaffold(
        body: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          controller: AdaptiveLayout.scrollOf(context, HomeTabs.notifications),
          slivers: [
            if (AdaptiveLayout.viewSizeOf(context) == ViewSize.phone)
              NestedSliverAppBar(parent: context, route: LibrarySearchRoute())
            else
              const DefaultSliverTopBadding(),
            SliverPadding(
              padding: padding,
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.notifications,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    if ((page?.unreadCount ?? 0) > 0)
                      // The words leave no room for the title on a phone.
                      if (AdaptiveLayout.viewSizeOf(context) == ViewSize.phone)
                        IconButton(
                          onPressed: () => ref.read(notificationFeedProvider.notifier).markRead(all: true),
                          tooltip: l10n.notificationMarkAllRead,
                          icon: const Icon(IconsaxPlusLinear.tick_square),
                        )
                      else
                        TextButton.icon(
                          onPressed: () => ref.read(notificationFeedProvider.notifier).markRead(all: true),
                          icon: const Icon(IconsaxPlusLinear.tick_square),
                          label: Text(l10n.notificationMarkAllRead),
                        ),
                  ],
                ),
              ),
            ),
            if (items.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: Center(child: Text(l10n.notificationInboxEmpty)))
            else
              SliverPadding(
                padding: padding,
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) => _InboxRow(item: items[index], autofocus: index == 0),
                ),
              ),
            const DefaultSliverBottomPadding(),
          ],
        ),
      ),
    );
  }
}

class _InboxRow extends ConsumerWidget {
  const _InboxRow({required this.item, this.autofocus = false});

  final FeedItem item;

  /// The first row takes focus on TV, so the remote has somewhere to start.
  final bool autofocus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final text = feedItemText(item, context.localized);
    final unread = !item.read;
    return TvFocusCard(
      color: unread ? colors.primaryContainer : null,
      autofocus: autofocus,
      onTap: () {
        if (unread) {
          ref.read(notificationFeedProvider.notifier).markRead(ids: [item.id]);
        }
        if (item.isFriend) {
          context.router.push(const FriendsRoute());
        } else if (item.isMessage) {
          showMessageDialog(context, item);
        } else if (item.itemId case final itemId?) {
          context.router.push(DetailsRoute(id: itemId));
        }
      },
      // The card is the one focus stop (a ListTile is focusable on TV even without onTap).
      child: ExcludeFocus(
        child: ListTile(
          leading: Icon(switch (item.type) {
            FeedItem.message => IconsaxPlusLinear.message_text,
            _ when item.isBooks => IconsaxPlusLinear.book_1,
            FeedItem.jellybotReady => IconsaxPlusLinear.import_3,
            _ when item.isFriend => IconsaxPlusLinear.profile_2user,
            _ when item.kind == 'Movie' => IconsaxPlusLinear.video_play,
            _ => IconsaxPlusLinear.video_vertical,
          }, color: item.isMessage ? messageColor(item.color, colors) : (unread ? colors.onPrimaryContainer : null)),
          title: Text(
            text.title,
            style: TextStyle(fontWeight: unread ? FontWeight.bold : null),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: text.body.isEmpty
              ? null
              : Text(markdownPreview(text.body), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(item.date?.timeAgo(context) ?? '', style: Theme.of(context).textTheme.labelSmall),
        ),
      ),
    );
  }
}

/// The admin's colour for a message; `white` (the default) follows the theme.
Color? messageColor(String? color, ColorScheme colors) => switch (color) {
  'green' => Colors.green,
  'blue' => Colors.blue,
  'yellow' => Colors.amber,
  'red' => colors.error,
  _ => null,
};

/// A message's one button: its title in the app when it has one ([FeedItem.itemId]), else its web link; null without.
({String label, VoidCallback open})? messageAction(BuildContext context, FeedItem item) {
  final label = item.actionLabel?.isNotEmpty == true ? item.actionLabel : null;
  if (item.itemId case final itemId?) {
    return (
      label: label ?? context.localized.serverMessageViewItem,
      open: () => context.router.push(DetailsRoute(id: itemId)),
    );
  }
  // A TV has no browser: no web-link button there.
  if (AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad) {
    return null;
  }
  if ((label, item.actionUrl) case (final label?, final url?)) {
    return (label: label, open: () => launchUrl(context, url));
  }
  return null;
}

/// An admin message in full: Markdown body, colour, button.
Future<void> showMessageDialog(BuildContext context, FeedItem item) {
  final action = messageAction(context, item);
  final text = feedItemText(item, context.localized);
  final dPad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final color = messageColor(item.color, Theme.of(dialogContext).colorScheme);
      return AlertDialog(
        icon: Icon(IconsaxPlusBold.message_text, color: color),
        title: Text(text.title),
        shape: color == null
            ? null
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
                side: BorderSide(color: color, width: 2),
              ),
        content: SizedBox(width: 480, child: MarkdownWidget(data: text.body, shrinkWrap: true)),
        actions: [
          if (action != null)
            FilledButton.tonal(
              autofocus: dPad,
              onPressed: () {
                if (item.itemId != null) Navigator.of(dialogContext).pop();
                action.open();
              },
              child: Text(action.label),
            ),
          TextButton(
            autofocus: dPad && action == null,
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(dialogContext.localized.close),
          ),
        ],
      );
    },
  );
}

/// Popup ids already shown in this session, so one closed while its "read" call is in flight does not come back.
final _shownPopups = <String>{};

/// Shows the next unread "popup" message of [page], then marks it read on the server (every device).
Future<void> showNextPopup(BuildContext context, WidgetRef ref, FeedPage? page) async {
  final item = popupToShow(page?.items ?? const [], _shownPopups);
  // Never over a film: it shows at the next feed reload instead.
  if (item == null || ref.read(isVideoPlayerRouteOpenProvider)) {
    return;
  }
  _shownPopups.add(item.id);
  await showMessageDialog(context, item);
  await ref.read(notificationFeedProvider.notifier).markRead(ids: [item.id]);
}

/// Banner ids closed in this session, so one does not come back while its "read" call is in flight.
final _closedBanners = <String>{};

/// The newest unread "banner" message, as a strip above the home rows: tap = the full message, button, close = read on
/// every device (the next banner then shows). Nothing without the plugin or a banner.
class MessageBanner extends ConsumerStatefulWidget {
  const MessageBanner({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  @override
  ConsumerState<MessageBanner> createState() => _MessageBannerState();
}

class _MessageBannerState extends ConsumerState<MessageBanner> {
  @override
  Widget build(BuildContext context) {
    final item = bannerToShow(ref.watch(notificationFeedProvider).value?.items ?? const [], _closedBanners);
    if (item == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final color = messageColor(item.color, theme.colorScheme) ?? theme.colorScheme.primary;
    final action = messageAction(context, item);
    final body = markdownPreview(item.body ?? '');
    final dPad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    void close() {
      setState(() => _closedBanners.add(item.id));
      ref.read(notificationFeedProvider.notifier).markRead(ids: [item.id]);
    }

    // Same layout everywhere: the text, then the button and "Fermer" side by side, left-aligned like the slider's
    // play button above, so on TV Down/Up land on them and Left/Right move between them.
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(IconsaxPlusBold.message_text, color: color),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                if (item.title?.isNotEmpty == true)
                  Text(item.title!, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                // ponytail: plain-text preview on 2 lines; the full Markdown is in the dialog on tap.
                if (body.isNotEmpty) Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    spacing: 8,
                    children: [
                      if (action != null) FilledButton.tonal(onPressed: action.open, child: Text(action.label)),
                      TextButton(onPressed: close, child: Text(context.localized.close)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    // Focus on one of its buttons (TV) scrolls the whole banner into view, not just the button.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused) Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 200));
      },
      child: Padding(
        padding: widget.padding,
        child: Card(
          margin: EdgeInsets.zero,
          color: Color.alphaBlend(color.withValues(alpha: 0.16), theme.colorScheme.surfaceContainerHigh),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: color.withValues(alpha: 0.6)),
          ),
          clipBehavior: Clip.antiAlias,
          // TV: no InkWell at all. In directional navigation an InkWell takes focus even disabled, and the strip then
          // caught the remote with nothing to do; the buttons are the targets, the full message stays in the inbox.
          child: dPad ? content : InkWell(onTap: () => showMessageDialog(context, item), child: content),
        ),
      ),
    );
  }
}
