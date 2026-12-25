import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellybot.swagger.dart';
import 'package:fladder/models/jellybot/jellybot_addition.dart';
import 'package:fladder/models/jellybot/jellybot_book.dart';
import 'package:fladder/providers/jellybot_access_provider.dart';
import 'package:fladder/providers/jellybot_additions_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/routes/auto_router.gr.dart';
import 'package:fladder/screens/jellybot/widgets/add_title_poster.dart';
import 'package:fladder/screens/jellybot/widgets/addition_status.dart';
import 'package:fladder/screens/jellybot/widgets/book_language_badge.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';

/// Mes ajouts (spec §6): one row per addition with its status, "Tous les ajouts" switch, refreshed when it opens or
/// comes back on screen, then every 30 s while shown. The page mounts it only while its tab is active.
class JellybotMyAddsView extends ConsumerStatefulWidget {
  final VoidCallback onAdd;
  const JellybotMyAddsView({required this.onAdd, super.key});

  @override
  ConsumerState<JellybotMyAddsView> createState() => _JellybotMyAddsViewState();
}

class _JellybotMyAddsViewState extends ConsumerState<JellybotMyAddsView> {
  static const _refreshEvery = Duration(seconds: 30);
  late final Timer _timer;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_refreshEvery, (_) => _refresh());
    _lifecycle = AppLifecycleListener(onShow: _refresh);
    // The tab's counter keeps the list alive: what it holds can be old.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  void _refresh() {
    // A window without the focus (inactive) is still on screen.
    final hidden = switch (WidgetsBinding.instance.lifecycleState) {
      AppLifecycleState.hidden || AppLifecycleState.paused || AppLifecycleState.detached => true,
      _ => false,
    };
    if (!mounted || hidden || !TickerMode.valuesOf(context).enabled) {
      return;
    }
    if (!ref.read(jellybotAdditionsProvider(all: ref.read(jellybotMyAddsShowAllProvider))).isLoading) {
      ref.invalidate(jellybotAdditionsProvider);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final showAll = ref.watch(jellybotMyAddsShowAllProvider);
    final provider = jellybotAdditionsProvider(all: showAll);
    final additions = ref.watch(provider);
    final isAdmin = ref.watch(userProvider.select((value) => value?.policy?.isAdministrator));
    final dPad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;
    final now = DateTime.now();

    final canAdd = canAddTitles(ref.watch(jellybotCanAddProvider));

    Widget message(String text, [Widget? action]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        spacing: 16,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          ?action,
        ],
      ),
    );

    final list = additions.value;
    final List<Widget> body = switch (additions) {
      _ when list != null && list.isEmpty => [
        canAdd
            ? message(
                l10n.jellybotMyAddsEmpty,
                FilledButton(autofocus: dPad, onPressed: widget.onAdd, child: Text(l10n.jellybotTabAdd)),
              )
            : message(l10n.jellybotAddNotAllowed),
      ],
      _ when list != null => [
        for (final (index, addition) in list.indexed)
          _AdditionRow(
            autofocus: dPad && index == 0,
            key: ValueKey(addition.id),
            addition: addition,
            meta: additionMeta(context, addition, showingAll: showAll, now: now),
            canRemove: canRemoveAddition(addition, showingAll: showAll),
            canRetry: canRetryAddition(addition, isAdministrator: isAdmin),
          ),
      ],
      AsyncError() => [
        message(
          l10n.jellybotMyAddsUnreachable,
          FilledButton(autofocus: dPad, onPressed: () => ref.invalidate(provider), child: Text(l10n.retry)),
        ),
      ],
      _ => [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: MergeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Text(l10n.jellybotAllAdds, style: theme.textTheme.bodyMedium),
                Switch(value: showAll, onChanged: ref.read(jellybotMyAddsShowAllProvider.notifier).set),
              ],
            ),
          ),
        ),
        Expanded(
          child: PullToRefresh(
            refreshOnStart: false,
            contextRefresh: false,
            autoFocus: false,
            displacement: 40,
            onRefresh: () async {
              try {
                ref.invalidate(provider);
                await ref.read(provider.future);
              } catch (_) {}
            },
            child: (context) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 32),
              children: body,
            ),
          ),
        ),
      ],
    );
  }
}

class _AdditionRow extends ConsumerWidget {
  final AdditionDto addition;
  final String meta;
  final bool canRemove;
  final bool canRetry;

  /// Takes the focus when the page opens.
  final bool autofocus;

  const _AdditionRow({
    required this.autofocus,
    required this.addition,
    required this.meta,
    required this.canRemove,
    required this.canRetry,
    super.key,
  });

  Future<void> _act(BuildContext context, Future<bool> Function() action, String done, String failed) async {
    var ok = false;
    try {
      ok = await action();
    } catch (_) {}
    if (context.mounted) {
      FladderSnack.show(ok ? done : failed, context: context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final color = additionStatusColor(context, addition);
    final id = addition.id ?? '';
    final actions = ref.read(jellybotAdditionActionsProvider.notifier);
    final language = additionLanguageOf(addition);
    final title = titleBesideLanguage(additionTitle(context, addition), language);

    final buttons = [
      if (canPlayAddition(addition))
        FilledButton(
          autofocus: autofocus,
          onPressed: () => context.router.push(DetailsRoute(id: addition.jellyfinItemId!.replaceAll('-', ''))),
          child: Text(isBookAddition(addition) ? l10n.bookRead : l10n.jellybotAdditionPlay),
        ),
      if (canRetry)
        OutlinedButton(
          autofocus: autofocus && !canPlayAddition(addition),
          onPressed: () => _act(
            context,
            () => actions.retry(id),
            l10n.jellybotAdditionRetryStarted,
            l10n.jellybotAdditionRetryFailed,
          ),
          child: Text(l10n.jellybotAdditionRetry),
        ),
      if (canRemove)
        OutlinedButton(
          autofocus: autofocus && !canPlayAddition(addition) && !canRetry,
          onPressed: () =>
              _act(context, () => actions.remove(id), l10n.jellybotAdditionRemoved, l10n.jellybotAdditionRemoveFailed),
          child: Text(l10n.jellybotAdditionRemove),
        ),
    ];

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (language != null) BookLanguageBadge(language),
            Text(
              meta,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        Row(
          spacing: 8,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 8),
            ),
            Flexible(
              child: Text(
                additionStatusText(context, addition),
                style: theme.textTheme.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        if (additionShowsProgress(addition))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: LinearProgressIndicator(
              value: additionProgressValue(addition),
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 16,
        children: [
          SizedBox(
            width: 64,
            child: AddTitlePoster(title: title, posterUrl: addition.posterUrl),
          ),
          Expanded(child: details),
          if (buttons.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: buttons),
        ],
      ),
    );

    // Rows without a button still take a D-pad stop, so the remote can scroll through the whole list.
    // Capped like the mockup, so the actions stay near the text on wide screens.
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: _FocusableRow(focusable: buttons.isEmpty, autofocus: autofocus && buttons.isEmpty, child: row),
      ),
    );
  }
}

class _FocusableRow extends StatefulWidget {
  final bool focusable;
  final bool autofocus;
  final Widget child;
  const _FocusableRow({required this.focusable, required this.autofocus, required this.child});

  @override
  State<_FocusableRow> createState() => _FocusableRowState();
}

class _FocusableRowState extends State<_FocusableRow> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: widget.autofocus,
      canRequestFocus: widget.focusable,
      skipTraversal: !widget.focusable,
      onFocusChange: (value) => setState(() => _focused = value),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(width: 2, color: _focused ? Theme.of(context).colorScheme.primary : Colors.transparent),
        ),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: widget.child),
      ),
    );
  }
}
