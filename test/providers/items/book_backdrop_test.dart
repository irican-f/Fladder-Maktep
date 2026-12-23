import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/models/book_model.dart';
import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/models/items/item_shared_models.dart';
import 'package:fladder/models/items/overview_model.dart';
import 'package:fladder/providers/items/book_details_provider.dart';

BookProviderModel _model(ImagesData? images) => BookProviderModel(
  chapters: [
    BookModel(
      name: 'T01',
      id: '1',
      parentName: null,
      overview: const OverviewModel(),
      parentId: null,
      playlistId: null,
      images: images,
      childCount: null,
      primaryRatio: null,
      userData: const UserData(),
      canDownload: false,
      canDelete: false,
    ),
  ],
);

void main() {
  final cover = ImageData(path: 'http://server/Items/1/Images/Primary?quality=90', key: 'k');

  test('without a backdrop, the cover is asked for blurred, under its own cache key', () {
    final model = _model(ImagesData(primary: cover));
    expect(model.backdrop?.primary?.path, 'http://server/Items/1/Images/Primary?quality=90&blur=40');
    expect(model.backdrop?.primary?.key, 'k_blur');
    expect(model.cover?.primary, cover);
  });

  test('a real backdrop is kept as it is', () {
    final images = ImagesData(
      primary: cover,
      backDrop: [ImageData(path: 'http://server/b', key: 'b')],
    );
    expect(_model(images).backdrop, same(images));
  });

  test('no picture', () => expect(_model(null).backdrop, isNull));
}
