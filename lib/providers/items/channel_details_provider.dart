import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:fladder/models/items/channel_model.dart';
import 'package:fladder/models/items/channel_program.dart';
import 'package:fladder/providers/api_provider.dart';
import 'package:fladder/providers/service_provider.dart';

part 'channel_details_provider.g.dart';

@riverpod
class ChannelDetails extends _$ChannelDetails {
  JellyService get api => ref.read(jellyApiProvider);

  @override
  ChannelModel? build(String id) {
    return null;
  }

  @override
  bool updateShouldNotify(ChannelModel? previous, ChannelModel? next) => !identical(previous, next);

  Future<void> fetchDetails(String id) async {
    final (channelResponse, programsResponse) = await (
      api.usersUserIdItemsItemIdGet(itemId: id),
      api.liveTvChannelPrograms(
        channelIds: [id],
        minEndDate: DateTime.now(),
      ),
    ).wait;
    if (!ref.mounted) return;
    if (channelResponse.body == null || channelResponse.body is! ChannelModel) return;
    final channelModel = channelResponse.bodyOrThrow as ChannelModel;
    state = channelModel.copyChannelWith(
      programs: programsResponse.body?.items?.map((e) => ChannelProgram.fromBaseDto(e, ref)).toList() ?? [],
    );
  }
}
