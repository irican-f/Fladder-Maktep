import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_add_flow_state.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/models/jellybot/jellybot_problem_details.dart';
import 'package:fladder/providers/jellybot_books_provider.dart';
import 'package:fladder/screens/jellybot/widgets/add_flow_sheet.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/util/localization_helper.dart';

/// Admins: the sites that list a book, to follow or stop one by one. [onChanged] is called once the dialog is closed
/// when something changed, and again for an answer that comes after that: an add can take 30 seconds.
Future<void> showBookSitesDialog(BuildContext context, AddTitleDto group, VoidCallback onChanged) async {
  var open = true;
  var changed = false;
  await showDialog<void>(
    context: context,
    builder: (_) => BookSitesDialog(group: group, onChanged: () => open ? changed = true : onChanged()),
  );
  open = false;
  if (changed) {
    onChanged();
  }
}

class BookSitesDialog extends ConsumerStatefulWidget {
  final AddTitleDto group;
  final VoidCallback onChanged;
  const BookSitesDialog({required this.group, required this.onChanged, super.key});

  @override
  ConsumerState<BookSitesDialog> createState() => _BookSitesDialogState();
}

class _BookSitesDialogState extends ConsumerState<BookSitesDialog> {
  late final List<AddReleaseDto> _sites = widget.group.versions ?? const [];

  /// releaseRef → the link following the series there.
  late final Map<String, String?> _links = {for (final site in _sites) site.releaseRef ?? '': site.followedLinkId};

  /// Followed without a known link (a 409 does not name it): nothing to stop from here.
  final _followed = <String>{};
  final _busy = <String>{};

  Future<void> _run(String ref, Future<String> Function() action) async {
    // The button stays enabled while it works: on TV a disabled one would lose the focus.
    if (!_busy.add(ref)) {
      return;
    }
    setState(() {});
    final message = await action();
    if (mounted) {
      setState(() => _busy.remove(ref));
    }
    // Without a context, the app's own: the dialog may be closed by now.
    FladderSnack.show(message, context: mounted ? context : null);
  }

  Future<String> _add(String releaseRef) async {
    final l10n = context.localized;
    String failed(AddFlowFailure failure, [String? detail]) =>
        [addFlowFailureText(l10n, failure, book: true), ?detail].join(' ');
    try {
      final response = await ref.read(jellybotBookActionsProvider.notifier).add(widget.group, [releaseRef]);
      if (!response.isSuccessful) {
        final failure = bookAddFailureFromStatus(response.statusCode);
        if (failure == AddFlowFailure.alreadyAdded) {
          _followed.add(releaseRef);
          widget.onChanged();
        }
        return failed(failure, problemDetailFromResponse(response));
      }
      final link = response.body?.sites?.map((site) => site.crawlLinkId).nonNulls.firstOrNull;
      link == null ? _followed.add(releaseRef) : _links[releaseRef] = link;
      widget.onChanged();
      return l10n.bookSiteAdded;
    } on TimeoutException {
      return failed(AddFlowFailure.timedOut);
    } catch (_) {
      return failed(AddFlowFailure.network);
    }
  }

  Future<String> _stop(String releaseRef, String link) async {
    final l10n = context.localized;
    try {
      if (await ref.read(jellybotBookActionsProvider.notifier).stop(link)) {
        _links[releaseRef] = null;
        widget.onChanged();
        return l10n.bookSiteStopped;
      }
    } catch (_) {}
    return l10n.bookSiteStopFailed;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final language = bookLanguageOf(widget.group);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    Widget action(String releaseRef, {required bool autofocus}) {
      if (_followed.contains(releaseRef)) {
        return Text(l10n.bookFollowed, style: muted);
      }
      final link = _links[releaseRef];
      return OutlinedButton.icon(
        autofocus: autofocus,
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
        onPressed: () => _run(releaseRef, () => link == null ? _add(releaseRef) : _stop(releaseRef, link)),
        icon: _busy.contains(releaseRef)
            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Icon(link == null ? IconsaxPlusLinear.add : IconsaxPlusLinear.close_circle),
        label: Text(link == null ? l10n.jellybotAddButton : l10n.bookSiteStop),
      );
    }

    return AlertDialog(
      // From here a site is added without a summary: the language is said too.
      title: Text(
        [
          titleBesideLanguage(widget.group.title, language),
          ?language?.label(l10n),
          l10n.jellybotAddOtherVersions(_sites.length),
        ].join(' · '),
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(l10n.bookSitesHint, style: muted),
              for (final (index, site) in _sites.indexed)
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(site.providerName ?? l10n.unknown, style: theme.textTheme.titleMedium),
                          if ((site.title ?? '').isNotEmpty)
                            Text(site.title!, maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                        ],
                      ),
                    ),
                    action(site.releaseRef ?? '', autofocus: index == 0),
                  ],
                ),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.close))],
    );
  }
}
