import 'package:material_ui/material_ui.dart';

import 'package:auto_route/auto_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_plus/iconsax_plus.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/models/item_base_model.dart';
import 'package:fladder/models/notifications/notification_feed.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/control_panel/control_extensions_provider.dart';
import 'package:fladder/screens/notifications/notification_inbox_page.dart';
import 'package:fladder/screens/settings/settings_scaffold.dart';
import 'package:fladder/screens/settings/widgets/settings_label_divider.dart';
import 'package:fladder/screens/shared/default_alert_dialog.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/user_icon.dart';
import 'package:fladder/util/localization_helper.dart';
import 'package:fladder/widgets/shared/filled_button_await.dart';
import 'package:fladder/widgets/shared/pull_to_refresh.dart';
import 'package:fladder/widgets/shared/search_picker_field.dart';

/// JellyMaktep's settings: server messages (list in display order, create, edit, delete, reorder, broadcast).
@RoutePage()
class ControlJellyMaktepPage extends ConsumerStatefulWidget {
  const ControlJellyMaktepPage({super.key});

  @override
  ConsumerState<ControlJellyMaktepPage> createState() => _ControlJellyMaktepPageState();
}

class _ControlJellyMaktepPageState extends ConsumerState<ControlJellyMaktepPage> {
  final broadcast = TextEditingController();

  @override
  void dispose() {
    broadcast.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(adminMessagesProvider);
    final notifier = ref.read(adminMessagesProvider.notifier);
    return PullToRefresh(
      refreshOnStart: false,
      onRefresh: () => ref.refresh(adminMessagesProvider.future),
      child: (context) => SettingsScaffold(
        label: 'JellyMaktep',
        itemSpacing: 8,
        items: [
          SettingsLabelDivider(label: context.localized.serverMessageBroadcast),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: TextField(
                    controller: broadcast,
                    maxLength: 2000,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(hintText: context.localized.serverMessageBroadcastHint),
                  ),
                ),
                FilledButtonAwait(
                  onPressed: () => _run(context, () async {
                    if (broadcast.text.trim().isEmpty) return;
                    await notifier.broadcast(broadcast.text.trim());
                    broadcast.clear();
                    if (context.mounted) FladderSnack.show(context.localized.serverMessageSent, context: context);
                  }),
                  child: const Icon(IconsaxPlusLinear.send_1),
                ),
              ],
            ),
          ),
          SettingsLabelDivider(label: context.localized.serverMessages),
          ...switch (messages) {
            AsyncData(:final value) => [
              if (value.isEmpty) ListTile(title: Text(context.localized.serverMessagesEmpty)),
              for (final (index, message) in value.indexed)
                ListTile(
                  leading: Icon(switch (message.delivery) {
                    'popup' => IconsaxPlusBold.message_notif,
                    'banner' => IconsaxPlusBold.flag,
                    _ => IconsaxPlusBold.message_text,
                  }, color: messageColor(message.color, Theme.of(context).colorScheme)),
                  title: Text(message.title.isEmpty ? markdownPreview(message.body) : message.title),
                  subtitle: Text(_status(context, message), maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => _edit(context, message),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: context.localized.moveUp,
                        onPressed: index == 0 ? null : () => _run(context, () => notifier.move(index, -1)),
                        icon: const Icon(IconsaxPlusLinear.arrow_up_2),
                      ),
                      IconButton(
                        tooltip: context.localized.moveDown,
                        onPressed: index == value.length - 1
                            ? null
                            : () => _run(context, () => notifier.move(index, 1)),
                        icon: const Icon(IconsaxPlusLinear.arrow_down_1),
                      ),
                      IconButton(
                        tooltip: context.localized.delete,
                        onPressed: () => showDefaultAlertDialog(
                          context,
                          context.localized.serverMessageDeleteTitle,
                          message.title,
                          (dialogContext) {
                            Navigator.of(dialogContext).pop();
                            return _run(context, () => notifier.delete(message.id));
                          },
                          context.localized.delete,
                          (dialogContext) => Navigator.of(dialogContext).pop(),
                          context.localized.cancel,
                        ),
                        icon: const Icon(IconsaxPlusLinear.trash),
                      ),
                    ],
                  ),
                ),
            ],
            AsyncError(:final error) => [ListTile(title: Text('${context.localized.error}: $error'))],
            _ => [const Center(child: CircularProgressIndicator())],
          },
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: () => _edit(context, const ServerMessage()),
                icon: const Icon(IconsaxPlusLinear.add),
                label: Text(context.localized.serverMessageNew),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Audience, delivery and schedule on one line.
  String _status(BuildContext context, ServerMessage message) {
    final l10n = context.localized;
    final now = DateTime.now();
    return [
      _audienceLabel(context, message.audience),
      _deliveryLabel(context, message.delivery),
      if (message.endUtc?.isBefore(now) == true)
        l10n.serverMessageEnded
      else if (message.startUtc?.isAfter(now) == true)
        '${l10n.serverMessageScheduled} ${_date(context, message.startUtc)}',
      if (message.endUtc != null && message.endUtc!.isAfter(now))
        '${l10n.serverMessageEnd} ${_date(context, message.endUtc)}',
    ].join(' · ');
  }

  Future<void> _edit(BuildContext context, ServerMessage message) async {
    final users = (await ref.read(jellyApiProvider).getAllUsers()).body ?? const <AccountModel>[];
    if (!context.mounted) return;
    final saved = await showDialog<ServerMessage>(
      context: context,
      builder: (context) => _MessageEditor(message: message, users: users),
    );
    if (saved != null && context.mounted) {
      await _run(context, () => ref.read(adminMessagesProvider.notifier).save(saved));
    }
  }
}

Future<void> _run(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) FladderSnack.show('${context.localized.error}: $e', context: context);
  }
}

String _deliveryLabel(BuildContext context, String delivery) => switch (delivery) {
  'popup' => context.localized.serverMessageDeliveryPopup,
  'banner' => context.localized.serverMessageDeliveryBanner,
  _ => context.localized.serverMessageDeliveryInbox,
};

String _audienceLabel(BuildContext context, String audience) => switch (audience) {
  'users' => context.localized.serverMessageAudienceUsers,
  'admins' => context.localized.serverMessageAudienceAdmins,
  _ => context.localized.serverMessageAudienceAll,
};

String _date(BuildContext context, DateTime? date) => date == null
    ? ''
    : '${MaterialLocalizations.of(context).formatShortDate(date.toLocal())} '
          '${TimeOfDay.fromDateTime(date.toLocal()).format(context)}';

/// The plugin's user id form (no dashes, lower case).
String _plainId(String id) => id.replaceAll('-', '').toLowerCase();

/// Create or edit one message; pops the edited message, or null on cancel.
class _MessageEditor extends ConsumerStatefulWidget {
  final ServerMessage message;
  final List<AccountModel> users;
  const _MessageEditor({required this.message, required this.users});

  @override
  ConsumerState<_MessageEditor> createState() => _MessageEditorState();
}

class _MessageEditorState extends ConsumerState<_MessageEditor> {
  late final title = TextEditingController(text: widget.message.title);
  late final body = TextEditingController(text: widget.message.body);
  late final actionLabel = TextEditingController(text: widget.message.actionLabel);
  late final actionUrl = TextEditingController(text: widget.message.actionUrl);
  late String color = widget.message.color;
  late String delivery = widget.message.delivery;
  late String audience = widget.message.audience;
  late final targets = {for (final id in widget.message.targetUserIds) _plainId(id)};
  late DateTime? start = widget.message.startUtc?.toLocal();
  late DateTime? end = widget.message.endUtc?.toLocal();

  /// The button opens a title in the app ([itemId]) instead of a web link.
  late bool linkItem = widget.message.itemId != null;
  late String? itemId = widget.message.itemId;
  late String? itemName = widget.message.itemName;

  /// The linked title's details (poster, year, type); fetched once for a saved message.
  ItemBaseModel? item;

  @override
  void initState() {
    super.initState();
    if (itemId case final id?) {
      ref.read(jellyApiProvider).usersUserIdItemsItemIdGet(itemId: id).then((response) {
        if (mounted && itemId == id && response.body != null) setState(() => item = response.body);
      });
    }
  }

  @override
  void dispose() {
    for (final controller in [title, body, actionLabel, actionUrl]) {
      controller.dispose();
    }
    super.dispose();
  }

  ServerMessage get _edited {
    String? text(TextEditingController controller) => controller.text.trim().isEmpty ? null : controller.text.trim();
    return ServerMessage(
      id: widget.message.id,
      title: title.text.trim(),
      body: body.text.trim(),
      color: color,
      delivery: delivery,
      audience: audience,
      targetUserIds: targets.toList(),
      startUtc: start,
      endUtc: end,
      actionLabel: text(actionLabel),
      actionUrl: linkItem ? null : text(actionUrl),
      itemId: linkItem ? itemId : null,
      itemName: linkItem ? itemName : null,
    );
  }

  /// Movies and series matching [query], with the app's search call.
  Future<List<ItemBaseModel>> _search(String query) async {
    final response = await ref
        .read(jellyApiProvider)
        .itemsGet(
          recursive: true,
          searchTerm: query,
          includeItemTypes: [BaseItemKind.movie, BaseItemKind.series],
          limit: 8,
        );
    return response.body?.items ?? const [];
  }

  /// A title's poster, for the dropdown rows and the picked title.
  Widget _poster(ItemBaseModel item, {double width = 32}) => ClipRRect(
    borderRadius: BorderRadius.circular(4),
    child: Image.network(
      item.images?.primary?.path ?? '',
      width: width,
      height: width * 1.5,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) =>
          SizedBox(width: width, height: width * 1.5, child: const Icon(IconsaxPlusLinear.video_play)),
    ),
  );

  /// `2002 · Film`.
  String _itemSubtitle(ItemBaseModel item) => [
    if ((item.overview.yearAired ?? item.overview.productionYear) case final year?) '$year',
    item.type.label(context.localized),
  ].join(' · ');

  /// The user's avatar without its Hero, which the chip and the dropdown would both carry.
  Widget _userAvatar(AccountModel user) => HeroMode(
    enabled: false,
    child: SizedBox.square(dimension: 32, child: UserIcon(user: user, cornerRadius: 16)),
  );

  Future<DateTime?> _pickDate(DateTime? current) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current ?? now));
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.localized;
    final colors = Theme.of(context).colorScheme;
    Widget dateTile(String label, DateTime? value, String empty, ValueChanged<DateTime?> onChanged) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value == null ? empty : _date(context, value)),
      onTap: () async {
        final picked = await _pickDate(value);
        if (picked != null) setState(() => onChanged(picked));
      },
      trailing: value == null
          ? null
          : IconButton(
              onPressed: () => setState(() => onChanged(null)),
              icon: const Icon(IconsaxPlusLinear.close_circle),
            ),
    );

    return AlertDialog(
      title: Text(widget.message.id.isEmpty ? l10n.serverMessageNew : l10n.serverMessageEdit),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            spacing: 12,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: title,
                maxLength: 120,
                decoration: InputDecoration(labelText: l10n.serverMessageTitle),
              ),
              TextField(
                controller: body,
                maxLength: 2000,
                minLines: 3,
                maxLines: 10,
                decoration: InputDecoration(labelText: l10n.serverMessageBody, alignLabelWithHint: true),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => showMessageDialog(context, _edited.asFeedItem),
                  icon: const Icon(IconsaxPlusLinear.eye),
                  label: Text(l10n.serverMessagePreview),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final value in ServerMessage.colors)
                    ChoiceChip(
                      selected: color == value,
                      onSelected: (_) => setState(() => color = value),
                      label: Icon(Icons.circle, color: messageColor(value, colors) ?? colors.onSurface),
                    ),
                ],
              ),
              SegmentedButton<String>(
                segments: [
                  for (final value in ServerMessage.deliveries)
                    ButtonSegment(value: value, label: Text(_deliveryLabel(context, value))),
                ],
                selected: {delivery},
                onSelectionChanged: (value) => setState(() => delivery = value.first),
              ),
              SegmentedButton<String>(
                segments: [
                  for (final value in ServerMessage.audiences)
                    ButtonSegment(value: value, label: Text(_audienceLabel(context, value))),
                ],
                selected: {audience},
                onSelectionChanged: (value) => setState(() => audience = value.first),
              ),
              if (audience == 'users') ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final user in widget.users)
                      if (targets.contains(_plainId(user.id)))
                        InputChip(
                          avatar: _userAvatar(user),
                          label: Text(user.name),
                          onDeleted: () => setState(() => targets.remove(_plainId(user.id))),
                        ),
                  ],
                ),
                Text(l10n.serverMessageUserCount(targets.length)),
                SearchPickerField<AccountModel>(
                  labelText: l10n.serverMessageAddUser,
                  debounce: Duration.zero,
                  search: (query) async => matchOptions(widget.users, query, (user) => user.name),
                  title: (user) => user.name,
                  leading: _userAvatar,
                  isChosen: (user) => targets.contains(_plainId(user.id)),
                  onPicked: (user) => setState(() => targets.add(_plainId(user.id))),
                ),
              ],
              dateTile(l10n.serverMessageStart, start, l10n.serverMessageNow, (value) => start = value),
              dateTile(l10n.serverMessageEnd, end, l10n.serverMessageNever, (value) => end = value),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(l10n.serverMessageLinkWeb)),
                  ButtonSegment(value: true, label: Text(l10n.serverMessageLinkItem)),
                ],
                selected: {linkItem},
                onSelectionChanged: (value) => setState(() => linkItem = value.first),
              ),
              TextField(
                controller: actionLabel,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: l10n.serverMessageLinkLabel,
                  hintText: linkItem ? l10n.serverMessageViewItem : null,
                  // Keeps the default label visible while the field is empty.
                  floatingLabelBehavior: linkItem ? FloatingLabelBehavior.always : null,
                ),
              ),
              if (!linkItem)
                TextField(
                  controller: actionUrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: l10n.serverMessageLinkUrl),
                )
              else if (itemId != null)
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: item != null
                        ? _poster(item!, width: 40)
                        : const SizedBox(width: 40, child: Icon(IconsaxPlusLinear.video_play)),
                    title: Text(item?.name ?? itemName ?? l10n.unknown, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: item != null ? Text(_itemSubtitle(item!)) : null,
                    trailing: IconButton(
                      tooltip: l10n.clear,
                      icon: const Icon(IconsaxPlusLinear.close_circle),
                      onPressed: () => setState(() {
                        itemId = itemName = null;
                        item = null;
                      }),
                    ),
                  ),
                )
              else
                SearchPickerField<ItemBaseModel>(
                  labelText: l10n.serverMessageSearchItem,
                  search: _search,
                  title: (item) => item.name,
                  subtitle: _itemSubtitle,
                  leading: _poster,
                  onPicked: (picked) => setState(() {
                    item = picked;
                    itemId = picked.id;
                    itemName = picked.name;
                    actionUrl.clear();
                  }),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () {
            final edited = _edited;
            if (edited.title.isEmpty && edited.body.isEmpty) {
              FladderSnack.show(l10n.serverMessageEmpty, context: context);
              return;
            }
            Navigator.of(context).pop(edited);
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
