import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:chopper/chopper.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/account_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/image_provider.dart';
import 'package:fladder/providers/user_provider.dart';
import 'package:fladder/screens/shared/fladder_notification_overlay.dart';
import 'package:fladder/screens/shared/user_icon.dart';
import 'package:fladder/util/adaptive_layout/adaptive_layout.dart';
import 'package:fladder/util/custom_cache_manager.dart';
import 'package:fladder/util/localization_helper.dart';

/// User avatar URLs carry the picture's tag only when the user has one.
bool hasProfilePicture(String avatarUrl) => Uri.tryParse(avatarUrl)?.queryParameters['tag']?.isNotEmpty ?? false;

/// "photo.JPG" → "image/jpeg".
String imageMimeType(String fileName) {
  final extension = fileName.split('.').last.toLowerCase();
  return 'image/${extension == 'jpg' ? 'jpeg' : extension}';
}

/// The avatar of [user] with "Change" and "Remove": for my own profile, or any user from the control panel.
/// [onChanged] reloads whatever shows [user] beyond my own account, which is refreshed here.
class UserAvatarEditor extends ConsumerStatefulWidget {
  final AccountModel user;
  final Future<void> Function()? onChanged;

  /// False where the page already shows the avatar (my friends profile): buttons only.
  final bool showAvatar;
  const UserAvatarEditor({required this.user, this.onChanged, this.showAvatar = true, super.key});

  @override
  ConsumerState<UserAvatarEditor> createState() => _UserAvatarEditorState();
}

class _UserAvatarEditorState extends ConsumerState<UserAvatarEditor> {
  bool busy = false;

  Future<void> _change() async {
    final mobile =
        !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: mobile ? FileType.image : FileType.custom,
        allowedExtensions: mobile ? null : const ['jpg', 'jpeg', 'png', 'webp'],
      );
    } catch (e, stackTrace) {
      // No picker on the device (some Android TVs): say so instead of doing nothing.
      if (mounted) FladderSnack.showException(e, stackTrace: stackTrace, context: context);
      return;
    }
    if (file == null) return;
    final picked = file;
    final bytes = await picked.readAsBytes();
    // Jellyfin wants the picture base64 encoded; raw bytes get a 500.
    await _run(
      (api) => api.client.send(
        Request(
          'POST',
          Uri.parse('/UserImage'),
          api.client.baseUrl,
          parameters: {'userId': widget.user.id},
          body: base64Encode(bytes),
          headers: {'Content-Type': imageMimeType(picked.name)},
        ),
      ),
    );
  }

  Future<void> _run(Future<Response<dynamic>> Function(JellyfinOpenApi api) call) async {
    setState(() => busy = true);
    try {
      final response = await call(ref.read(jellyApiProvider).api);
      if (!response.isSuccessful) throw Exception(response.error ?? response.base.reasonPhrase);
      // Tagged URLs change with the picture; the untagged one (no picture, activity cards) is evicted by hand.
      await CachedNetworkImage.evictFromCache(
        ref.read(imageUtilityProvider).getUserImageUrl(widget.user.id),
        cacheManager: CustomCacheManager.instance,
      );
      if (widget.user.id == ref.read(userProvider)?.id) await ref.read(userProvider.notifier).updateInformation();
      await widget.onChanged?.call();
    } catch (e, stackTrace) {
      if (mounted) FladderSnack.showException(e, stackTrace: stackTrace, context: context);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        if (widget.showAvatar) SizedBox.square(dimension: 64, child: UserIcon(user: widget.user)),
        if (busy)
          const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3))
        else ...[
          // A TV has no photos to pick from: only Retirer there.
          if (AdaptiveLayout.inputDeviceOf(context) != InputDevice.dPad)
            FilledButton.tonal(onPressed: _change, child: Text(context.localized.changeProfilePicture)),
          if (hasProfilePicture(widget.user.avatar))
            TextButton(
              onPressed: () => _run((api) => api.userImageDelete(userId: widget.user.id)),
              child: Text(context.localized.removeProfilePicture),
            ),
        ],
      ],
    );
  }
}
