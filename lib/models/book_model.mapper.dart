// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
// ignore_for_file: type=lint
// ignore_for_file: invalid_use_of_protected_member
// ignore_for_file: unused_element, unnecessary_cast, override_on_non_overriding_member
// ignore_for_file: strict_raw_type, inference_failure_on_untyped_parameter

part of 'book_model.dart';

class BookModelMapper extends SubClassMapperBase<BookModel> {
  BookModelMapper._();

  static BookModelMapper? _instance;
  static BookModelMapper ensureInitialized() {
    if (_instance == null) {
      MapperContainer.globals.use(_instance = BookModelMapper._());
      ItemBaseModelMapper.ensureInitialized().addSubMapper(_instance!);
      ItemBaseModelMapper.ensureInitialized();
      OverviewModelMapper.ensureInitialized();
      UserDataMapper.ensureInitialized();
    }
    return _instance!;
  }

  @override
  final String id = 'BookModel';

  static List<ItemBaseModel> _$items(BookModel v) => v.items;
  static const Field<BookModel, List<ItemBaseModel>> _f$items = Field(
    'items',
    _$items,
    opt: true,
    def: const [],
  );
  static String? _$parentName(BookModel v) => v.parentName;
  static const Field<BookModel, String> _f$parentName = Field(
    'parentName',
    _$parentName,
  );
  static String? _$path(BookModel v) => v.path;
  static const Field<BookModel, String> _f$path = Field(
    'path',
    _$path,
    opt: true,
  );
  static String _$name(BookModel v) => v.name;
  static const Field<BookModel, String> _f$name = Field('name', _$name);
  static String _$id(BookModel v) => v.id;
  static const Field<BookModel, String> _f$id = Field('id', _$id);
  static OverviewModel _$overview(BookModel v) => v.overview;
  static const Field<BookModel, OverviewModel> _f$overview = Field(
    'overview',
    _$overview,
  );
  static String? _$parentId(BookModel v) => v.parentId;
  static const Field<BookModel, String> _f$parentId = Field(
    'parentId',
    _$parentId,
  );
  static String? _$playlistId(BookModel v) => v.playlistId;
  static const Field<BookModel, String> _f$playlistId = Field(
    'playlistId',
    _$playlistId,
  );
  static ImagesData? _$images(BookModel v) => v.images;
  static const Field<BookModel, ImagesData> _f$images = Field(
    'images',
    _$images,
  );
  static int? _$childCount(BookModel v) => v.childCount;
  static const Field<BookModel, int> _f$childCount = Field(
    'childCount',
    _$childCount,
  );
  static double? _$primaryRatio(BookModel v) => v.primaryRatio;
  static const Field<BookModel, double> _f$primaryRatio = Field(
    'primaryRatio',
    _$primaryRatio,
  );
  static UserData _$userData(BookModel v) => v.userData;
  static const Field<BookModel, UserData> _f$userData = Field(
    'userData',
    _$userData,
  );
  static BaseItemKind? _$jellyType(BookModel v) => v.jellyType;
  static const Field<BookModel, BaseItemKind> _f$jellyType = Field(
    'jellyType',
    _$jellyType,
    opt: true,
  );
  static bool? _$canDownload(BookModel v) => v.canDownload;
  static const Field<BookModel, bool> _f$canDownload = Field(
    'canDownload',
    _$canDownload,
  );
  static bool? _$canDelete(BookModel v) => v.canDelete;
  static const Field<BookModel, bool> _f$canDelete = Field(
    'canDelete',
    _$canDelete,
  );

  @override
  final MappableFields<BookModel> fields = const {
    #items: _f$items,
    #parentName: _f$parentName,
    #path: _f$path,
    #name: _f$name,
    #id: _f$id,
    #overview: _f$overview,
    #parentId: _f$parentId,
    #playlistId: _f$playlistId,
    #images: _f$images,
    #childCount: _f$childCount,
    #primaryRatio: _f$primaryRatio,
    #userData: _f$userData,
    #jellyType: _f$jellyType,
    #canDownload: _f$canDownload,
    #canDelete: _f$canDelete,
  };
  @override
  final bool ignoreNull = true;

  @override
  final String discriminatorKey = 'type';
  @override
  final dynamic discriminatorValue = 'BookModel';
  @override
  late final ClassMapperBase superMapper =
      ItemBaseModelMapper.ensureInitialized();

  static BookModel _instantiate(DecodingData data) {
    return BookModel(
      items: data.dec(_f$items),
      parentName: data.dec(_f$parentName),
      path: data.dec(_f$path),
      name: data.dec(_f$name),
      id: data.dec(_f$id),
      overview: data.dec(_f$overview),
      parentId: data.dec(_f$parentId),
      playlistId: data.dec(_f$playlistId),
      images: data.dec(_f$images),
      childCount: data.dec(_f$childCount),
      primaryRatio: data.dec(_f$primaryRatio),
      userData: data.dec(_f$userData),
      jellyType: data.dec(_f$jellyType),
      canDownload: data.dec(_f$canDownload),
      canDelete: data.dec(_f$canDelete),
    );
  }

  @override
  final Function instantiate = _instantiate;
}

mixin BookModelMappable {
  BookModelCopyWith<BookModel, BookModel, BookModel> get copyWith =>
      _BookModelCopyWithImpl<BookModel, BookModel>(
        this as BookModel,
        $identity,
        $identity,
      );
}

extension BookModelValueCopy<$R, $Out> on ObjectCopyWith<$R, BookModel, $Out> {
  BookModelCopyWith<$R, BookModel, $Out> get $asBookModel =>
      $base.as((v, t, t2) => _BookModelCopyWithImpl<$R, $Out>(v, t, t2));
}

abstract class BookModelCopyWith<$R, $In extends BookModel, $Out>
    implements ItemBaseModelCopyWith<$R, $In, $Out> {
  ListCopyWith<
    $R,
    ItemBaseModel,
    ItemBaseModelCopyWith<$R, ItemBaseModel, ItemBaseModel>
  >
  get items;
  @override
  OverviewModelCopyWith<$R, OverviewModel, OverviewModel> get overview;
  @override
  UserDataCopyWith<$R, UserData, UserData> get userData;
  @override
  $R call({
    List<ItemBaseModel>? items,
    String? parentName,
    String? path,
    String? name,
    String? id,
    OverviewModel? overview,
    String? parentId,
    String? playlistId,
    ImagesData? images,
    int? childCount,
    double? primaryRatio,
    UserData? userData,
    BaseItemKind? jellyType,
    bool? canDownload,
    bool? canDelete,
  });
  BookModelCopyWith<$R2, $In, $Out2> $chain<$R2, $Out2>(Then<$Out2, $R2> t);
}

class _BookModelCopyWithImpl<$R, $Out>
    extends ClassCopyWithBase<$R, BookModel, $Out>
    implements BookModelCopyWith<$R, BookModel, $Out> {
  _BookModelCopyWithImpl(super.value, super.then, super.then2);

  @override
  late final ClassMapperBase<BookModel> $mapper =
      BookModelMapper.ensureInitialized();
  @override
  ListCopyWith<
    $R,
    ItemBaseModel,
    ItemBaseModelCopyWith<$R, ItemBaseModel, ItemBaseModel>
  >
  get items => ListCopyWith(
    $value.items,
    (v, t) => v.copyWith.$chain(t),
    (v) => call(items: v),
  );
  @override
  OverviewModelCopyWith<$R, OverviewModel, OverviewModel> get overview =>
      $value.overview.copyWith.$chain((v) => call(overview: v));
  @override
  UserDataCopyWith<$R, UserData, UserData> get userData =>
      $value.userData.copyWith.$chain((v) => call(userData: v));
  @override
  $R call({
    List<ItemBaseModel>? items,
    Object? parentName = $none,
    Object? path = $none,
    String? name,
    String? id,
    OverviewModel? overview,
    Object? parentId = $none,
    Object? playlistId = $none,
    Object? images = $none,
    Object? childCount = $none,
    Object? primaryRatio = $none,
    UserData? userData,
    Object? jellyType = $none,
    Object? canDownload = $none,
    Object? canDelete = $none,
  }) => $apply(
    FieldCopyWithData({
      if (items != null) #items: items,
      if (parentName != $none) #parentName: parentName,
      if (path != $none) #path: path,
      if (name != null) #name: name,
      if (id != null) #id: id,
      if (overview != null) #overview: overview,
      if (parentId != $none) #parentId: parentId,
      if (playlistId != $none) #playlistId: playlistId,
      if (images != $none) #images: images,
      if (childCount != $none) #childCount: childCount,
      if (primaryRatio != $none) #primaryRatio: primaryRatio,
      if (userData != null) #userData: userData,
      if (jellyType != $none) #jellyType: jellyType,
      if (canDownload != $none) #canDownload: canDownload,
      if (canDelete != $none) #canDelete: canDelete,
    }),
  );
  @override
  BookModel $make(CopyWithData data) => BookModel(
    items: data.get(#items, or: $value.items),
    parentName: data.get(#parentName, or: $value.parentName),
    path: data.get(#path, or: $value.path),
    name: data.get(#name, or: $value.name),
    id: data.get(#id, or: $value.id),
    overview: data.get(#overview, or: $value.overview),
    parentId: data.get(#parentId, or: $value.parentId),
    playlistId: data.get(#playlistId, or: $value.playlistId),
    images: data.get(#images, or: $value.images),
    childCount: data.get(#childCount, or: $value.childCount),
    primaryRatio: data.get(#primaryRatio, or: $value.primaryRatio),
    userData: data.get(#userData, or: $value.userData),
    jellyType: data.get(#jellyType, or: $value.jellyType),
    canDownload: data.get(#canDownload, or: $value.canDownload),
    canDelete: data.get(#canDelete, or: $value.canDelete),
  );

  @override
  BookModelCopyWith<$R2, BookModel, $Out2> $chain<$R2, $Out2>(
    Then<$Out2, $R2> t,
  ) => _BookModelCopyWithImpl<$R2, $Out2>($value, $cast, t);
}

