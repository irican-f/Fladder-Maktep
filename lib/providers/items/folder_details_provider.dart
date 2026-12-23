import 'package:chopper/chopper.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart';
import 'package:fladder/models/items/folder_model.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/service_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

final folderDetailsProvider =
    StateNotifierProvider.autoDispose.family<FolderDetailsNotifier, FolderModel?, String>((ref, id) {
  return FolderDetailsNotifier(ref);
});

class FolderDetailsNotifier extends StateNotifier<FolderModel?> {
  FolderDetailsNotifier(this.ref) : super(null);

  final Ref ref;

  late final JellyService api = ref.read(jellyApiProvider);

  Future<Response?> fetchDetails(String id) async {
    final (folderItem, response) = await (
      state == null ? api.usersUserIdItemsItemIdGet(itemId: id) : Future.value(null),
      api.itemsGet(
        parentId: id,
        sortBy: [ItemSortBy.sortname, ItemSortBy.name],
        sortOrder: [SortOrder.ascending],
        fields: [
          ItemFields.primaryimageaspectratio,
          ItemFields.childcount,
        ],
      ),
    ).wait;

    if (!mounted) return response;
    final baseFolder = (folderItem?.body != null ? folderItem!.bodyOrThrow as FolderModel : state);
    state = baseFolder?.copyWith(items: response.body?.items.where((element) => element.childCount != 0).toList());
    return response;
  }
}
