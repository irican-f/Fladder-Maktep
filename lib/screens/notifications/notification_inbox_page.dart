import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:markdown_widget/widget/markdown.dart';

import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/providers/notification_feed_provider.dart';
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
                    Expanded(child: Text(l10n.notifications, style: Theme.of(context).textTheme.headlineSmall)),
                    if ((page?.unreadCount ?? 0) > 0)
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
                  itemBuilder: (context, index) => _InboxRow(item: items[index]),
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
  const _InboxRow({required this.item});

  final FeedItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final text = feedItemText(item, context.localized);
    final unread = !item.read;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: unread ? colors.primaryContainer : null,
      child: ListTile(
        leading: Icon(switch (item.type) {
          FeedItem.message => IconsaxPlusLinear.message_text,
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
        onTap: () {
          if (unread) {
            ref.read(notificationFeedProvider.notifier).markRead(ids: [item.id]);
          }
          if (item.isFriend) {
            context.router.push(const FriendsRoute());
          } else if (item.itemId case final itemId?) {
            context.router.push(DetailsRoute(id: itemId));
          } else if (item.isMessage) {
            showMessageDialog(context, item);
          }
        },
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

/// An admin message in full: Markdown body, colour, link button.
Future<void> showMessageDialog(BuildContext context, FeedItem item) {
  final text = feedItemText(item, context.localized);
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
          if (item.actionUrl case final url? when item.actionLabel != null)
            FilledButton.tonal(onPressed: () => launchUrl(dialogContext, url), child: Text(item.actionLabel!)),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(dialogContext.localized.close)),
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
  if (item == null) {
    return;
  }
  _shownPopups.add(item.id);
  await showMessageDialog(context, item);
  await ref.read(notificationFeedProvider.notifier).markRead(ids: [item.id]);
}
