import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:chopper/chopper.dart';

import 'seerr_models.dart';

final _seerrUtf8JsonDecoder = utf8.decoder.fuse(json.decoder);

class SeerrJsonConverter extends JsonConverter {
  const SeerrJsonConverter();

  static final Map<Type, Function> _typeDeserializers = {
        SeerrStatus: SeerrStatus.fromJson,
        SeerrUserModel: SeerrUserModel.fromJson,
        SeerrUserSettings: SeerrUserSettings.fromJson,
        SeerrSonarrServer: SeerrSonarrServer.fromJson,
        SeerrSonarrServerResponse: SeerrSonarrServerResponse.fromJson,
        SeerrRadarrServer: SeerrRadarrServer.fromJson,
        SeerrRadarrServerResponse: SeerrRadarrServerResponse.fromJson,
        SeerrServiceProfile: SeerrServiceProfile.fromJson,
        SeerrServiceTag: SeerrServiceTag.fromJson,
        SeerrRootFolder: SeerrRootFolder.fromJson,
        SeerrMovieDetails: SeerrMovieDetails.fromJson,
        SeerrTvDetails: SeerrTvDetails.fromJson,
        SeerrSeasonDetails: SeerrSeasonDetails.fromJson,
        SeerrEpisode: SeerrEpisode.fromJson,
        SeerrUserQuota: SeerrUserQuota.fromJson,
        SeerrQuotaEntry: SeerrQuotaEntry.fromJson,
        SeerrGenre: SeerrGenre.fromJson,
        SeerrSeason: SeerrSeason.fromJson,
        SeerrMediaInfoSeason: SeerrMediaInfoSeason.fromJson,
        SeerrMediaInfo: SeerrMediaInfo.fromJson,
        SeerrExternalIds: SeerrExternalIds.fromJson,
        SeerrRequestsResponse: SeerrRequestsResponse.fromJson,
        SeerrMediaRequest: SeerrMediaRequest.fromJson,
        SeerrPageInfo: SeerrPageInfo.fromJson,
        SeerrCreateRequestBody: SeerrCreateRequestBody.fromJson,
        SeerrMedia: SeerrMedia.fromJson,
        SeerrMediaResponse: SeerrMediaResponse.fromJson,
        SeerrDiscoverResponse: SeerrDiscoverResponse.fromJson,
        SeerrUsersResponse: SeerrUsersResponse.fromJson,
        SeerrAuthLocalBody: SeerrAuthLocalBody.fromJson,
        SeerrAuthJellyfinBody: SeerrAuthJellyfinBody.fromJson,
        SeerrGenreResponse: SeerrGenreResponse.fromJson,
        SeerrCombinedCreditsResponse: SeerrCombinedCreditsResponse.fromJson,
        SeerrWatchProvider: SeerrWatchProvider.fromJson,
        SeerrWatchProviderRegion: SeerrWatchProviderRegion.fromJson,
        SeerrCertificationsResponse: SeerrCertificationsResponse.fromJson,
        SeerrSearchCompanyResponse: SeerrSearchCompanyResponse.fromJson,
        SeerrCompany: SeerrCompany.fromJson,
        SeerrContentRating: SeerrContentRating.fromJson,
        SeerrRatingsResponse: SeerrRatingsResponse.fromJson,
        SeerrRtRating: SeerrRtRating.fromJson,
        SeerrImdbRating: SeerrImdbRating.fromJson,
      };

  @override
  FutureOr<Response<ResultType>> convertResponse<ResultType, Item>(
    Response response,
  ) async {
    final bytes = response.bodyBytes;
    if (bytes.isEmpty && response.body == null) return response.copyWith();

    try {
      final dynamic decodedBody;
      if (bytes.isNotEmpty && (response.body == null || response.body is String)) {
        decodedBody = _seerrUtf8JsonDecoder.convert(bytes);
      } else if (response.body is String) {
        final str = response.body as String;
        if (str.isEmpty) return response.copyWith();
        decodedBody = jsonDecode(str);
      } else {
        decodedBody = response.body;
      }

      final factory = _typeDeserializers[Item];
      final dynamic convertedData = _decodeInternal<Item>(decodedBody, factory);

      if (convertedData is! ResultType) {
        throw Exception('Type Mismatch: Expected $ResultType but got ${convertedData.runtimeType}. '
            'Check if $Item is registered in _typeDeserializers.');
      }

      return response.copyWith<ResultType>(body: convertedData);
    } catch (e, stackTrace) {
      developer.log('Seerr serialization error: $e', error: e, stackTrace: stackTrace);
      return response.copyWith<ResultType>(body: null, bodyError: e);
    }
  }

  dynamic _decodeInternal<Item>(dynamic data, Function? factory) {
    if (data is List) {
      final length = data.length;
      if (factory != null) {
        return List<Item>.generate(
          length,
          (i) {
            final item = data[i];
            if (item is Map<String, dynamic>) {
              return factory(item) as Item;
            }
            return _decodeInternal<Item>(item, factory) as Item;
          },
          growable: true,
        );
      }
      return data.map((item) => _decodeInternal<Item>(item, factory)).toList().cast<Item>();
    }

    if (data is Map<String, dynamic>) {
      if (factory != null) {
        return factory(data);
      }
      return data;
    }

    return data;
  }
}
