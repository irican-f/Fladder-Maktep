import 'dart:async';
import 'dart:developer';

import 'package:material_ui/material_ui.dart';

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/l10n/generated/app_localizations.dart';
import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/syncing/download_stream.dart';
import 'package:fladder/models/syncing/sync_item.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/connectivity_provider.dart' hide ConnectionState;
import 'package:fladder/providers/items/book_details_provider.dart';
import 'package:fladder/providers/settings/book_viewer_settings_provider.dart';
import 'package:fladder/providers/settings/client_settings_provider.dart';
import 'package:fladder/providers/sync/sync_provider_books.dart';
import 'package:fladder/providers/sync_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/shared/adaptive_dialog.dart';
import 'package:fladder/screens/shared/default_alert_dialog.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/books/book_downloads.dart';
import 'package:fladder/util/books/book_labels.dart';
import 'package:fladder/util/books/reading_progress.dart';
import 'package:fladder/util/free_space.dart' if (dart.library.js_interop) 'package:fladder/util/free_space_web.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/util/size_formatting.dart';

extension BookProviderDownloads on BookProviderModel {
  /// The books of this series that are on this device or on their way.
  DownloadedBooksProvider get downloadsProvider => downloadedBooksProvider(
    folderId: parentModel?.id,
    bookIds: parentModel == null ? chapters.map((book) => book.id).join(',') : '',
  );
}

/// From a menu or a list. A book that is not on this device is downloaded right away; otherwise, and for a series, the
/// choices open.
Future<void> showBookDownloads(BuildContext context, ItemBaseModel item) async {
  final container = ProviderScope.containerOf(context, listen: false);
  BookModel? book;
  try {
    book = item is BookModel ? item : await _firstBook(container, item.id);
  } catch (e) {
    log('Unable to look for the books of a series: $e');
  }
  if (!context.mounted) {
    return;
  }
  if (book == null) {
    await _showLocal(context, container, item);
    return;
  }
  final provider = bookDetailsProvider(book.id);
  final subscription = container.listen(provider, (_, _) {});
  try {
    if (subscription.read().chapters.isEmpty) {
      await container.read(provider.notifier).fetchDetails(book);
    }
    final details = subscription.read();
    final isThere = item is BookModel && await container.read(syncProvider.notifier).getSyncedItem(item.id) != null;
    if (!context.mounted) {
      return;
    }
    if (item is BookModel && !isThere) {
      final loaded = details.chapters.firstWhereOrNull((e) => e.id == item.id) ?? item;
      await downloadBooksAfterCheck(
        context,
        withRepaired([loaded], details.progress),
        progress: details.progress,
        folder: details.parentModel,
      );
    } else {
      final only = item is BookModel ? details.chapters.where((e) => e.id == item.id).toList() : null;
      await _showSheet(context, details, only: only);
    }
  } catch (e) {
    log('Unable to open the downloads of a book: $e');
    if (context.mounted) {
      await _showLocal(context, container, item);
    }
  } finally {
    subscription.close();
  }
}

/// Without an answer of the server, or when it no longer has [item]: what is here can still be deleted.
Future<void> _showLocal(BuildContext context, ProviderContainer container, ItemBaseModel item) async {
  final details = await container.read(syncProvider.notifier).localBooks(item);
  if (!context.mounted) {
    return;
  }
  if (details == null) {
    FladderSnack.show(context.localized.bookDownloadUnable, context: context);
  } else {
    await _showSheet(context, details, only: item is BookModel ? details.chapters : null);
  }
}

Future<BookModel?> _firstBook(ProviderContainer container, String folderId) async =>
    (await container.read(jellyApiProvider).itemsGet(parentId: folderId, recursive: true)).body?.items
        .whereType<BookModel>()
        .firstOrNull;

Future<void> _showSheet(BuildContext context, BookProviderModel details, {List<BookModel>? only}) => showDialogAdaptive(
  context: context,
  builder: (_) => BookDownloadSheet(details: details, only: only),
);

/// More books than this and the size is worked out from a sample: one request each.
const _measured = 60;

typedef _Measure = ({int total, bool isExact, Map<String, int> sizes});

Future<_Measure> _measure(SyncNotifier sync, List<BookModel> books) async {
  final step = books.length / _measured;
  final sample = step <= 1 ? books : [for (var i = 0; i < _measured; i++) books[(i * step).floor()]];
  final sizes = <String, int>{};
  for (final some in sample.slices(6)) {
    await Future.wait(
      some.map((book) async {
        final size = (await sync.remoteFile(book.id))?.size;
        if (size != null) {
          sizes[book.id] = size;
        }
      }),
    );
  }
  final known = sizes.values.sum;
  return (
    total: sizes.isEmpty ? 0 : (known / sizes.length * books.length).round(),
    isExact: sizes.length == books.length,
    sizes: sizes,
  );
}

/// Says how big it is, checks that it fits, asks when it is above the limit of the settings, then downloads. True once
/// the downloads are waiting their turn.
Future<bool> downloadBooksAfterCheck(
  BuildContext context,
  List<BookModel> books, {
  required ReadingProgress progress,
  ItemBaseModel? folder,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final l10n = context.localized;
  final sync = container.read(syncProvider.notifier);
  void tell(String text) {
    if (context.mounted) {
      FladderSnack.show(text, context: context);
    }
  }

  if (!(container.read(userProvider)?.canDownload ?? false)) {
    tell(l10n.bookNoDownloadRight);
    return false;
  }
  if (!await sync.chooseSaveDirectory(context)) {
    return false;
  }
  try {
    final missing = <BookModel>[];
    for (final book in books) {
      if (await sync.bookFile(book.id) == null) {
        missing.add(book);
      }
    }
    if (missing.isEmpty) {
      tell(l10n.bookDownloadNothing);
      return false;
    }
    final measure = await _measure(sync, missing);
    final formatted = measure.total.localizedByteFormat(l10n)!;
    final size = measure.sizes.isEmpty
        ? l10n.bookDownloadUnknownSize
        : measure.isExact
        ? formatted
        : l10n.bookDownloadAbout(formatted);
    final free = await freeSpace(sync.syncPath ?? '');
    if (free != null && measure.total > free) {
      tell(l10n.bookDownloadNoSpace(size, free.localizedByteFormat(l10n)!));
      return false;
    }
    final count = booksCountText(l10n, missing, progress);
    final limit = container.read(bookViewerSettingsProvider).downloadAskAbove * 1024 * 1024;
    if (measure.total >= limit || measure.sizes.isEmpty) {
      var agreed = false;
      if (!context.mounted) {
        return false;
      }
      await showDefaultActionDialog(
        context,
        l10n.bookDownloadConfirm(count, size),
        null,
        (context) {
          agreed = true;
          Navigator.of(context).pop();
        },
        l10n.bookDownload,
        (context) => Navigator.of(context).pop(),
        l10n.cancel,
      );
      if (!agreed) {
        return false;
      }
    }
    await sync.downloadBooks(missing, folder: folder, sizes: measure.sizes);
    tell(l10n.bookDownloadStarted(count, size));
    return true;
  } catch (e) {
    log('Unable to download books: $e');
    tell(l10n.bookDownloadUnable);
    return false;
  }
}

/// State of one book in a list: on its way with its progress, failed, or there.
class BookDownloadIcon extends ConsumerWidget {
  final SyncedItem item;
  const BookDownloadIcon({required this.item, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final download = ref.watch(downloadTasksProvider(item.id));
    final state = bookDownloadState(item, download);
    return Semantics(
      label: _stateText(context.localized, state, download, onlyWifi: _onlyWifi(ref)),
      child: SizedBox.square(
        dimension: 20,
        child: switch (state) {
          BookDownloadState.none => null,
          BookDownloadState.running => CircularProgressIndicator(
            strokeWidth: 2.5,
            value: download.progress > 0 ? download.progress : null,
          ),
          BookDownloadState.waiting => Icon(Icons.schedule_rounded, size: 18, color: colors.onSurfaceVariant),
          BookDownloadState.failed => Icon(Icons.error_outline_rounded, size: 18, color: colors.error),
          BookDownloadState.ready => Icon(Icons.download_done_rounded, size: 18, color: colors.primary),
        },
      ),
    );
  }
}

bool _onlyWifi(WidgetRef ref) => ref.watch(clientSettingsProvider.select((value) => value.requireWifi));

String _stateText(AppLocalizations l10n, BookDownloadState state, DownloadStream download, {required bool onlyWifi}) =>
    switch (state) {
      BookDownloadState.none => l10n.bookDownload,
      BookDownloadState.waiting => onlyWifi ? l10n.bookDownloadWaitingWifi : l10n.bookDownloadWaiting,
      BookDownloadState.running => l10n.jellybotStatusDownloading((download.progress.clamp(0, 1) * 100).round()),
      BookDownloadState.failed => l10n.bookDownloadFailed,
      BookDownloadState.ready => l10n.bookOnDevice,
    };

/// Where films have their download button.
class BookDownloadButton extends ConsumerWidget {
  final BookProviderModel details;
  const BookDownloadButton({required this.details, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(details.downloadsProvider).value?.values ?? const <SyncedItem>[];
    final canDownload = ref.watch(userProvider.select((value) => value?.canDownload ?? false));
    if (details.chapters.isEmpty || !canDownload && downloads.isEmpty) {
      return const SizedBox.shrink();
    }
    final states = [for (final item in downloads) bookDownloadState(item, ref.watch(downloadTasksProvider(item.id)))];
    // What needs attention first.
    final shown = [
      BookDownloadState.failed,
      BookDownloadState.running,
      BookDownloadState.waiting,
      BookDownloadState.ready,
    ].firstWhereOrNull(states.contains);
    final item = shown == null ? null : downloads.elementAt(states.indexOf(shown));
    return IconButton(
      tooltip: item == null ? context.localized.bookDownload : context.localized.bookDownloadsTitle,
      onPressed: () => _showSheet(context, details),
      icon: item == null ? const Icon(Icons.download_rounded) : BookDownloadIcon(item: item),
    );
  }
}

/// What to download of a series, what is on this device, and what to delete.
class BookDownloadSheet extends ConsumerStatefulWidget {
  final BookProviderModel details;

  /// A single book, from its menu.
  final List<BookModel>? only;
  const BookDownloadSheet({required this.details, this.only, super.key});

  @override
  ConsumerState<BookDownloadSheet> createState() => _BookDownloadSheetState();
}

class _BookDownloadSheetState extends ConsumerState<BookDownloadSheet> {
  bool _busy = false;

  BookProviderModel get _details => widget.details;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete(List<SyncedItem> items) async {
    final l10n = context.localized;
    var agreed = false;
    await showDefaultAlertDialog(
      context,
      l10n.bookDelete,
      l10n.bookDeleteConfirm(l10n.bookCount(items.length)),
      (context) {
        agreed = true;
        Navigator.of(context).pop();
      },
      l10n.delete,
      (context) => Navigator.of(context).pop(),
      l10n.cancel,
    );
    if (agreed && mounted) {
      await _run(() async {
        if (!await ref.read(syncProvider.notifier).removeBooks(items) && mounted) {
          FladderSnack.show(l10n.bookDeleteFailed, context: context);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final theme = Theme.of(context);
    final offline = ref.watch(offlineStateProvider);
    final canDownload = ref.watch(userProvider.select((value) => value?.canDownload ?? false));
    final only = widget.only;
    final all = only ?? _details.chapters;
    final downloads = ref.watch(_details.downloadsProvider).value ?? const <String, SyncedItem>{};
    // In the order of the series.
    final rows = [
      for (final book in all)
        if (downloads[book.id] case final item?) (book: book, item: item),
      // Those the server no longer has.
      if (only == null)
        for (final item in downloads.values)
          if (item.itemModel case final BookModel book when !all.any((e) => e.id == book.id)) (book: book, item: item),
    ];
    final ready = rows.where((row) => row.item.videoFile.existsSync()).toList();
    final size = ready.map((row) => row.item.videoFile.lengthSync()).sum;
    final read = ready.where((row) => _details.progress.isRead(row.book)).map((row) => row.item).toList();
    final settings = ref.watch(bookViewerSettingsProvider);
    final dPad = AdaptiveLayout.inputDeviceOf(context) == InputDevice.dPad;

    void setNext(int value) =>
        ref.read(bookViewerSettingsProvider.notifier).update((state) => state.copyWith(downloadNext: value));

    Widget choice(BookChoice choice, String label, {bool autofocus = false, Widget? trailing}) {
      final books = chooseBooks(choice, _details.progress, count: settings.downloadNext);
      final missing = books.where((book) => !(downloads[book.id]?.videoFile.existsSync() ?? false)).toList();
      return Row(
        spacing: 8,
        children: [
          Expanded(
            child: ListTile(
              autofocus: autofocus,
              enabled: !_busy && !offline && missing.isNotEmpty,
              leading: const Icon(Icons.download_rounded),
              title: Text(label),
              subtitle: Text(booksCountText(l10n, missing, _details.progress)),
              onTap: () => _run(
                () =>
                    downloadBooksAfterCheck(context, books, progress: _details.progress, folder: _details.parentModel),
              ),
            ),
          ),
          ?trailing,
        ],
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 640),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  only == null ? l10n.bookDownloadsTitle : only.first.displayTitle(l10n),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                autofocus: dPad && (offline || !canDownload || only != null),
                tooltip: l10n.close,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          Text(
            ready.isEmpty
                ? l10n.bookNothingOnDevice
                : l10n.bookOnDeviceCount(ready.length, size.localizedByteFormat(l10n)!),
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(spacing: 8, children: [const LinearProgressIndicator(), Text(l10n.bookDownloadMeasuring)]),
            ),
          // Offline the rights of the account may not be known.
          if (!canDownload && !offline)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text(l10n.bookNoDownloadRight))
          else if (only == null) ...[
            const SizedBox(height: 12),
            if (all.length > 1) ...[
              choice(
                BookChoice.next,
                l10n.bookDownloadNext(settings.downloadNext),
                autofocus: dPad,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.bookFewer,
                      onPressed: settings.downloadNext > 1 ? () => setNext(settings.downloadNext - 1) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    IconButton(
                      tooltip: l10n.bookMore,
                      onPressed: () => setNext(settings.downloadNext + 1),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ),
              choice(BookChoice.unread, l10n.bookDownloadUnread),
            ],
            choice(
              BookChoice.all,
              all.length > 1 ? l10n.bookDownloadAll : l10n.bookDownloadThis,
              autofocus: dPad && all.length == 1,
            ),
            if (all.length > 1)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text(
                  l10n.bookDownloadNotAutomatic,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
          ],
          if (rows.isNotEmpty) ...[
            const Divider(height: 24),
            for (final (:book, :item) in rows)
              _DownloadedRow(
                key: ValueKey(book.id),
                book: book,
                item: item,
                onDelete: _busy ? null : () => _delete([item]),
              ),
          ],
          if (only == null && rows.length > 1) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (read.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _delete(read),
                    icon: const Icon(Icons.delete_sweep_rounded),
                    label: Text(l10n.bookDeleteRead(read.length)),
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                  onPressed: _busy ? null : () => _delete(rows.map((row) => row.item).toList()),
                  icon: const Icon(Icons.delete_rounded),
                  label: Text(l10n.bookDeleteAll),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DownloadedRow extends ConsumerWidget {
  final BookModel book;
  final SyncedItem item;
  final VoidCallback? onDelete;
  const _DownloadedRow({required this.book, required this.item, required this.onDelete, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.localized;
    final download = ref.watch(downloadTasksProvider(item.id));
    final state = bookDownloadState(item, download);
    final isReady = state == BookDownloadState.ready;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: BookDownloadIcon(item: item),
      title: Text(book.unitTitle(l10n), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          _stateText(l10n, state, download, onlyWifi: _onlyWifi(ref)),
          if (isReady) item.videoFile.lengthSync().localizedByteFormat(l10n)!,
        ].join(' · '),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state == BookDownloadState.failed)
            IconButton(
              tooltip: l10n.retry,
              onPressed: () => ref.read(syncProvider.notifier).downloadBookAgain(item.id),
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(
            tooltip: isReady ? l10n.bookDelete : l10n.bookDownloadStop,
            // Nothing is lost by stopping.
            onPressed: isReady ? onDelete : () => ref.read(syncProvider.notifier).removeBooks([item]),
            icon: Icon(isReady ? Icons.delete_outline_rounded : Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}
