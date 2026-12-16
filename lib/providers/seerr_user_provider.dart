import 'dart:developer';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/providers/seerr_api_provider.dart';
import 'package:fladder/seerr/seerr_models.dart';

part 'seerr_user_provider.g.dart';

@riverpod
class SeerrUser extends _$SeerrUser {
  @override
  SeerrUserModel? build() {
    _fetchUser();
    return null;
  }

  Future<void> _fetchUser() async {
    await refreshUser();
  }

  /// Null when Seerr is not configured (the request interceptor throws), unreachable or refuses.
  Future<SeerrUserModel?> refreshUser() async {
    try {
      final api = ref.read(seerrApiProvider);
      final response = await api.me();
      if (response.isSuccessful && response.body is SeerrUserModel) {
        if (ref.mounted) state = response.body as SeerrUserModel;
        return response.body as SeerrUserModel;
      }
    } catch (e) {
      log('Seerr user unavailable: $e');
    }
    return null;
  }

  void clearUser() {
    state = null;
  }
}
