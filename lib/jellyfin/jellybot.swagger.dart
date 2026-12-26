// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element_parameter

import 'package:json_annotation/json_annotation.dart';
import 'package:json_annotation/json_annotation.dart' as json;
import 'package:collection/collection.dart';

import 'dart:convert';

import 'package:chopper/chopper.dart';

import 'client_mapping.dart';

import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:http/http.dart' show MultipartFile;
import 'package:chopper/chopper.dart' as chopper;

import 'jellybot.enums.swagger.dart' as enums;
import 'jellybot.metadata.swagger.dart';
export 'jellybot.enums.swagger.dart';

part 'jellybot.swagger.chopper.dart';
part 'jellybot.swagger.g.dart';

// **************************************************************************
// SwaggerChopperGenerator
// **************************************************************************

@ChopperApi()
abstract class Jellybot extends ChopperService {
  static Jellybot create({
    ChopperClient? client,
    http.Client? httpClient,
    Authenticator? authenticator,
    ErrorConverter? errorConverter,
    Converter? converter,
    Uri? baseUrl,
    List<Interceptor>? interceptors,
  }) {
    if (client != null) {
      return _$Jellybot(client);
    }

    final newClient = ChopperClient(
      services: [_$Jellybot()],
      converter: converter ?? $JsonSerializableConverter(),
      interceptors: interceptors ?? [],
      client: httpClient,
      authenticator: authenticator,
      errorConverter: errorConverter,
      baseUrl: baseUrl,
    );
    return _$Jellybot(newClient);
  }

  ///
  Future<chopper.Response> apiHealthGet() {
    return _apiHealthGet();
  }

  ///
  @GET(path: '/api/health')
  Future<chopper.Response> _apiHealthGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'Health_Get',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Health"],
      deprecated: false,
    ),
  });

  ///
  ///@param date
  Future<chopper.Response<String>> apiLogsGet({DateTime? date}) {
    return _apiLogsGet(date: date);
  }

  ///
  ///@param date
  @GET(path: '/api/logs')
  Future<chopper.Response<String>> _apiLogsGet({
    @Query('date') DateTime? date,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'Logs_GetLogs',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Logs"],
      deprecated: false,
    ),
  });

  ///Lists every configured api client. Secrets are never returned.
  Future<chopper.Response<List<ApiClientDto>>> apiApiClientsGet() {
    generatedMapping.putIfAbsent(ApiClientDto, () => ApiClientDto.fromJsonFactory);

    return _apiApiClientsGet();
  }

  ///Lists every configured api client. Secrets are never returned.
  @GET(path: '/api/api-clients')
  Future<chopper.Response<List<ApiClientDto>>> _apiApiClientsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Lists every configured api client. Secrets are never returned.',
      operationId: 'ApiClient_GetApiClients',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ApiClient"],
      deprecated: false,
    ),
  });

  ///Creates a new api client.
  Future<chopper.Response<ApiClientDto>> apiApiClientsPost({required CreateApiClientRequest? body}) {
    generatedMapping.putIfAbsent(ApiClientDto, () => ApiClientDto.fromJsonFactory);

    return _apiApiClientsPost(body: body);
  }

  ///Creates a new api client.
  @POST(path: '/api/api-clients', optionalBody: true)
  Future<chopper.Response<ApiClientDto>> _apiApiClientsPost({
    @Body() required CreateApiClientRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Creates a new api client.',
      operationId: 'ApiClient_CreateApiClient',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ApiClient"],
      deprecated: false,
    ),
  });

  ///Updates an api client. Secrets are overwritten only when a new value is sent.
  ///@param apiClientId
  Future<chopper.Response<ApiClientDto>> apiApiClientsApiClientIdPut({
    required String? apiClientId,
    required UpdateApiClientRequest? body,
  }) {
    generatedMapping.putIfAbsent(ApiClientDto, () => ApiClientDto.fromJsonFactory);

    return _apiApiClientsApiClientIdPut(apiClientId: apiClientId, body: body);
  }

  ///Updates an api client. Secrets are overwritten only when a new value is sent.
  ///@param apiClientId
  @PUT(path: '/api/api-clients/{apiClientId}', optionalBody: true)
  Future<chopper.Response<ApiClientDto>> _apiApiClientsApiClientIdPut({
    @Path('apiClientId') required String? apiClientId,
    @Body() required UpdateApiClientRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Updates an api client. Secrets are overwritten only when a new value is sent.',
      operationId: 'ApiClient_UpdateApiClient',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ApiClient"],
      deprecated: false,
    ),
  });

  ///Deletes an api client.
  ///@param apiClientId
  Future<chopper.Response> apiApiClientsApiClientIdDelete({required String? apiClientId}) {
    return _apiApiClientsApiClientIdDelete(apiClientId: apiClientId);
  }

  ///Deletes an api client.
  ///@param apiClientId
  @DELETE(path: '/api/api-clients/{apiClientId}')
  Future<chopper.Response> _apiApiClientsApiClientIdDelete({
    @Path('apiClientId') required String? apiClientId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Deletes an api client.',
      operationId: 'ApiClient_DeleteApiClient',
      consumes: [],
      produces: [],
      security: [],
      tags: ["ApiClient"],
      deprecated: false,
    ),
  });

  ///Gets added crawl links, the results are paginated.
  ///@param page The page index.
  ///@param limit The number of elements to return.
  ///@param search Optional search term applied server-side on title and provider.
  ///@param status Optional status filter: all, in-progress, downloaded, error.
  ///@param provider Optional provider-name filter.
  ///@param category Optional category filter (0=Movie,1=Show,2=Anime,3=None).
  Future<chopper.Response<PaginatedResponseOfCrawlLinkDto>> apiCrawlLinksGet({
    int? page,
    int? limit,
    String? search,
    String? status,
    String? provider,
    Object? category,
  }) {
    generatedMapping.putIfAbsent(
      PaginatedResponseOfCrawlLinkDto,
      () => PaginatedResponseOfCrawlLinkDto.fromJsonFactory,
    );

    return _apiCrawlLinksGet(
      page: page,
      limit: limit,
      search: search,
      status: status,
      provider: provider,
      category: category,
    );
  }

  ///Gets added crawl links, the results are paginated.
  ///@param page The page index.
  ///@param limit The number of elements to return.
  ///@param search Optional search term applied server-side on title and provider.
  ///@param status Optional status filter: all, in-progress, downloaded, error.
  ///@param provider Optional provider-name filter.
  ///@param category Optional category filter (0=Movie,1=Show,2=Anime,3=None).
  @GET(path: '/api/crawl-links')
  Future<chopper.Response<PaginatedResponseOfCrawlLinkDto>> _apiCrawlLinksGet({
    @Query('page') int? page,
    @Query('limit') int? limit,
    @Query('search') String? search,
    @Query('status') String? status,
    @Query('provider') String? provider,
    @Query('category') Object? category,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets added crawl links, the results are paginated.',
      operationId: 'CrawlLink_GetAddedCrawlLinks',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///Extracts media information from a URL without persisting anything. If the URL points to a show
  ///page with multiple seasons, the response indicates that season selection is required — call the
  ///select-season endpoint with the chosen season. Otherwise the response carries an addToken; pass
  ///it to confirm-add to commit the link.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token; when sent, the caller is the user who adds.
  Future<chopper.Response<ExtractMediaResponse>> apiCrawlLinksPost({
    String? xJellyfinToken,
    required ExtractMediaRequest? body,
  }) {
    generatedMapping.putIfAbsent(ExtractMediaResponse, () => ExtractMediaResponse.fromJsonFactory);

    return _apiCrawlLinksPost(xJellyfinToken: xJellyfinToken?.toString(), body: body);
  }

  ///Extracts media information from a URL without persisting anything. If the URL points to a show
  ///page with multiple seasons, the response indicates that season selection is required — call the
  ///select-season endpoint with the chosen season. Otherwise the response carries an addToken; pass
  ///it to confirm-add to commit the link.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token; when sent, the caller is the user who adds.
  @POST(path: '/api/crawl-links', optionalBody: true)
  Future<chopper.Response<ExtractMediaResponse>> _apiCrawlLinksPost({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Body() required ExtractMediaRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '''Extracts media information from a URL without persisting anything. If the URL points to a show
page with multiple seasons, the response indicates that season selection is required — call the
select-season endpoint with the chosen season. Otherwise the response carries an addToken; pass
it to confirm-add to commit the link.''',
      operationId: 'CrawlLink_AddCrawlLink',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///Deletes a crawl link.
  ///@param id The id of the crawl link to delete.
  Future<chopper.Response> apiCrawlLinksDelete({String? id}) {
    return _apiCrawlLinksDelete(id: id);
  }

  ///Deletes a crawl link.
  ///@param id The id of the crawl link to delete.
  @DELETE(path: '/api/crawl-links')
  Future<chopper.Response> _apiCrawlLinksDelete({
    @Query('id') String? id,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Deletes a crawl link.',
      operationId: 'CrawlLink_DeleteCrawlLink',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///Selects a season for a show page URL and previews the crawl link (without persisting). Call this
  ///when the initial extraction returned requiresSeasonSelection = true.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token; when sent, the caller is the user who adds.
  Future<chopper.Response<ExtractMediaResponse>> apiCrawlLinksSelectSeasonPost({
    String? xJellyfinToken,
    required SelectSeasonRequest? body,
  }) {
    generatedMapping.putIfAbsent(ExtractMediaResponse, () => ExtractMediaResponse.fromJsonFactory);

    return _apiCrawlLinksSelectSeasonPost(xJellyfinToken: xJellyfinToken?.toString(), body: body);
  }

  ///Selects a season for a show page URL and previews the crawl link (without persisting). Call this
  ///when the initial extraction returned requiresSeasonSelection = true.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token; when sent, the caller is the user who adds.
  @POST(path: '/api/crawl-links/select-season', optionalBody: true)
  Future<chopper.Response<ExtractMediaResponse>> _apiCrawlLinksSelectSeasonPost({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Body() required SelectSeasonRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '''Selects a season for a show page URL and previews the crawl link (without persisting). Call this
when the initial extraction returned requiresSeasonSelection = true.''',
      operationId: 'CrawlLink_SelectSeason',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///Commits a previously-previewed crawl link to the database. Call after add or select-season,
  ///passing the addToken from that response.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token; when sent, the caller is the user who adds.
  Future<chopper.Response<CrawlLinkDto>> apiCrawlLinksConfirmAddPost({
    String? xJellyfinToken,
    required ExtractMediaConfirmationRequest? body,
  }) {
    generatedMapping.putIfAbsent(CrawlLinkDto, () => CrawlLinkDto.fromJsonFactory);

    return _apiCrawlLinksConfirmAddPost(xJellyfinToken: xJellyfinToken?.toString(), body: body);
  }

  ///Commits a previously-previewed crawl link to the database. Call after add or select-season,
  ///passing the addToken from that response.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token; when sent, the caller is the user who adds.
  @POST(path: '/api/crawl-links/confirm-add', optionalBody: true)
  Future<chopper.Response<CrawlLinkDto>> _apiCrawlLinksConfirmAddPost({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Body() required ExtractMediaConfirmationRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '''Commits a previously-previewed crawl link to the database. Call after add or select-season,
passing the addToken from that response.''',
      operationId: 'CrawlLink_ConfirmCrawlLink',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///Changes the name of the show for an added link.
  ///@param crawlLinkId The id of the crawl link to rename.
  Future<chopper.Response<RenameLinkResult>> apiCrawlLinksCrawlLinkIdRenamePut({
    required String? crawlLinkId,
    required RenameCrawlLinkRequest? body,
  }) {
    generatedMapping.putIfAbsent(RenameLinkResult, () => RenameLinkResult.fromJsonFactory);

    return _apiCrawlLinksCrawlLinkIdRenamePut(crawlLinkId: crawlLinkId, body: body);
  }

  ///Changes the name of the show for an added link.
  ///@param crawlLinkId The id of the crawl link to rename.
  @PUT(path: '/api/crawl-links/{crawlLinkId}/rename', optionalBody: true)
  Future<chopper.Response<RenameLinkResult>> _apiCrawlLinksCrawlLinkIdRenamePut({
    @Path('crawlLinkId') required String? crawlLinkId,
    @Body() required RenameCrawlLinkRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Changes the name of the show for an added link.',
      operationId: 'CrawlLink_RenameCrawlLink',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///Updates editable crawl-link fields.
  ///@param crawlLinkId The id of the crawl link to update.
  Future<chopper.Response<CrawlLinkDto>> apiCrawlLinksCrawlLinkIdPut({
    required String? crawlLinkId,
    required UpdateCrawlLinkRequest? body,
  }) {
    generatedMapping.putIfAbsent(CrawlLinkDto, () => CrawlLinkDto.fromJsonFactory);

    return _apiCrawlLinksCrawlLinkIdPut(crawlLinkId: crawlLinkId, body: body);
  }

  ///Updates editable crawl-link fields.
  ///@param crawlLinkId The id of the crawl link to update.
  @PUT(path: '/api/crawl-links/{crawlLinkId}', optionalBody: true)
  Future<chopper.Response<CrawlLinkDto>> _apiCrawlLinksCrawlLinkIdPut({
    @Path('crawlLinkId') required String? crawlLinkId,
    @Body() required UpdateCrawlLinkRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Updates editable crawl-link fields.',
      operationId: 'CrawlLink_UpdateCrawlLink',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///
  ///@param crawlLinkId
  Future<chopper.Response<List<String>>> apiCrawlLinksCrawlLinkIdDisabledHostsGet({required String? crawlLinkId}) {
    return _apiCrawlLinksCrawlLinkIdDisabledHostsGet(crawlLinkId: crawlLinkId);
  }

  ///
  ///@param crawlLinkId
  @GET(path: '/api/crawl-links/{crawlLinkId}/disabled-hosts')
  Future<chopper.Response<List<String>>> _apiCrawlLinksCrawlLinkIdDisabledHostsGet({
    @Path('crawlLinkId') required String? crawlLinkId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'CrawlLink_GetDisabledHosts',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///
  ///@param crawlLinkId
  Future<chopper.Response<List<String>>> apiCrawlLinksCrawlLinkIdDisabledHostsPut({
    required String? crawlLinkId,
    required UpdateDisabledHostsRequest? body,
  }) {
    return _apiCrawlLinksCrawlLinkIdDisabledHostsPut(crawlLinkId: crawlLinkId, body: body);
  }

  ///
  ///@param crawlLinkId
  @PUT(path: '/api/crawl-links/{crawlLinkId}/disabled-hosts', optionalBody: true)
  Future<chopper.Response<List<String>>> _apiCrawlLinksCrawlLinkIdDisabledHostsPut({
    @Path('crawlLinkId') required String? crawlLinkId,
    @Body() required UpdateDisabledHostsRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'CrawlLink_ReplaceDisabledHosts',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<List<String>>> apiCrawlLinksGlobalDisabledHostsGet() {
    return _apiCrawlLinksGlobalDisabledHostsGet();
  }

  ///
  @GET(path: '/api/crawl-links/global-disabled-hosts')
  Future<chopper.Response<List<String>>> _apiCrawlLinksGlobalDisabledHostsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'CrawlLink_GetGlobalDisabledHosts',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<List<String>>> apiCrawlLinksGlobalDisabledHostsPut({
    required UpdateDisabledHostsRequest? body,
  }) {
    return _apiCrawlLinksGlobalDisabledHostsPut(body: body);
  }

  ///
  @PUT(path: '/api/crawl-links/global-disabled-hosts', optionalBody: true)
  Future<chopper.Response<List<String>>> _apiCrawlLinksGlobalDisabledHostsPut({
    @Body() required UpdateDisabledHostsRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'CrawlLink_ReplaceGlobalDisabledHosts',
      consumes: [],
      produces: [],
      security: [],
      tags: ["CrawlLink"],
      deprecated: false,
    ),
  });

  ///Downloads the debrided file from a specified file host and URL.
  ///@param fileHost The name of the file hosting service.
  ///@param url The URL of the file to be debrided.
  Future<chopper.Response<String>> apiDebridFileHostGet({required String? fileHost, String? url}) {
    return _apiDebridFileHostGet(fileHost: fileHost, url: url);
  }

  ///Downloads the debrided file from a specified file host and URL.
  ///@param fileHost The name of the file hosting service.
  ///@param url The URL of the file to be debrided.
  @GET(path: '/api/debrid/{fileHost}')
  Future<chopper.Response<String>> _apiDebridFileHostGet({
    @Path('fileHost') required String? fileHost,
    @Query('url') String? url,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Downloads the debrided file from a specified file host and URL.',
      operationId: 'Debrid_DownloadDebridedFile',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Debrid"],
      deprecated: false,
    ),
  });

  ///Gets all running or queued downloads
  Future<chopper.Response<List<DownloadDto>>> apiDownloadsGet() {
    generatedMapping.putIfAbsent(DownloadDto, () => DownloadDto.fromJsonFactory);

    return _apiDownloadsGet();
  }

  ///Gets all running or queued downloads
  @GET(path: '/api/downloads')
  Future<chopper.Response<List<DownloadDto>>> _apiDownloadsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets all running or queued downloads',
      operationId: 'Downloads_GetDownloads',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Downloads"],
      deprecated: false,
    ),
  });

  ///Cancels a download by its file url
  ///@param url The file url
  Future<chopper.Response> apiDownloadsDelete({String? url}) {
    return _apiDownloadsDelete(url: url);
  }

  ///Cancels a download by its file url
  ///@param url The file url
  @DELETE(path: '/api/downloads')
  Future<chopper.Response> _apiDownloadsDelete({
    @Query('url') String? url,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Cancels a download by its file url',
      operationId: 'Downloads_CancelDownload',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Downloads"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response> apiInvitesPendingGet() {
    return _apiInvitesPendingGet();
  }

  ///
  @GET(path: '/api/invites/pending')
  Future<chopper.Response> _apiInvitesPendingGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'Invite_GetPendingInvites',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Invite"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response> apiInvitesPost({required MediaServerInviteRequest? body}) {
    return _apiInvitesPost(body: body);
  }

  ///
  @POST(path: '/api/invites', optionalBody: true)
  Future<chopper.Response> _apiInvitesPost({
    @Body() required MediaServerInviteRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'Invite_InviteFriend',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Invite"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<List<ScheduledJob>>> apiJobsGet() {
    generatedMapping.putIfAbsent(ScheduledJob, () => ScheduledJob.fromJsonFactory);

    return _apiJobsGet();
  }

  ///
  @GET(path: '/api/jobs')
  Future<chopper.Response<List<ScheduledJob>>> _apiJobsGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'Job_GetRunningJobs',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Job"],
      deprecated: false,
    ),
  });

  ///Trigger a cron job
  Future<chopper.Response> apiJobsPost({required TriggerJobRequest? body}) {
    return _apiJobsPost(body: body);
  }

  ///Trigger a cron job
  @POST(path: '/api/jobs', optionalBody: true)
  Future<chopper.Response> _apiJobsPost({
    @Body() required TriggerJobRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Trigger a cron job',
      operationId: 'Job_TriggerJob',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Job"],
      deprecated: false,
    ),
  });

  ///Cancels a running cron job
  Future<chopper.Response> apiJobsDelete({required ScheduledJob? body}) {
    return _apiJobsDelete(body: body);
  }

  ///Cancels a running cron job
  @DELETE(path: '/api/jobs')
  Future<chopper.Response> _apiJobsDelete({
    @Body() required ScheduledJob? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Cancels a running cron job',
      operationId: 'Job_InterruptJob',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Job"],
      deprecated: false,
    ),
  });

  ///Gets the list of Live TV channels.
  ///@param includeRefreshable Also channels that only play through the stream endpoint, their token having expired.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  Future<chopper.Response<List<LiveTvChannelDto>>> apiLiveTvChannelsGet({
    bool? includeRefreshable,
    String? xJellyfinToken,
  }) {
    generatedMapping.putIfAbsent(LiveTvChannelDto, () => LiveTvChannelDto.fromJsonFactory);

    return _apiLiveTvChannelsGet(includeRefreshable: includeRefreshable, xJellyfinToken: xJellyfinToken?.toString());
  }

  ///Gets the list of Live TV channels.
  ///@param includeRefreshable Also channels that only play through the stream endpoint, their token having expired.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  @GET(path: '/api/live-tv/channels')
  Future<chopper.Response<List<LiveTvChannelDto>>> _apiLiveTvChannelsGet({
    @Query('includeRefreshable') bool? includeRefreshable,
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the list of Live TV channels.',
      operationId: 'LiveTv_GetLiveTvChannels',
      consumes: [],
      produces: [],
      security: [],
      tags: ["LiveTv"],
      deprecated: false,
    ),
  });

  ///Resolves the first playable stream for a channel (refreshing tokens and falling back to backup sources).
  ///@param id
  ///@param canSendReferer The player sends the header of the field "referer": also gives the streams that need it.
  ///@param relay The player is in a browser, which cannot send it: relays such a stream when no other plays.
  ///@param died The "id" of the stream that stopped while it played: another is preferred, now and for a while.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  Future<chopper.Response<LiveTvStreamDto>> apiLiveTvChannelsIdStreamGet({
    required String? id,
    bool? canSendReferer,
    bool? relay,
    String? died,
    String? xJellyfinToken,
  }) {
    generatedMapping.putIfAbsent(LiveTvStreamDto, () => LiveTvStreamDto.fromJsonFactory);

    return _apiLiveTvChannelsIdStreamGet(
      id: id,
      canSendReferer: canSendReferer,
      relay: relay,
      died: died,
      xJellyfinToken: xJellyfinToken?.toString(),
    );
  }

  ///Resolves the first playable stream for a channel (refreshing tokens and falling back to backup sources).
  ///@param id
  ///@param canSendReferer The player sends the header of the field "referer": also gives the streams that need it.
  ///@param relay The player is in a browser, which cannot send it: relays such a stream when no other plays.
  ///@param died The "id" of the stream that stopped while it played: another is preferred, now and for a while.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  @GET(path: '/api/live-tv/channels/{id}/stream')
  Future<chopper.Response<LiveTvStreamDto>> _apiLiveTvChannelsIdStreamGet({
    @Path('id') required String? id,
    @Query('canSendReferer') bool? canSendReferer,
    @Query('relay') bool? relay,
    @Query('died') String? died,
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary:
          'Resolves the first playable stream for a channel (refreshing tokens and falling back to backup sources).',
      operationId: 'LiveTv_GetLiveTvChannelStream',
      consumes: [],
      produces: [],
      security: [],
      tags: ["LiveTv"],
      deprecated: false,
    ),
  });

  ///Gets the countries a Live TV provider lists.
  ///@param id
  ///@param baseUrl
  Future<chopper.Response<List<String>>> apiLiveTvAdminProvidersIdCountriesGet({required String? id, String? baseUrl}) {
    return _apiLiveTvAdminProvidersIdCountriesGet(id: id, baseUrl: baseUrl);
  }

  ///Gets the countries a Live TV provider lists.
  ///@param id
  ///@param baseUrl
  @GET(path: '/api/live-tv/admin/providers/{id}/countries')
  Future<chopper.Response<List<String>>> _apiLiveTvAdminProvidersIdCountriesGet({
    @Path('id') required String? id,
    @Query('baseUrl') String? baseUrl,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the countries a Live TV provider lists.',
      operationId: 'LiveTv_GetLiveTvProviderCountries',
      consumes: [],
      produces: [],
      security: [],
      tags: ["LiveTv"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<DebridLinkResult>> apiMediaDebridLinkPost({required DebridLinkRequest? body}) {
    generatedMapping.putIfAbsent(DebridLinkResult, () => DebridLinkResult.fromJsonFactory);

    return _apiMediaDebridLinkPost(body: body);
  }

  ///
  @POST(path: '/api/media/debrid-link', optionalBody: true)
  Future<chopper.Response<DebridLinkResult>> _apiMediaDebridLinkPost({
    @Body() required DebridLinkRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'MediaOperations_DebridLink',
      consumes: [],
      produces: [],
      security: [],
      tags: ["MediaOperations"],
      deprecated: false,
    ),
  });

  ///
  ///@param url
  Future<chopper.Response<RemoveLinkResult>> apiMediaRemoveLinkDelete({String? url}) {
    generatedMapping.putIfAbsent(RemoveLinkResult, () => RemoveLinkResult.fromJsonFactory);

    return _apiMediaRemoveLinkDelete(url: url);
  }

  ///
  ///@param url
  @DELETE(path: '/api/media/remove-link')
  Future<chopper.Response<RemoveLinkResult>> _apiMediaRemoveLinkDelete({
    @Query('url') String? url,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'MediaOperations_RemoveLink',
      consumes: [],
      produces: [],
      security: [],
      tags: ["MediaOperations"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<RemoveCorruptedFileResult>> apiMediaCorruptedFilePost({
    required RemoveCorruptedFileRequest? body,
  }) {
    generatedMapping.putIfAbsent(RemoveCorruptedFileResult, () => RemoveCorruptedFileResult.fromJsonFactory);

    return _apiMediaCorruptedFilePost(body: body);
  }

  ///
  @POST(path: '/api/media/corrupted-file', optionalBody: true)
  Future<chopper.Response<RemoveCorruptedFileResult>> _apiMediaCorruptedFilePost({
    @Body() required RemoveCorruptedFileRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'MediaOperations_RemoveCorruptedFile',
      consumes: [],
      produces: [],
      security: [],
      tags: ["MediaOperations"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response<String>> apiMegaDebridCallbackPost() {
    return _apiMegaDebridCallbackPost();
  }

  ///
  @POST(path: '/api/mega-debrid/callback', optionalBody: true)
  Future<chopper.Response<String>> _apiMegaDebridCallbackPost({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'MegaDebrid_SuccessCallback',
      consumes: [],
      produces: [],
      security: [],
      tags: ["MegaDebrid"],
      deprecated: false,
    ),
  });

  ///Gets the list of enabled providers.
  ///@param searchEnabled Indicates if it should return only providers which have the search functionality.
  Future<chopper.Response<List<IProvider>>> apiProvidersGet({bool? searchEnabled}) {
    generatedMapping.putIfAbsent(IProvider, () => IProvider.fromJsonFactory);

    return _apiProvidersGet(searchEnabled: searchEnabled);
  }

  ///Gets the list of enabled providers.
  ///@param searchEnabled Indicates if it should return only providers which have the search functionality.
  @GET(path: '/api/providers')
  Future<chopper.Response<List<IProvider>>> _apiProvidersGet({
    @Query('searchEnabled') bool? searchEnabled,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the list of enabled providers.',
      operationId: 'Provider_GetAvailableProviders',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Provider"],
      deprecated: false,
    ),
  });

  ///Gets every provider regardless of enabled state (management view).
  Future<chopper.Response<List<IProvider>>> apiProvidersAllGet() {
    generatedMapping.putIfAbsent(IProvider, () => IProvider.fromJsonFactory);

    return _apiProvidersAllGet();
  }

  ///Gets every provider regardless of enabled state (management view).
  @GET(path: '/api/providers/all')
  Future<chopper.Response<List<IProvider>>> _apiProvidersAllGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets every provider regardless of enabled state (management view).',
      operationId: 'Provider_GetAllProviders',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Provider"],
      deprecated: false,
    ),
  });

  ///Updates a provider's configuration.
  ///@param providerId
  Future<chopper.Response<IProvider>> apiProvidersProviderIdPut({
    required String? providerId,
    required UpdateProviderRequest? body,
  }) {
    generatedMapping.putIfAbsent(IProvider, () => IProvider.fromJsonFactory);

    return _apiProvidersProviderIdPut(providerId: providerId, body: body);
  }

  ///Updates a provider's configuration.
  ///@param providerId
  @PUT(path: '/api/providers/{providerId}', optionalBody: true)
  Future<chopper.Response<IProvider>> _apiProvidersProviderIdPut({
    @Path('providerId') required String? providerId,
    @Body() required UpdateProviderRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Updates a provider\'s configuration.',
      operationId: 'Provider_UpdateProvider',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Provider"],
      deprecated: false,
    ),
  });

  ///Gets the available search filters for a given provider and a media category
  ///@param providerId
  ///@param mediaCategory
  Future<chopper.Response<List<ISearchFilter>>> apiProvidersProviderIdSearchFiltersGet({
    required String? providerId,
    enums.MediaCategory? mediaCategory,
  }) {
    generatedMapping.putIfAbsent(ISearchFilter, () => ISearchFilter.fromJsonFactory);

    return _apiProvidersProviderIdSearchFiltersGet(
      providerId: providerId,
      mediaCategory: mediaCategory?.value?.toString(),
    );
  }

  ///Gets the available search filters for a given provider and a media category
  ///@param providerId
  ///@param mediaCategory
  @GET(path: '/api/providers/{providerId}/search-filters')
  Future<chopper.Response<List<ISearchFilter>>> _apiProvidersProviderIdSearchFiltersGet({
    @Path('providerId') required String? providerId,
    @Query('mediaCategory') String? mediaCategory,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the available search filters for a given provider and a media category',
      operationId: 'Provider_GetProviderFilters',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Provider"],
      deprecated: false,
    ),
  });

  ///Search the provider website and gets the results. The results are paginated.
  ///@param providerId The provider id on which to perform the search
  Future<chopper.Response<PaginatedResponseOfProviderSearchItemDto>> apiProvidersProviderIdSearchPost({
    required String? providerId,
    required ApiMediaSearchRequest? body,
  }) {
    generatedMapping.putIfAbsent(
      PaginatedResponseOfProviderSearchItemDto,
      () => PaginatedResponseOfProviderSearchItemDto.fromJsonFactory,
    );

    return _apiProvidersProviderIdSearchPost(providerId: providerId, body: body);
  }

  ///Search the provider website and gets the results. The results are paginated.
  ///@param providerId The provider id on which to perform the search
  @POST(path: '/api/providers/{providerId}/search', optionalBody: true)
  Future<chopper.Response<PaginatedResponseOfProviderSearchItemDto>> _apiProvidersProviderIdSearchPost({
    @Path('providerId') required String? providerId,
    @Body() required ApiMediaSearchRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Search the provider website and gets the results. The results are paginated.',
      operationId: 'Provider_Search',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Provider"],
      deprecated: false,
    ),
  });

  ///Gets the Live TV channel source (DB value, or config fallback when never saved).
  Future<chopper.Response<LiveTvSourceResult>> apiSettingsLiveTvSourceGet() {
    generatedMapping.putIfAbsent(LiveTvSourceResult, () => LiveTvSourceResult.fromJsonFactory);

    return _apiSettingsLiveTvSourceGet();
  }

  ///Gets the Live TV channel source (DB value, or config fallback when never saved).
  @GET(path: '/api/settings/live-tv-source')
  Future<chopper.Response<LiveTvSourceResult>> _apiSettingsLiveTvSourceGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the Live TV channel source (DB value, or config fallback when never saved).',
      operationId: 'Settings_GetLiveTvSource',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Settings"],
      deprecated: false,
    ),
  });

  ///Updates the Live TV channel source. Applies from the next LiveTvChannelsJob run.
  Future<chopper.Response<LiveTvSourceResult>> apiSettingsLiveTvSourcePut({required UpdateLiveTvSourceRequest? body}) {
    generatedMapping.putIfAbsent(LiveTvSourceResult, () => LiveTvSourceResult.fromJsonFactory);

    return _apiSettingsLiveTvSourcePut(body: body);
  }

  ///Updates the Live TV channel source. Applies from the next LiveTvChannelsJob run.
  @PUT(path: '/api/settings/live-tv-source', optionalBody: true)
  Future<chopper.Response<LiveTvSourceResult>> _apiSettingsLiveTvSourcePut({
    @Body() required UpdateLiveTvSourceRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Updates the Live TV channel source. Applies from the next LiveTvChannelsJob run.',
      operationId: 'Settings_UpdateLiveTvSource',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Settings"],
      deprecated: false,
    ),
  });

  ///Gets the list of countries the current Live TV source exposes (empty if it can't be reached).
  Future<chopper.Response<List<String>>> apiSettingsLiveTvSourceCountriesGet() {
    return _apiSettingsLiveTvSourceCountriesGet();
  }

  ///Gets the list of countries the current Live TV source exposes (empty if it can't be reached).
  @GET(path: '/api/settings/live-tv-source/countries')
  Future<chopper.Response<List<String>>> _apiSettingsLiveTvSourceCountriesGet({
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the list of countries the current Live TV source exposes (empty if it can\'t be reached).',
      operationId: 'Settings_GetLiveTvSourceCountries',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Settings"],
      deprecated: false,
    ),
  });

  ///
  Future<chopper.Response> apiTorrentsUploadPost({
    List<int>? file,
    String? mediaName,
    dynamic mediaCategory,
    String? authorId,
  }) {
    return _apiTorrentsUploadPost(file: file, mediaName: mediaName, mediaCategory: mediaCategory, authorId: authorId);
  }

  ///
  @POST(path: '/api/torrents/upload', optionalBody: true)
  @Multipart()
  Future<chopper.Response> _apiTorrentsUploadPost({
    @PartFile() List<int>? file,
    @Part('mediaName') String? mediaName,
    @Part('mediaCategory') dynamic mediaCategory,
    @Part('authorId') String? authorId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'Torrent_UploadTorrent',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Torrent"],
      deprecated: false,
    ),
  });

  ///Gets the caller's ready-to-watch events after the given id, oldest first.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param afterId Only events with a greater id. Omit for the first-run baseline (no items, latestId only).
  ///@param limit Maximum number of events (default 50, max 100).
  ///@param includeBooks Also return books. Off by default: older apps don't know them.
  Future<chopper.Response<ReadyNotificationsResponse>> apiNotificationsGet({
    String? xJellyfinToken,
    int? afterId,
    int? limit,
    bool? includeBooks,
  }) {
    generatedMapping.putIfAbsent(ReadyNotificationsResponse, () => ReadyNotificationsResponse.fromJsonFactory);

    return _apiNotificationsGet(
      xJellyfinToken: xJellyfinToken?.toString(),
      afterId: afterId,
      limit: limit,
      includeBooks: includeBooks,
    );
  }

  ///Gets the caller's ready-to-watch events after the given id, oldest first.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param afterId Only events with a greater id. Omit for the first-run baseline (no items, latestId only).
  ///@param limit Maximum number of events (default 50, max 100).
  ///@param includeBooks Also return books. Off by default: older apps don't know them.
  @GET(path: '/api/notifications')
  Future<chopper.Response<ReadyNotificationsResponse>> _apiNotificationsGet({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Query('afterId') int? afterId,
    @Query('limit') int? limit,
    @Query('includeBooks') bool? includeBooks,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the caller\'s ready-to-watch events after the given id, oldest first.',
      operationId: 'Notifications_GetNotifications',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Gets the caller's notification preferences (defaults when none stored).
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  Future<chopper.Response<NotificationPreferencesDto>> apiNotificationsPreferencesGet({String? xJellyfinToken}) {
    generatedMapping.putIfAbsent(NotificationPreferencesDto, () => NotificationPreferencesDto.fromJsonFactory);

    return _apiNotificationsPreferencesGet(xJellyfinToken: xJellyfinToken?.toString());
  }

  ///Gets the caller's notification preferences (defaults when none stored).
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  @GET(path: '/api/notifications/preferences')
  Future<chopper.Response<NotificationPreferencesDto>> _apiNotificationsPreferencesGet({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the caller\'s notification preferences (defaults when none stored).',
      operationId: 'Notifications_GetPreferences',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Updates the caller's notification preferences.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  Future<chopper.Response> apiNotificationsPreferencesPut({
    String? xJellyfinToken,
    required NotificationPreferencesDto? body,
  }) {
    return _apiNotificationsPreferencesPut(xJellyfinToken: xJellyfinToken?.toString(), body: body);
  }

  ///Updates the caller's notification preferences.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  @PUT(path: '/api/notifications/preferences', optionalBody: true)
  Future<chopper.Response> _apiNotificationsPreferencesPut({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Body() required NotificationPreferencesDto? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Updates the caller\'s notification preferences.',
      operationId: 'Notifications_UpdatePreferences',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Gets whether the caller follows the series and whether JellyBot tracks it.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param seriesId The Jellyfin series id.
  Future<chopper.Response<SeriesSubscriptionDto>> apiNotificationsSubscriptionsSeriesIdGet({
    String? xJellyfinToken,
    required String? seriesId,
  }) {
    generatedMapping.putIfAbsent(SeriesSubscriptionDto, () => SeriesSubscriptionDto.fromJsonFactory);

    return _apiNotificationsSubscriptionsSeriesIdGet(xJellyfinToken: xJellyfinToken?.toString(), seriesId: seriesId);
  }

  ///Gets whether the caller follows the series and whether JellyBot tracks it.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param seriesId The Jellyfin series id.
  @GET(path: '/api/notifications/subscriptions/{seriesId}')
  Future<chopper.Response<SeriesSubscriptionDto>> _apiNotificationsSubscriptionsSeriesIdGet({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Path('seriesId') required String? seriesId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets whether the caller follows the series and whether JellyBot tracks it.',
      operationId: 'Notifications_GetSubscription',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Subscribes the caller to the series.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param seriesId The Jellyfin series id.
  Future<chopper.Response> apiNotificationsSubscriptionsSeriesIdPut({
    String? xJellyfinToken,
    required String? seriesId,
  }) {
    return _apiNotificationsSubscriptionsSeriesIdPut(xJellyfinToken: xJellyfinToken?.toString(), seriesId: seriesId);
  }

  ///Subscribes the caller to the series.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param seriesId The Jellyfin series id.
  @PUT(path: '/api/notifications/subscriptions/{seriesId}', optionalBody: true)
  Future<chopper.Response> _apiNotificationsSubscriptionsSeriesIdPut({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Path('seriesId') required String? seriesId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Subscribes the caller to the series.',
      operationId: 'Notifications_Subscribe',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Unsubscribes the caller from the series.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param seriesId The Jellyfin series id.
  Future<chopper.Response> apiNotificationsSubscriptionsSeriesIdDelete({
    String? xJellyfinToken,
    required String? seriesId,
  }) {
    return _apiNotificationsSubscriptionsSeriesIdDelete(xJellyfinToken: xJellyfinToken?.toString(), seriesId: seriesId);
  }

  ///Unsubscribes the caller from the series.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param seriesId The Jellyfin series id.
  @DELETE(path: '/api/notifications/subscriptions/{seriesId}')
  Future<chopper.Response> _apiNotificationsSubscriptionsSeriesIdDelete({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Path('seriesId') required String? seriesId,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Unsubscribes the caller from the series.',
      operationId: 'Notifications_Unsubscribe',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Gets the caller's ready-to-watch events before the given id, newest first.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param beforeId Only events with a smaller id. Omit for the newest page.
  ///@param limit Maximum number of events (default 50, max 100).
  ///@param includeBooks Also return books. Off by default: older apps don't know them.
  Future<chopper.Response<ReadyNotificationHistoryResponse>> apiNotificationsHistoryGet({
    String? xJellyfinToken,
    int? beforeId,
    int? limit,
    bool? includeBooks,
  }) {
    generatedMapping.putIfAbsent(
      ReadyNotificationHistoryResponse,
      () => ReadyNotificationHistoryResponse.fromJsonFactory,
    );

    return _apiNotificationsHistoryGet(
      xJellyfinToken: xJellyfinToken?.toString(),
      beforeId: beforeId,
      limit: limit,
      includeBooks: includeBooks,
    );
  }

  ///Gets the caller's ready-to-watch events before the given id, newest first.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param beforeId Only events with a smaller id. Omit for the newest page.
  ///@param limit Maximum number of events (default 50, max 100).
  ///@param includeBooks Also return books. Off by default: older apps don't know them.
  @GET(path: '/api/notifications/history')
  Future<chopper.Response<ReadyNotificationHistoryResponse>> _apiNotificationsHistoryGet({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Query('beforeId') int? beforeId,
    @Query('limit') int? limit,
    @Query('includeBooks') bool? includeBooks,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Gets the caller\'s ready-to-watch events before the given id, newest first.',
      operationId: 'Notifications_GetHistory',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Marks the caller's events read up to the given id (the stored value only moves forward).
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  Future<chopper.Response> apiNotificationsReadPut({
    String? xJellyfinToken,
    required MarkNotificationsReadRequest? body,
  }) {
    return _apiNotificationsReadPut(xJellyfinToken: xJellyfinToken?.toString(), body: body);
  }

  ///Marks the caller's events read up to the given id (the stored value only moves forward).
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  @PUT(path: '/api/notifications/read', optionalBody: true)
  Future<chopper.Response> _apiNotificationsReadPut({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Body() required MarkNotificationsReadRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Marks the caller\'s events read up to the given id (the stored value only moves forward).',
      operationId: 'Notifications_MarkRead',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Notifications"],
      deprecated: false,
    ),
  });

  ///Most watched movies and series on the server by minutes, with how many people watched them.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param days
  ///@param limit
  Future<chopper.Response<List<TopTitleDto>>> apiDiscoverPopularGet({String? xJellyfinToken, int? days, int? limit}) {
    generatedMapping.putIfAbsent(TopTitleDto, () => TopTitleDto.fromJsonFactory);

    return _apiDiscoverPopularGet(xJellyfinToken: xJellyfinToken?.toString(), days: days, limit: limit);
  }

  ///Most watched movies and series on the server by minutes, with how many people watched them.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token, validated against the JellyBot Jellyfin server.
  ///@param days
  ///@param limit
  @GET(path: '/api/discover/popular')
  Future<chopper.Response<List<TopTitleDto>>> _apiDiscoverPopularGet({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Query('days') int? days,
    @Query('limit') int? limit,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Most watched movies and series on the server by minutes, with how many people watched them.',
      operationId: 'Discover_GetPopular',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Discover"],
      deprecated: false,
    ),
  });

  ///Searches every provider and groups the results by title + year + type, with a poster, whether the title is
  ///already on the server and the release JellyBot would add. Release details and other versions: admins only.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  Future<chopper.Response<AddSearchResponseDto>> apiAddSearchPost({
    String? xJellyfinToken,
    required AddSearchRequest? body,
  }) {
    generatedMapping.putIfAbsent(AddSearchResponseDto, () => AddSearchResponseDto.fromJsonFactory);

    return _apiAddSearchPost(xJellyfinToken: xJellyfinToken?.toString(), body: body);
  }

  ///Searches every provider and groups the results by title + year + type, with a poster, whether the title is
  ///already on the server and the release JellyBot would add. Release details and other versions: admins only.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  @POST(path: '/api/add/search', optionalBody: true)
  Future<chopper.Response<AddSearchResponseDto>> _apiAddSearchPost({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Body() required AddSearchRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary:
          '''Searches every provider and groups the results by title + year + type, with a poster, whether the title is
already on the server and the release JellyBot would add. Release details and other versions: admins only.''',
      operationId: 'Add_Search',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Add"],
      deprecated: false,
    ),
  });

  ///The titles of a partial search, completed by the sites that answered since. Held until there is something new, a few seconds at
  ///most. No site is asked again.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  ///@param searchId From the last answer
  ///@param revision From the last answer
  Future<chopper.Response<AddSearchResponseDto>> apiAddSearchSearchIdGet({
    String? xJellyfinToken,
    required String? searchId,
    int? revision,
  }) {
    generatedMapping.putIfAbsent(AddSearchResponseDto, () => AddSearchResponseDto.fromJsonFactory);

    return _apiAddSearchSearchIdGet(xJellyfinToken: xJellyfinToken?.toString(), searchId: searchId, revision: revision);
  }

  ///The titles of a partial search, completed by the sites that answered since. Held until there is something new, a few seconds at
  ///most. No site is asked again.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  ///@param searchId From the last answer
  ///@param revision From the last answer
  @GET(path: '/api/add/search/{searchId}')
  Future<chopper.Response<AddSearchResponseDto>> _apiAddSearchSearchIdGet({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Path('searchId') required String? searchId,
    @Query('revision') int? revision,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary:
          '''The titles of a partial search, completed by the sites that answered since. Held until there is something new, a few seconds at
most. No site is asked again.''',
      operationId: 'Add_ContinueSearch',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Add"],
      deprecated: false,
    ),
  });

  ///Follows a book series on every site of the given releases: everything available, then each new tome or
  ///chapter. A site already followed is skipped, and one that fails costs nothing to the others.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  Future<chopper.Response<AddBookResultDto>> apiAddBookPost({String? xJellyfinToken, required AddBookRequest? body}) {
    generatedMapping.putIfAbsent(AddBookResultDto, () => AddBookResultDto.fromJsonFactory);

    return _apiAddBookPost(xJellyfinToken: xJellyfinToken?.toString(), body: body);
  }

  ///Follows a book series on every site of the given releases: everything available, then each new tome or
  ///chapter. A site already followed is skipped, and one that fails costs nothing to the others.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  @POST(path: '/api/add/book', optionalBody: true)
  Future<chopper.Response<AddBookResultDto>> _apiAddBookPost({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @Body() required AddBookRequest? body,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '''Follows a book series on every site of the given releases: everything available, then each new tome or
chapter. A site already followed is skipped, and one that fails costs nothing to the others.''',
      operationId: 'Add_AddBook',
      consumes: [],
      produces: [],
      security: [],
      tags: ["Add"],
      deprecated: false,
    ),
  });

  ///The caller's additions of the last 60 days (everyone's with all=true), newest first.
  ///@param all
  ///@param includeBooks Also return books. Off by default: older apps don't know them.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  Future<chopper.Response<List<AdditionDto>>> apiMeAdditionsGet({
    bool? all,
    bool? includeBooks,
    String? xJellyfinToken,
  }) {
    generatedMapping.putIfAbsent(AdditionDto, () => AdditionDto.fromJsonFactory);

    return _apiMeAdditionsGet(all: all, includeBooks: includeBooks, xJellyfinToken: xJellyfinToken?.toString());
  }

  ///The caller's additions of the last 60 days (everyone's with all=true), newest first.
  ///@param all
  ///@param includeBooks Also return books. Off by default: older apps don't know them.
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  @GET(path: '/api/me/additions')
  Future<chopper.Response<List<AdditionDto>>> _apiMeAdditionsGet({
    @Query('all') bool? all,
    @Query('includeBooks') bool? includeBooks,
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'The caller\'s additions of the last 60 days (everyone\'s with all=true), newest first.',
      operationId: 'MyAdditions_GetAdditions',
      consumes: [],
      produces: [],
      security: [],
      tags: ["MyAdditions"],
      deprecated: false,
    ),
  });

  ///
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  Future<chopper.Response<MyAccessDto>> apiMeAccessGet({String? xJellyfinToken}) {
    generatedMapping.putIfAbsent(MyAccessDto, () => MyAccessDto.fromJsonFactory);

    return _apiMeAccessGet(xJellyfinToken: xJellyfinToken?.toString());
  }

  ///
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  @GET(path: '/api/me/access')
  Future<chopper.Response<MyAccessDto>> _apiMeAccessGet({
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: '',
      operationId: 'MyAccess_GetAccess',
      consumes: [],
      produces: [],
      security: [],
      tags: ["MyAccess"],
      deprecated: false,
    ),
  });

  ///Removes one of the caller's additions while it is still waiting or in problem.
  ///@param id
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  Future<chopper.Response> apiMeAdditionsIdDelete({required String? id, String? xJellyfinToken}) {
    return _apiMeAdditionsIdDelete(id: id, xJellyfinToken: xJellyfinToken?.toString());
  }

  ///Removes one of the caller's additions while it is still waiting or in problem.
  ///@param id
  ///@param X-Jellyfin-Token The caller's Jellyfin access token.
  @DELETE(path: '/api/me/additions/{id}')
  Future<chopper.Response> _apiMeAdditionsIdDelete({
    @Path('id') required String? id,
    @Header('X-Jellyfin-Token') String? xJellyfinToken,
    @chopper.Tag()
    SwaggerMetaData swaggerMetaData = const SwaggerMetaData(
      description: '',
      summary: 'Removes one of the caller\'s additions while it is still waiting or in problem.',
      operationId: 'MyAdditions_RemoveAddition',
      consumes: [],
      produces: [],
      security: [],
      tags: ["MyAdditions"],
      deprecated: false,
    ),
  });
}

@JsonSerializable(explicitToJson: true)
class ApiClientDto {
  const ApiClientDto({
    this.id,
    this.name,
    this.type,
    this.baseUrl,
    this.username,
    this.hasApiKey,
    this.hasPassword,
    this.isEnabled,
    this.isActive,
    this.subscriptionExpiresAt,
    this.priority,
    this.maxConcurrentRequests,
    this.rateLimitPerMinute,
    this.isTorrentClient,
    this.createdAt,
    this.updatedAt,
  });

  factory ApiClientDto.fromJson(Map<String, dynamic> json) => _$ApiClientDtoFromJson(json);

  static const toJsonFactory = _$ApiClientDtoToJson;
  Map<String, dynamic> toJson() => _$ApiClientDtoToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'type', includeIfNull: false)
  final String? type;
  @JsonKey(name: 'baseUrl', includeIfNull: false)
  final String? baseUrl;
  @JsonKey(name: 'username', includeIfNull: false)
  final String? username;
  @JsonKey(name: 'hasApiKey', includeIfNull: false)
  final bool? hasApiKey;
  @JsonKey(name: 'hasPassword', includeIfNull: false)
  final bool? hasPassword;
  @JsonKey(name: 'isEnabled', includeIfNull: false)
  final bool? isEnabled;
  @JsonKey(name: 'isActive', includeIfNull: false)
  final bool? isActive;
  @JsonKey(name: 'subscriptionExpiresAt', includeIfNull: false)
  final DateTime? subscriptionExpiresAt;
  @JsonKey(name: 'priority', includeIfNull: false)
  final int? priority;
  @JsonKey(name: 'maxConcurrentRequests', includeIfNull: false)
  final int? maxConcurrentRequests;
  @JsonKey(name: 'rateLimitPerMinute', includeIfNull: false)
  final int? rateLimitPerMinute;
  @JsonKey(name: 'isTorrentClient', includeIfNull: false)
  final bool? isTorrentClient;
  @JsonKey(name: 'createdAt', includeIfNull: false)
  final DateTime? createdAt;
  @JsonKey(name: 'updatedAt', includeIfNull: false)
  final DateTime? updatedAt;
  static const fromJsonFactory = _$ApiClientDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiClientDto &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.type, type) || const DeepCollectionEquality().equals(other.type, type)) &&
            (identical(other.baseUrl, baseUrl) || const DeepCollectionEquality().equals(other.baseUrl, baseUrl)) &&
            (identical(other.username, username) || const DeepCollectionEquality().equals(other.username, username)) &&
            (identical(other.hasApiKey, hasApiKey) ||
                const DeepCollectionEquality().equals(other.hasApiKey, hasApiKey)) &&
            (identical(other.hasPassword, hasPassword) ||
                const DeepCollectionEquality().equals(other.hasPassword, hasPassword)) &&
            (identical(other.isEnabled, isEnabled) ||
                const DeepCollectionEquality().equals(other.isEnabled, isEnabled)) &&
            (identical(other.isActive, isActive) || const DeepCollectionEquality().equals(other.isActive, isActive)) &&
            (identical(other.subscriptionExpiresAt, subscriptionExpiresAt) ||
                const DeepCollectionEquality().equals(other.subscriptionExpiresAt, subscriptionExpiresAt)) &&
            (identical(other.priority, priority) || const DeepCollectionEquality().equals(other.priority, priority)) &&
            (identical(other.maxConcurrentRequests, maxConcurrentRequests) ||
                const DeepCollectionEquality().equals(other.maxConcurrentRequests, maxConcurrentRequests)) &&
            (identical(other.rateLimitPerMinute, rateLimitPerMinute) ||
                const DeepCollectionEquality().equals(other.rateLimitPerMinute, rateLimitPerMinute)) &&
            (identical(other.isTorrentClient, isTorrentClient) ||
                const DeepCollectionEquality().equals(other.isTorrentClient, isTorrentClient)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(other.createdAt, createdAt)) &&
            (identical(other.updatedAt, updatedAt) ||
                const DeepCollectionEquality().equals(other.updatedAt, updatedAt)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(type) ^
      const DeepCollectionEquality().hash(baseUrl) ^
      const DeepCollectionEquality().hash(username) ^
      const DeepCollectionEquality().hash(hasApiKey) ^
      const DeepCollectionEquality().hash(hasPassword) ^
      const DeepCollectionEquality().hash(isEnabled) ^
      const DeepCollectionEquality().hash(isActive) ^
      const DeepCollectionEquality().hash(subscriptionExpiresAt) ^
      const DeepCollectionEquality().hash(priority) ^
      const DeepCollectionEquality().hash(maxConcurrentRequests) ^
      const DeepCollectionEquality().hash(rateLimitPerMinute) ^
      const DeepCollectionEquality().hash(isTorrentClient) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(updatedAt) ^
      runtimeType.hashCode;
}

extension $ApiClientDtoExtension on ApiClientDto {
  ApiClientDto copyWith({
    String? id,
    String? name,
    String? type,
    String? baseUrl,
    String? username,
    bool? hasApiKey,
    bool? hasPassword,
    bool? isEnabled,
    bool? isActive,
    DateTime? subscriptionExpiresAt,
    int? priority,
    int? maxConcurrentRequests,
    int? rateLimitPerMinute,
    bool? isTorrentClient,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ApiClientDto(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      baseUrl: baseUrl ?? this.baseUrl,
      username: username ?? this.username,
      hasApiKey: hasApiKey ?? this.hasApiKey,
      hasPassword: hasPassword ?? this.hasPassword,
      isEnabled: isEnabled ?? this.isEnabled,
      isActive: isActive ?? this.isActive,
      subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
      priority: priority ?? this.priority,
      maxConcurrentRequests: maxConcurrentRequests ?? this.maxConcurrentRequests,
      rateLimitPerMinute: rateLimitPerMinute ?? this.rateLimitPerMinute,
      isTorrentClient: isTorrentClient ?? this.isTorrentClient,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  ApiClientDto copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? name,
    Wrapped<String?>? type,
    Wrapped<String?>? baseUrl,
    Wrapped<String?>? username,
    Wrapped<bool?>? hasApiKey,
    Wrapped<bool?>? hasPassword,
    Wrapped<bool?>? isEnabled,
    Wrapped<bool?>? isActive,
    Wrapped<DateTime?>? subscriptionExpiresAt,
    Wrapped<int?>? priority,
    Wrapped<int?>? maxConcurrentRequests,
    Wrapped<int?>? rateLimitPerMinute,
    Wrapped<bool?>? isTorrentClient,
    Wrapped<DateTime?>? createdAt,
    Wrapped<DateTime?>? updatedAt,
  }) {
    return ApiClientDto(
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      type: (type != null ? type.value : this.type),
      baseUrl: (baseUrl != null ? baseUrl.value : this.baseUrl),
      username: (username != null ? username.value : this.username),
      hasApiKey: (hasApiKey != null ? hasApiKey.value : this.hasApiKey),
      hasPassword: (hasPassword != null ? hasPassword.value : this.hasPassword),
      isEnabled: (isEnabled != null ? isEnabled.value : this.isEnabled),
      isActive: (isActive != null ? isActive.value : this.isActive),
      subscriptionExpiresAt: (subscriptionExpiresAt != null ? subscriptionExpiresAt.value : this.subscriptionExpiresAt),
      priority: (priority != null ? priority.value : this.priority),
      maxConcurrentRequests: (maxConcurrentRequests != null ? maxConcurrentRequests.value : this.maxConcurrentRequests),
      rateLimitPerMinute: (rateLimitPerMinute != null ? rateLimitPerMinute.value : this.rateLimitPerMinute),
      isTorrentClient: (isTorrentClient != null ? isTorrentClient.value : this.isTorrentClient),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      updatedAt: (updatedAt != null ? updatedAt.value : this.updatedAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ProblemDetails {
  const ProblemDetails({this.type, this.title, this.status, this.detail, this.instance, this.extensions});

  factory ProblemDetails.fromJson(Map<String, dynamic> json) => _$ProblemDetailsFromJson(json);

  static const toJsonFactory = _$ProblemDetailsToJson;
  Map<String, dynamic> toJson() => _$ProblemDetailsToJson(this);

  @JsonKey(name: 'type', includeIfNull: false)
  final String? type;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'status', includeIfNull: false)
  final int? status;
  @JsonKey(name: 'detail', includeIfNull: false)
  final String? detail;
  @JsonKey(name: 'instance', includeIfNull: false)
  final String? instance;
  @JsonKey(name: 'extensions', includeIfNull: false)
  final Map<String, dynamic>? extensions;
  static const fromJsonFactory = _$ProblemDetailsFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ProblemDetails &&
            (identical(other.type, type) || const DeepCollectionEquality().equals(other.type, type)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.status, status) || const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.detail, detail) || const DeepCollectionEquality().equals(other.detail, detail)) &&
            (identical(other.instance, instance) || const DeepCollectionEquality().equals(other.instance, instance)) &&
            (identical(other.extensions, extensions) ||
                const DeepCollectionEquality().equals(other.extensions, extensions)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(type) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(detail) ^
      const DeepCollectionEquality().hash(instance) ^
      const DeepCollectionEquality().hash(extensions) ^
      runtimeType.hashCode;
}

extension $ProblemDetailsExtension on ProblemDetails {
  ProblemDetails copyWith({
    String? type,
    String? title,
    int? status,
    String? detail,
    String? instance,
    Map<String, dynamic>? extensions,
  }) {
    return ProblemDetails(
      type: type ?? this.type,
      title: title ?? this.title,
      status: status ?? this.status,
      detail: detail ?? this.detail,
      instance: instance ?? this.instance,
      extensions: extensions ?? this.extensions,
    );
  }

  ProblemDetails copyWithWrapped({
    Wrapped<String?>? type,
    Wrapped<String?>? title,
    Wrapped<int?>? status,
    Wrapped<String?>? detail,
    Wrapped<String?>? instance,
    Wrapped<Map<String, dynamic>?>? extensions,
  }) {
    return ProblemDetails(
      type: (type != null ? type.value : this.type),
      title: (title != null ? title.value : this.title),
      status: (status != null ? status.value : this.status),
      detail: (detail != null ? detail.value : this.detail),
      instance: (instance != null ? instance.value : this.instance),
      extensions: (extensions != null ? extensions.value : this.extensions),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CreateApiClientRequest {
  const CreateApiClientRequest({
    this.name,
    this.type,
    this.baseUrl,
    this.apiKey,
    this.username,
    this.password,
    this.isEnabled,
    this.subscriptionExpiresAt,
    this.priority,
    this.maxConcurrentRequests,
    this.rateLimitPerMinute,
    this.isTorrentClient,
  });

  factory CreateApiClientRequest.fromJson(Map<String, dynamic> json) => _$CreateApiClientRequestFromJson(json);

  static const toJsonFactory = _$CreateApiClientRequestToJson;
  Map<String, dynamic> toJson() => _$CreateApiClientRequestToJson(this);

  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'type', includeIfNull: false)
  final String? type;
  @JsonKey(name: 'baseUrl', includeIfNull: false)
  final String? baseUrl;
  @JsonKey(name: 'apiKey', includeIfNull: false)
  final String? apiKey;
  @JsonKey(name: 'username', includeIfNull: false)
  final String? username;
  @JsonKey(name: 'password', includeIfNull: false)
  final String? password;
  @JsonKey(name: 'isEnabled', includeIfNull: false)
  final bool? isEnabled;
  @JsonKey(name: 'subscriptionExpiresAt', includeIfNull: false)
  final DateTime? subscriptionExpiresAt;
  @JsonKey(name: 'priority', includeIfNull: false)
  final int? priority;
  @JsonKey(name: 'maxConcurrentRequests', includeIfNull: false)
  final int? maxConcurrentRequests;
  @JsonKey(name: 'rateLimitPerMinute', includeIfNull: false)
  final int? rateLimitPerMinute;
  @JsonKey(name: 'isTorrentClient', includeIfNull: false)
  final bool? isTorrentClient;
  static const fromJsonFactory = _$CreateApiClientRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CreateApiClientRequest &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.type, type) || const DeepCollectionEquality().equals(other.type, type)) &&
            (identical(other.baseUrl, baseUrl) || const DeepCollectionEquality().equals(other.baseUrl, baseUrl)) &&
            (identical(other.apiKey, apiKey) || const DeepCollectionEquality().equals(other.apiKey, apiKey)) &&
            (identical(other.username, username) || const DeepCollectionEquality().equals(other.username, username)) &&
            (identical(other.password, password) || const DeepCollectionEquality().equals(other.password, password)) &&
            (identical(other.isEnabled, isEnabled) ||
                const DeepCollectionEquality().equals(other.isEnabled, isEnabled)) &&
            (identical(other.subscriptionExpiresAt, subscriptionExpiresAt) ||
                const DeepCollectionEquality().equals(other.subscriptionExpiresAt, subscriptionExpiresAt)) &&
            (identical(other.priority, priority) || const DeepCollectionEquality().equals(other.priority, priority)) &&
            (identical(other.maxConcurrentRequests, maxConcurrentRequests) ||
                const DeepCollectionEquality().equals(other.maxConcurrentRequests, maxConcurrentRequests)) &&
            (identical(other.rateLimitPerMinute, rateLimitPerMinute) ||
                const DeepCollectionEquality().equals(other.rateLimitPerMinute, rateLimitPerMinute)) &&
            (identical(other.isTorrentClient, isTorrentClient) ||
                const DeepCollectionEquality().equals(other.isTorrentClient, isTorrentClient)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(type) ^
      const DeepCollectionEquality().hash(baseUrl) ^
      const DeepCollectionEquality().hash(apiKey) ^
      const DeepCollectionEquality().hash(username) ^
      const DeepCollectionEquality().hash(password) ^
      const DeepCollectionEquality().hash(isEnabled) ^
      const DeepCollectionEquality().hash(subscriptionExpiresAt) ^
      const DeepCollectionEquality().hash(priority) ^
      const DeepCollectionEquality().hash(maxConcurrentRequests) ^
      const DeepCollectionEquality().hash(rateLimitPerMinute) ^
      const DeepCollectionEquality().hash(isTorrentClient) ^
      runtimeType.hashCode;
}

extension $CreateApiClientRequestExtension on CreateApiClientRequest {
  CreateApiClientRequest copyWith({
    String? name,
    String? type,
    String? baseUrl,
    String? apiKey,
    String? username,
    String? password,
    bool? isEnabled,
    DateTime? subscriptionExpiresAt,
    int? priority,
    int? maxConcurrentRequests,
    int? rateLimitPerMinute,
    bool? isTorrentClient,
  }) {
    return CreateApiClientRequest(
      name: name ?? this.name,
      type: type ?? this.type,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      username: username ?? this.username,
      password: password ?? this.password,
      isEnabled: isEnabled ?? this.isEnabled,
      subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
      priority: priority ?? this.priority,
      maxConcurrentRequests: maxConcurrentRequests ?? this.maxConcurrentRequests,
      rateLimitPerMinute: rateLimitPerMinute ?? this.rateLimitPerMinute,
      isTorrentClient: isTorrentClient ?? this.isTorrentClient,
    );
  }

  CreateApiClientRequest copyWithWrapped({
    Wrapped<String?>? name,
    Wrapped<String?>? type,
    Wrapped<String?>? baseUrl,
    Wrapped<String?>? apiKey,
    Wrapped<String?>? username,
    Wrapped<String?>? password,
    Wrapped<bool?>? isEnabled,
    Wrapped<DateTime?>? subscriptionExpiresAt,
    Wrapped<int?>? priority,
    Wrapped<int?>? maxConcurrentRequests,
    Wrapped<int?>? rateLimitPerMinute,
    Wrapped<bool?>? isTorrentClient,
  }) {
    return CreateApiClientRequest(
      name: (name != null ? name.value : this.name),
      type: (type != null ? type.value : this.type),
      baseUrl: (baseUrl != null ? baseUrl.value : this.baseUrl),
      apiKey: (apiKey != null ? apiKey.value : this.apiKey),
      username: (username != null ? username.value : this.username),
      password: (password != null ? password.value : this.password),
      isEnabled: (isEnabled != null ? isEnabled.value : this.isEnabled),
      subscriptionExpiresAt: (subscriptionExpiresAt != null ? subscriptionExpiresAt.value : this.subscriptionExpiresAt),
      priority: (priority != null ? priority.value : this.priority),
      maxConcurrentRequests: (maxConcurrentRequests != null ? maxConcurrentRequests.value : this.maxConcurrentRequests),
      rateLimitPerMinute: (rateLimitPerMinute != null ? rateLimitPerMinute.value : this.rateLimitPerMinute),
      isTorrentClient: (isTorrentClient != null ? isTorrentClient.value : this.isTorrentClient),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateApiClientRequest {
  const UpdateApiClientRequest({
    this.name,
    this.type,
    this.baseUrl,
    this.apiKey,
    this.username,
    this.password,
    this.isEnabled,
    this.subscriptionExpiresAt,
    this.priority,
    this.maxConcurrentRequests,
    this.rateLimitPerMinute,
    this.isTorrentClient,
  });

  factory UpdateApiClientRequest.fromJson(Map<String, dynamic> json) => _$UpdateApiClientRequestFromJson(json);

  static const toJsonFactory = _$UpdateApiClientRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateApiClientRequestToJson(this);

  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'type', includeIfNull: false)
  final String? type;
  @JsonKey(name: 'baseUrl', includeIfNull: false)
  final String? baseUrl;
  @JsonKey(name: 'apiKey', includeIfNull: false)
  final String? apiKey;
  @JsonKey(name: 'username', includeIfNull: false)
  final String? username;
  @JsonKey(name: 'password', includeIfNull: false)
  final String? password;
  @JsonKey(name: 'isEnabled', includeIfNull: false)
  final bool? isEnabled;
  @JsonKey(name: 'subscriptionExpiresAt', includeIfNull: false)
  final DateTime? subscriptionExpiresAt;
  @JsonKey(name: 'priority', includeIfNull: false)
  final int? priority;
  @JsonKey(name: 'maxConcurrentRequests', includeIfNull: false)
  final int? maxConcurrentRequests;
  @JsonKey(name: 'rateLimitPerMinute', includeIfNull: false)
  final int? rateLimitPerMinute;
  @JsonKey(name: 'isTorrentClient', includeIfNull: false)
  final bool? isTorrentClient;
  static const fromJsonFactory = _$UpdateApiClientRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateApiClientRequest &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.type, type) || const DeepCollectionEquality().equals(other.type, type)) &&
            (identical(other.baseUrl, baseUrl) || const DeepCollectionEquality().equals(other.baseUrl, baseUrl)) &&
            (identical(other.apiKey, apiKey) || const DeepCollectionEquality().equals(other.apiKey, apiKey)) &&
            (identical(other.username, username) || const DeepCollectionEquality().equals(other.username, username)) &&
            (identical(other.password, password) || const DeepCollectionEquality().equals(other.password, password)) &&
            (identical(other.isEnabled, isEnabled) ||
                const DeepCollectionEquality().equals(other.isEnabled, isEnabled)) &&
            (identical(other.subscriptionExpiresAt, subscriptionExpiresAt) ||
                const DeepCollectionEquality().equals(other.subscriptionExpiresAt, subscriptionExpiresAt)) &&
            (identical(other.priority, priority) || const DeepCollectionEquality().equals(other.priority, priority)) &&
            (identical(other.maxConcurrentRequests, maxConcurrentRequests) ||
                const DeepCollectionEquality().equals(other.maxConcurrentRequests, maxConcurrentRequests)) &&
            (identical(other.rateLimitPerMinute, rateLimitPerMinute) ||
                const DeepCollectionEquality().equals(other.rateLimitPerMinute, rateLimitPerMinute)) &&
            (identical(other.isTorrentClient, isTorrentClient) ||
                const DeepCollectionEquality().equals(other.isTorrentClient, isTorrentClient)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(type) ^
      const DeepCollectionEquality().hash(baseUrl) ^
      const DeepCollectionEquality().hash(apiKey) ^
      const DeepCollectionEquality().hash(username) ^
      const DeepCollectionEquality().hash(password) ^
      const DeepCollectionEquality().hash(isEnabled) ^
      const DeepCollectionEquality().hash(subscriptionExpiresAt) ^
      const DeepCollectionEquality().hash(priority) ^
      const DeepCollectionEquality().hash(maxConcurrentRequests) ^
      const DeepCollectionEquality().hash(rateLimitPerMinute) ^
      const DeepCollectionEquality().hash(isTorrentClient) ^
      runtimeType.hashCode;
}

extension $UpdateApiClientRequestExtension on UpdateApiClientRequest {
  UpdateApiClientRequest copyWith({
    String? name,
    String? type,
    String? baseUrl,
    String? apiKey,
    String? username,
    String? password,
    bool? isEnabled,
    DateTime? subscriptionExpiresAt,
    int? priority,
    int? maxConcurrentRequests,
    int? rateLimitPerMinute,
    bool? isTorrentClient,
  }) {
    return UpdateApiClientRequest(
      name: name ?? this.name,
      type: type ?? this.type,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      username: username ?? this.username,
      password: password ?? this.password,
      isEnabled: isEnabled ?? this.isEnabled,
      subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
      priority: priority ?? this.priority,
      maxConcurrentRequests: maxConcurrentRequests ?? this.maxConcurrentRequests,
      rateLimitPerMinute: rateLimitPerMinute ?? this.rateLimitPerMinute,
      isTorrentClient: isTorrentClient ?? this.isTorrentClient,
    );
  }

  UpdateApiClientRequest copyWithWrapped({
    Wrapped<String?>? name,
    Wrapped<String?>? type,
    Wrapped<String?>? baseUrl,
    Wrapped<String?>? apiKey,
    Wrapped<String?>? username,
    Wrapped<String?>? password,
    Wrapped<bool?>? isEnabled,
    Wrapped<DateTime?>? subscriptionExpiresAt,
    Wrapped<int?>? priority,
    Wrapped<int?>? maxConcurrentRequests,
    Wrapped<int?>? rateLimitPerMinute,
    Wrapped<bool?>? isTorrentClient,
  }) {
    return UpdateApiClientRequest(
      name: (name != null ? name.value : this.name),
      type: (type != null ? type.value : this.type),
      baseUrl: (baseUrl != null ? baseUrl.value : this.baseUrl),
      apiKey: (apiKey != null ? apiKey.value : this.apiKey),
      username: (username != null ? username.value : this.username),
      password: (password != null ? password.value : this.password),
      isEnabled: (isEnabled != null ? isEnabled.value : this.isEnabled),
      subscriptionExpiresAt: (subscriptionExpiresAt != null ? subscriptionExpiresAt.value : this.subscriptionExpiresAt),
      priority: (priority != null ? priority.value : this.priority),
      maxConcurrentRequests: (maxConcurrentRequests != null ? maxConcurrentRequests.value : this.maxConcurrentRequests),
      rateLimitPerMinute: (rateLimitPerMinute != null ? rateLimitPerMinute.value : this.rateLimitPerMinute),
      isTorrentClient: (isTorrentClient != null ? isTorrentClient.value : this.isTorrentClient),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PaginatedResponseOfCrawlLinkDto {
  const PaginatedResponseOfCrawlLinkDto({
    this.currentPage,
    this.totalPages,
    this.pageSize,
    this.totalCount,
    this.items,
  });

  factory PaginatedResponseOfCrawlLinkDto.fromJson(Map<String, dynamic> json) =>
      _$PaginatedResponseOfCrawlLinkDtoFromJson(json);

  static const toJsonFactory = _$PaginatedResponseOfCrawlLinkDtoToJson;
  Map<String, dynamic> toJson() => _$PaginatedResponseOfCrawlLinkDtoToJson(this);

  @JsonKey(name: 'currentPage', includeIfNull: false)
  final int? currentPage;
  @JsonKey(name: 'totalPages', includeIfNull: false)
  final int? totalPages;
  @JsonKey(name: 'pageSize', includeIfNull: false)
  final int? pageSize;
  @JsonKey(name: 'totalCount', includeIfNull: false)
  final int? totalCount;
  @JsonKey(name: 'items', includeIfNull: false, defaultValue: <CrawlLinkDto>[])
  final List<CrawlLinkDto>? items;
  static const fromJsonFactory = _$PaginatedResponseOfCrawlLinkDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PaginatedResponseOfCrawlLinkDto &&
            (identical(other.currentPage, currentPage) ||
                const DeepCollectionEquality().equals(other.currentPage, currentPage)) &&
            (identical(other.totalPages, totalPages) ||
                const DeepCollectionEquality().equals(other.totalPages, totalPages)) &&
            (identical(other.pageSize, pageSize) || const DeepCollectionEquality().equals(other.pageSize, pageSize)) &&
            (identical(other.totalCount, totalCount) ||
                const DeepCollectionEquality().equals(other.totalCount, totalCount)) &&
            (identical(other.items, items) || const DeepCollectionEquality().equals(other.items, items)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(currentPage) ^
      const DeepCollectionEquality().hash(totalPages) ^
      const DeepCollectionEquality().hash(pageSize) ^
      const DeepCollectionEquality().hash(totalCount) ^
      const DeepCollectionEquality().hash(items) ^
      runtimeType.hashCode;
}

extension $PaginatedResponseOfCrawlLinkDtoExtension on PaginatedResponseOfCrawlLinkDto {
  PaginatedResponseOfCrawlLinkDto copyWith({
    int? currentPage,
    int? totalPages,
    int? pageSize,
    int? totalCount,
    List<CrawlLinkDto>? items,
  }) {
    return PaginatedResponseOfCrawlLinkDto(
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      pageSize: pageSize ?? this.pageSize,
      totalCount: totalCount ?? this.totalCount,
      items: items ?? this.items,
    );
  }

  PaginatedResponseOfCrawlLinkDto copyWithWrapped({
    Wrapped<int?>? currentPage,
    Wrapped<int?>? totalPages,
    Wrapped<int?>? pageSize,
    Wrapped<int?>? totalCount,
    Wrapped<List<CrawlLinkDto>?>? items,
  }) {
    return PaginatedResponseOfCrawlLinkDto(
      currentPage: (currentPage != null ? currentPage.value : this.currentPage),
      totalPages: (totalPages != null ? totalPages.value : this.totalPages),
      pageSize: (pageSize != null ? pageSize.value : this.pageSize),
      totalCount: (totalCount != null ? totalCount.value : this.totalCount),
      items: (items != null ? items.value : this.items),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class CrawlLinkDto {
  const CrawlLinkDto({
    this.id,
    this.mediaId,
    this.name,
    this.secondName,
    this.provider,
    this.providerId,
    this.providerItemId,
    this.providerCategory,
    this.category,
    this.fullUrl,
    this.relativeUrl,
    this.thumbnailUrl,
    this.airedEpisodesCount,
    this.totalEpisodesCount,
    this.season,
    this.quality,
    this.version,
    this.language,
    this.productionYear,
    this.lastChecked,
    this.downloaded,
    this.hasError,
    this.createdBy,
    this.authorId,
    this.createdAt,
    this.origin,
    this.mediaServerType,
    this.isEnabled,
    this.disabledHosts,
  });

  factory CrawlLinkDto.fromJson(Map<String, dynamic> json) => _$CrawlLinkDtoFromJson(json);

  static const toJsonFactory = _$CrawlLinkDtoToJson;
  Map<String, dynamic> toJson() => _$CrawlLinkDtoToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'mediaId', includeIfNull: false)
  final String? mediaId;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'secondName', includeIfNull: false)
  final String? secondName;
  @JsonKey(name: 'provider', includeIfNull: false)
  final dynamic provider;
  @JsonKey(name: 'providerId', includeIfNull: false)
  final String? providerId;
  @JsonKey(name: 'providerItemId', includeIfNull: false)
  final String? providerItemId;
  @JsonKey(name: 'providerCategory', includeIfNull: false)
  final String? providerCategory;
  @JsonKey(
    name: 'category',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? category;
  @JsonKey(name: 'fullUrl', includeIfNull: false)
  final String? fullUrl;
  @JsonKey(name: 'relativeUrl', includeIfNull: false)
  final String? relativeUrl;
  @JsonKey(name: 'thumbnailUrl', includeIfNull: false)
  final String? thumbnailUrl;
  @JsonKey(name: 'airedEpisodesCount', includeIfNull: false)
  final int? airedEpisodesCount;
  @JsonKey(name: 'totalEpisodesCount', includeIfNull: false)
  final int? totalEpisodesCount;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'quality', includeIfNull: false)
  final String? quality;
  @JsonKey(name: 'version', includeIfNull: false)
  final String? version;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'productionYear', includeIfNull: false)
  final int? productionYear;
  @JsonKey(name: 'lastChecked', includeIfNull: false)
  final DateTime? lastChecked;
  @JsonKey(name: 'downloaded', includeIfNull: false)
  final bool? downloaded;
  @JsonKey(name: 'hasError', includeIfNull: false)
  final bool? hasError;
  @JsonKey(name: 'createdBy', includeIfNull: false)
  final String? createdBy;
  @JsonKey(name: 'authorId', includeIfNull: false)
  final String? authorId;
  @JsonKey(name: 'createdAt', includeIfNull: false)
  final DateTime? createdAt;
  @JsonKey(
    name: 'origin',
    includeIfNull: false,
    toJson: creationOriginNullableToJson,
    fromJson: creationOriginNullableFromJson,
  )
  final enums.CreationOrigin? origin;
  @JsonKey(
    name: 'mediaServerType',
    includeIfNull: false,
    toJson: mediaServerTypeNullableToJson,
    fromJson: mediaServerTypeNullableFromJson,
  )
  final enums.MediaServerType? mediaServerType;
  @JsonKey(name: 'isEnabled', includeIfNull: false)
  final bool? isEnabled;
  @JsonKey(name: 'disabledHosts', includeIfNull: false, defaultValue: <String>[])
  final List<String>? disabledHosts;
  static const fromJsonFactory = _$CrawlLinkDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is CrawlLinkDto &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.mediaId, mediaId) || const DeepCollectionEquality().equals(other.mediaId, mediaId)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.secondName, secondName) ||
                const DeepCollectionEquality().equals(other.secondName, secondName)) &&
            (identical(other.provider, provider) || const DeepCollectionEquality().equals(other.provider, provider)) &&
            (identical(other.providerId, providerId) ||
                const DeepCollectionEquality().equals(other.providerId, providerId)) &&
            (identical(other.providerItemId, providerItemId) ||
                const DeepCollectionEquality().equals(other.providerItemId, providerItemId)) &&
            (identical(other.providerCategory, providerCategory) ||
                const DeepCollectionEquality().equals(other.providerCategory, providerCategory)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.fullUrl, fullUrl) || const DeepCollectionEquality().equals(other.fullUrl, fullUrl)) &&
            (identical(other.relativeUrl, relativeUrl) ||
                const DeepCollectionEquality().equals(other.relativeUrl, relativeUrl)) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                const DeepCollectionEquality().equals(other.thumbnailUrl, thumbnailUrl)) &&
            (identical(other.airedEpisodesCount, airedEpisodesCount) ||
                const DeepCollectionEquality().equals(other.airedEpisodesCount, airedEpisodesCount)) &&
            (identical(other.totalEpisodesCount, totalEpisodesCount) ||
                const DeepCollectionEquality().equals(other.totalEpisodesCount, totalEpisodesCount)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.quality, quality) || const DeepCollectionEquality().equals(other.quality, quality)) &&
            (identical(other.version, version) || const DeepCollectionEquality().equals(other.version, version)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.productionYear, productionYear) ||
                const DeepCollectionEquality().equals(other.productionYear, productionYear)) &&
            (identical(other.lastChecked, lastChecked) ||
                const DeepCollectionEquality().equals(other.lastChecked, lastChecked)) &&
            (identical(other.downloaded, downloaded) ||
                const DeepCollectionEquality().equals(other.downloaded, downloaded)) &&
            (identical(other.hasError, hasError) || const DeepCollectionEquality().equals(other.hasError, hasError)) &&
            (identical(other.createdBy, createdBy) ||
                const DeepCollectionEquality().equals(other.createdBy, createdBy)) &&
            (identical(other.authorId, authorId) || const DeepCollectionEquality().equals(other.authorId, authorId)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(other.createdAt, createdAt)) &&
            (identical(other.origin, origin) || const DeepCollectionEquality().equals(other.origin, origin)) &&
            (identical(other.mediaServerType, mediaServerType) ||
                const DeepCollectionEquality().equals(other.mediaServerType, mediaServerType)) &&
            (identical(other.isEnabled, isEnabled) ||
                const DeepCollectionEquality().equals(other.isEnabled, isEnabled)) &&
            (identical(other.disabledHosts, disabledHosts) ||
                const DeepCollectionEquality().equals(other.disabledHosts, disabledHosts)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(mediaId) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(secondName) ^
      const DeepCollectionEquality().hash(provider) ^
      const DeepCollectionEquality().hash(providerId) ^
      const DeepCollectionEquality().hash(providerItemId) ^
      const DeepCollectionEquality().hash(providerCategory) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(fullUrl) ^
      const DeepCollectionEquality().hash(relativeUrl) ^
      const DeepCollectionEquality().hash(thumbnailUrl) ^
      const DeepCollectionEquality().hash(airedEpisodesCount) ^
      const DeepCollectionEquality().hash(totalEpisodesCount) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(quality) ^
      const DeepCollectionEquality().hash(version) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(productionYear) ^
      const DeepCollectionEquality().hash(lastChecked) ^
      const DeepCollectionEquality().hash(downloaded) ^
      const DeepCollectionEquality().hash(hasError) ^
      const DeepCollectionEquality().hash(createdBy) ^
      const DeepCollectionEquality().hash(authorId) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(origin) ^
      const DeepCollectionEquality().hash(mediaServerType) ^
      const DeepCollectionEquality().hash(isEnabled) ^
      const DeepCollectionEquality().hash(disabledHosts) ^
      runtimeType.hashCode;
}

extension $CrawlLinkDtoExtension on CrawlLinkDto {
  CrawlLinkDto copyWith({
    String? id,
    String? mediaId,
    String? name,
    String? secondName,
    dynamic provider,
    String? providerId,
    String? providerItemId,
    String? providerCategory,
    enums.MediaCategory? category,
    String? fullUrl,
    String? relativeUrl,
    String? thumbnailUrl,
    int? airedEpisodesCount,
    int? totalEpisodesCount,
    int? season,
    String? quality,
    String? version,
    String? language,
    int? productionYear,
    DateTime? lastChecked,
    bool? downloaded,
    bool? hasError,
    String? createdBy,
    String? authorId,
    DateTime? createdAt,
    enums.CreationOrigin? origin,
    enums.MediaServerType? mediaServerType,
    bool? isEnabled,
    List<String>? disabledHosts,
  }) {
    return CrawlLinkDto(
      id: id ?? this.id,
      mediaId: mediaId ?? this.mediaId,
      name: name ?? this.name,
      secondName: secondName ?? this.secondName,
      provider: provider ?? this.provider,
      providerId: providerId ?? this.providerId,
      providerItemId: providerItemId ?? this.providerItemId,
      providerCategory: providerCategory ?? this.providerCategory,
      category: category ?? this.category,
      fullUrl: fullUrl ?? this.fullUrl,
      relativeUrl: relativeUrl ?? this.relativeUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      airedEpisodesCount: airedEpisodesCount ?? this.airedEpisodesCount,
      totalEpisodesCount: totalEpisodesCount ?? this.totalEpisodesCount,
      season: season ?? this.season,
      quality: quality ?? this.quality,
      version: version ?? this.version,
      language: language ?? this.language,
      productionYear: productionYear ?? this.productionYear,
      lastChecked: lastChecked ?? this.lastChecked,
      downloaded: downloaded ?? this.downloaded,
      hasError: hasError ?? this.hasError,
      createdBy: createdBy ?? this.createdBy,
      authorId: authorId ?? this.authorId,
      createdAt: createdAt ?? this.createdAt,
      origin: origin ?? this.origin,
      mediaServerType: mediaServerType ?? this.mediaServerType,
      isEnabled: isEnabled ?? this.isEnabled,
      disabledHosts: disabledHosts ?? this.disabledHosts,
    );
  }

  CrawlLinkDto copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? mediaId,
    Wrapped<String?>? name,
    Wrapped<String?>? secondName,
    Wrapped<dynamic>? provider,
    Wrapped<String?>? providerId,
    Wrapped<String?>? providerItemId,
    Wrapped<String?>? providerCategory,
    Wrapped<enums.MediaCategory?>? category,
    Wrapped<String?>? fullUrl,
    Wrapped<String?>? relativeUrl,
    Wrapped<String?>? thumbnailUrl,
    Wrapped<int?>? airedEpisodesCount,
    Wrapped<int?>? totalEpisodesCount,
    Wrapped<int?>? season,
    Wrapped<String?>? quality,
    Wrapped<String?>? version,
    Wrapped<String?>? language,
    Wrapped<int?>? productionYear,
    Wrapped<DateTime?>? lastChecked,
    Wrapped<bool?>? downloaded,
    Wrapped<bool?>? hasError,
    Wrapped<String?>? createdBy,
    Wrapped<String?>? authorId,
    Wrapped<DateTime?>? createdAt,
    Wrapped<enums.CreationOrigin?>? origin,
    Wrapped<enums.MediaServerType?>? mediaServerType,
    Wrapped<bool?>? isEnabled,
    Wrapped<List<String>?>? disabledHosts,
  }) {
    return CrawlLinkDto(
      id: (id != null ? id.value : this.id),
      mediaId: (mediaId != null ? mediaId.value : this.mediaId),
      name: (name != null ? name.value : this.name),
      secondName: (secondName != null ? secondName.value : this.secondName),
      provider: (provider != null ? provider.value : this.provider),
      providerId: (providerId != null ? providerId.value : this.providerId),
      providerItemId: (providerItemId != null ? providerItemId.value : this.providerItemId),
      providerCategory: (providerCategory != null ? providerCategory.value : this.providerCategory),
      category: (category != null ? category.value : this.category),
      fullUrl: (fullUrl != null ? fullUrl.value : this.fullUrl),
      relativeUrl: (relativeUrl != null ? relativeUrl.value : this.relativeUrl),
      thumbnailUrl: (thumbnailUrl != null ? thumbnailUrl.value : this.thumbnailUrl),
      airedEpisodesCount: (airedEpisodesCount != null ? airedEpisodesCount.value : this.airedEpisodesCount),
      totalEpisodesCount: (totalEpisodesCount != null ? totalEpisodesCount.value : this.totalEpisodesCount),
      season: (season != null ? season.value : this.season),
      quality: (quality != null ? quality.value : this.quality),
      version: (version != null ? version.value : this.version),
      language: (language != null ? language.value : this.language),
      productionYear: (productionYear != null ? productionYear.value : this.productionYear),
      lastChecked: (lastChecked != null ? lastChecked.value : this.lastChecked),
      downloaded: (downloaded != null ? downloaded.value : this.downloaded),
      hasError: (hasError != null ? hasError.value : this.hasError),
      createdBy: (createdBy != null ? createdBy.value : this.createdBy),
      authorId: (authorId != null ? authorId.value : this.authorId),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      origin: (origin != null ? origin.value : this.origin),
      mediaServerType: (mediaServerType != null ? mediaServerType.value : this.mediaServerType),
      isEnabled: (isEnabled != null ? isEnabled.value : this.isEnabled),
      disabledHosts: (disabledHosts != null ? disabledHosts.value : this.disabledHosts),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ProviderDto {
  const ProviderDto({this.displayName, this.name, this.url, this.enabled, this.searchEnabled, this.isManuallyDisabled});

  factory ProviderDto.fromJson(Map<String, dynamic> json) => _$ProviderDtoFromJson(json);

  static const toJsonFactory = _$ProviderDtoToJson;
  Map<String, dynamic> toJson() => _$ProviderDtoToJson(this);

  @JsonKey(name: 'displayName', includeIfNull: false)
  final String? displayName;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'enabled', includeIfNull: false)
  final bool? enabled;
  @JsonKey(name: 'searchEnabled', includeIfNull: false)
  final bool? searchEnabled;
  @JsonKey(name: 'isManuallyDisabled', includeIfNull: false)
  final bool? isManuallyDisabled;
  static const fromJsonFactory = _$ProviderDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ProviderDto &&
            (identical(other.displayName, displayName) ||
                const DeepCollectionEquality().equals(other.displayName, displayName)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.enabled, enabled) || const DeepCollectionEquality().equals(other.enabled, enabled)) &&
            (identical(other.searchEnabled, searchEnabled) ||
                const DeepCollectionEquality().equals(other.searchEnabled, searchEnabled)) &&
            (identical(other.isManuallyDisabled, isManuallyDisabled) ||
                const DeepCollectionEquality().equals(other.isManuallyDisabled, isManuallyDisabled)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(displayName) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(enabled) ^
      const DeepCollectionEquality().hash(searchEnabled) ^
      const DeepCollectionEquality().hash(isManuallyDisabled) ^
      runtimeType.hashCode;
}

extension $ProviderDtoExtension on ProviderDto {
  ProviderDto copyWith({
    String? displayName,
    String? name,
    String? url,
    bool? enabled,
    bool? searchEnabled,
    bool? isManuallyDisabled,
  }) {
    return ProviderDto(
      displayName: displayName ?? this.displayName,
      name: name ?? this.name,
      url: url ?? this.url,
      enabled: enabled ?? this.enabled,
      searchEnabled: searchEnabled ?? this.searchEnabled,
      isManuallyDisabled: isManuallyDisabled ?? this.isManuallyDisabled,
    );
  }

  ProviderDto copyWithWrapped({
    Wrapped<String?>? displayName,
    Wrapped<String?>? name,
    Wrapped<String?>? url,
    Wrapped<bool?>? enabled,
    Wrapped<bool?>? searchEnabled,
    Wrapped<bool?>? isManuallyDisabled,
  }) {
    return ProviderDto(
      displayName: (displayName != null ? displayName.value : this.displayName),
      name: (name != null ? name.value : this.name),
      url: (url != null ? url.value : this.url),
      enabled: (enabled != null ? enabled.value : this.enabled),
      searchEnabled: (searchEnabled != null ? searchEnabled.value : this.searchEnabled),
      isManuallyDisabled: (isManuallyDisabled != null ? isManuallyDisabled.value : this.isManuallyDisabled),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ExtractMediaResponse {
  const ExtractMediaResponse({
    this.requiresSeasonSelection,
    this.availableSeasons,
    this.mediaTitle,
    this.joinsSeries,
    this.originalUrl,
    this.addToken,
    this.crawlLink,
    this.mediaExistsOnServer,
    this.requiresExistenceConfirmation,
    this.existingMedia,
  });

  factory ExtractMediaResponse.fromJson(Map<String, dynamic> json) => _$ExtractMediaResponseFromJson(json);

  static const toJsonFactory = _$ExtractMediaResponseToJson;
  Map<String, dynamic> toJson() => _$ExtractMediaResponseToJson(this);

  @JsonKey(name: 'requiresSeasonSelection', includeIfNull: false)
  final bool? requiresSeasonSelection;
  @JsonKey(name: 'availableSeasons', includeIfNull: false)
  final int? availableSeasons;
  @JsonKey(name: 'mediaTitle', includeIfNull: false)
  final String? mediaTitle;
  @JsonKey(name: 'joinsSeries', includeIfNull: false)
  final String? joinsSeries;
  @JsonKey(name: 'originalUrl', includeIfNull: false)
  final String? originalUrl;
  @JsonKey(name: 'addToken', includeIfNull: false)
  final String? addToken;
  @JsonKey(name: 'crawlLink', includeIfNull: false)
  final dynamic crawlLink;
  @JsonKey(name: 'mediaExistsOnServer', includeIfNull: false)
  final bool? mediaExistsOnServer;
  @JsonKey(name: 'requiresExistenceConfirmation', includeIfNull: false)
  final bool? requiresExistenceConfirmation;
  @JsonKey(name: 'existingMedia', includeIfNull: false)
  final dynamic existingMedia;
  static const fromJsonFactory = _$ExtractMediaResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ExtractMediaResponse &&
            (identical(other.requiresSeasonSelection, requiresSeasonSelection) ||
                const DeepCollectionEquality().equals(other.requiresSeasonSelection, requiresSeasonSelection)) &&
            (identical(other.availableSeasons, availableSeasons) ||
                const DeepCollectionEquality().equals(other.availableSeasons, availableSeasons)) &&
            (identical(other.mediaTitle, mediaTitle) ||
                const DeepCollectionEquality().equals(other.mediaTitle, mediaTitle)) &&
            (identical(other.joinsSeries, joinsSeries) ||
                const DeepCollectionEquality().equals(other.joinsSeries, joinsSeries)) &&
            (identical(other.originalUrl, originalUrl) ||
                const DeepCollectionEquality().equals(other.originalUrl, originalUrl)) &&
            (identical(other.addToken, addToken) || const DeepCollectionEquality().equals(other.addToken, addToken)) &&
            (identical(other.crawlLink, crawlLink) ||
                const DeepCollectionEquality().equals(other.crawlLink, crawlLink)) &&
            (identical(other.mediaExistsOnServer, mediaExistsOnServer) ||
                const DeepCollectionEquality().equals(other.mediaExistsOnServer, mediaExistsOnServer)) &&
            (identical(other.requiresExistenceConfirmation, requiresExistenceConfirmation) ||
                const DeepCollectionEquality().equals(
                  other.requiresExistenceConfirmation,
                  requiresExistenceConfirmation,
                )) &&
            (identical(other.existingMedia, existingMedia) ||
                const DeepCollectionEquality().equals(other.existingMedia, existingMedia)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(requiresSeasonSelection) ^
      const DeepCollectionEquality().hash(availableSeasons) ^
      const DeepCollectionEquality().hash(mediaTitle) ^
      const DeepCollectionEquality().hash(joinsSeries) ^
      const DeepCollectionEquality().hash(originalUrl) ^
      const DeepCollectionEquality().hash(addToken) ^
      const DeepCollectionEquality().hash(crawlLink) ^
      const DeepCollectionEquality().hash(mediaExistsOnServer) ^
      const DeepCollectionEquality().hash(requiresExistenceConfirmation) ^
      const DeepCollectionEquality().hash(existingMedia) ^
      runtimeType.hashCode;
}

extension $ExtractMediaResponseExtension on ExtractMediaResponse {
  ExtractMediaResponse copyWith({
    bool? requiresSeasonSelection,
    int? availableSeasons,
    String? mediaTitle,
    String? joinsSeries,
    String? originalUrl,
    String? addToken,
    dynamic crawlLink,
    bool? mediaExistsOnServer,
    bool? requiresExistenceConfirmation,
    dynamic existingMedia,
  }) {
    return ExtractMediaResponse(
      requiresSeasonSelection: requiresSeasonSelection ?? this.requiresSeasonSelection,
      availableSeasons: availableSeasons ?? this.availableSeasons,
      mediaTitle: mediaTitle ?? this.mediaTitle,
      joinsSeries: joinsSeries ?? this.joinsSeries,
      originalUrl: originalUrl ?? this.originalUrl,
      addToken: addToken ?? this.addToken,
      crawlLink: crawlLink ?? this.crawlLink,
      mediaExistsOnServer: mediaExistsOnServer ?? this.mediaExistsOnServer,
      requiresExistenceConfirmation: requiresExistenceConfirmation ?? this.requiresExistenceConfirmation,
      existingMedia: existingMedia ?? this.existingMedia,
    );
  }

  ExtractMediaResponse copyWithWrapped({
    Wrapped<bool?>? requiresSeasonSelection,
    Wrapped<int?>? availableSeasons,
    Wrapped<String?>? mediaTitle,
    Wrapped<String?>? joinsSeries,
    Wrapped<String?>? originalUrl,
    Wrapped<String?>? addToken,
    Wrapped<dynamic>? crawlLink,
    Wrapped<bool?>? mediaExistsOnServer,
    Wrapped<bool?>? requiresExistenceConfirmation,
    Wrapped<dynamic>? existingMedia,
  }) {
    return ExtractMediaResponse(
      requiresSeasonSelection: (requiresSeasonSelection != null
          ? requiresSeasonSelection.value
          : this.requiresSeasonSelection),
      availableSeasons: (availableSeasons != null ? availableSeasons.value : this.availableSeasons),
      mediaTitle: (mediaTitle != null ? mediaTitle.value : this.mediaTitle),
      joinsSeries: (joinsSeries != null ? joinsSeries.value : this.joinsSeries),
      originalUrl: (originalUrl != null ? originalUrl.value : this.originalUrl),
      addToken: (addToken != null ? addToken.value : this.addToken),
      crawlLink: (crawlLink != null ? crawlLink.value : this.crawlLink),
      mediaExistsOnServer: (mediaExistsOnServer != null ? mediaExistsOnServer.value : this.mediaExistsOnServer),
      requiresExistenceConfirmation: (requiresExistenceConfirmation != null
          ? requiresExistenceConfirmation.value
          : this.requiresExistenceConfirmation),
      existingMedia: (existingMedia != null ? existingMedia.value : this.existingMedia),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class MediaSearchResultDto {
  const MediaSearchResultDto({
    this.id,
    this.title,
    this.originalTitle,
    this.productionYear,
    this.isShow,
    this.mediaUrl,
  });

  factory MediaSearchResultDto.fromJson(Map<String, dynamic> json) => _$MediaSearchResultDtoFromJson(json);

  static const toJsonFactory = _$MediaSearchResultDtoToJson;
  Map<String, dynamic> toJson() => _$MediaSearchResultDtoToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'originalTitle', includeIfNull: false)
  final String? originalTitle;
  @JsonKey(name: 'productionYear', includeIfNull: false)
  final int? productionYear;
  @JsonKey(name: 'isShow', includeIfNull: false)
  final bool? isShow;
  @JsonKey(name: 'mediaUrl', includeIfNull: false)
  final String? mediaUrl;
  static const fromJsonFactory = _$MediaSearchResultDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MediaSearchResultDto &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.originalTitle, originalTitle) ||
                const DeepCollectionEquality().equals(other.originalTitle, originalTitle)) &&
            (identical(other.productionYear, productionYear) ||
                const DeepCollectionEquality().equals(other.productionYear, productionYear)) &&
            (identical(other.isShow, isShow) || const DeepCollectionEquality().equals(other.isShow, isShow)) &&
            (identical(other.mediaUrl, mediaUrl) || const DeepCollectionEquality().equals(other.mediaUrl, mediaUrl)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(originalTitle) ^
      const DeepCollectionEquality().hash(productionYear) ^
      const DeepCollectionEquality().hash(isShow) ^
      const DeepCollectionEquality().hash(mediaUrl) ^
      runtimeType.hashCode;
}

extension $MediaSearchResultDtoExtension on MediaSearchResultDto {
  MediaSearchResultDto copyWith({
    String? id,
    String? title,
    String? originalTitle,
    int? productionYear,
    bool? isShow,
    String? mediaUrl,
  }) {
    return MediaSearchResultDto(
      id: id ?? this.id,
      title: title ?? this.title,
      originalTitle: originalTitle ?? this.originalTitle,
      productionYear: productionYear ?? this.productionYear,
      isShow: isShow ?? this.isShow,
      mediaUrl: mediaUrl ?? this.mediaUrl,
    );
  }

  MediaSearchResultDto copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? title,
    Wrapped<String?>? originalTitle,
    Wrapped<int?>? productionYear,
    Wrapped<bool?>? isShow,
    Wrapped<String?>? mediaUrl,
  }) {
    return MediaSearchResultDto(
      id: (id != null ? id.value : this.id),
      title: (title != null ? title.value : this.title),
      originalTitle: (originalTitle != null ? originalTitle.value : this.originalTitle),
      productionYear: (productionYear != null ? productionYear.value : this.productionYear),
      isShow: (isShow != null ? isShow.value : this.isShow),
      mediaUrl: (mediaUrl != null ? mediaUrl.value : this.mediaUrl),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ExtractMediaRequest {
  const ExtractMediaRequest({this.url, this.releaseRef, this.userName, this.userId, this.mediaCategory});

  factory ExtractMediaRequest.fromJson(Map<String, dynamic> json) => _$ExtractMediaRequestFromJson(json);

  static const toJsonFactory = _$ExtractMediaRequestToJson;
  Map<String, dynamic> toJson() => _$ExtractMediaRequestToJson(this);

  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'releaseRef', includeIfNull: false)
  final String? releaseRef;
  @JsonKey(name: 'userName', includeIfNull: false)
  final String? userName;
  @JsonKey(name: 'userId', includeIfNull: false)
  final String? userId;
  @JsonKey(
    name: 'mediaCategory',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? mediaCategory;
  static const fromJsonFactory = _$ExtractMediaRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ExtractMediaRequest &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.releaseRef, releaseRef) ||
                const DeepCollectionEquality().equals(other.releaseRef, releaseRef)) &&
            (identical(other.userName, userName) || const DeepCollectionEquality().equals(other.userName, userName)) &&
            (identical(other.userId, userId) || const DeepCollectionEquality().equals(other.userId, userId)) &&
            (identical(other.mediaCategory, mediaCategory) ||
                const DeepCollectionEquality().equals(other.mediaCategory, mediaCategory)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(releaseRef) ^
      const DeepCollectionEquality().hash(userName) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(mediaCategory) ^
      runtimeType.hashCode;
}

extension $ExtractMediaRequestExtension on ExtractMediaRequest {
  ExtractMediaRequest copyWith({
    String? url,
    String? releaseRef,
    String? userName,
    String? userId,
    enums.MediaCategory? mediaCategory,
  }) {
    return ExtractMediaRequest(
      url: url ?? this.url,
      releaseRef: releaseRef ?? this.releaseRef,
      userName: userName ?? this.userName,
      userId: userId ?? this.userId,
      mediaCategory: mediaCategory ?? this.mediaCategory,
    );
  }

  ExtractMediaRequest copyWithWrapped({
    Wrapped<String?>? url,
    Wrapped<String?>? releaseRef,
    Wrapped<String?>? userName,
    Wrapped<String?>? userId,
    Wrapped<enums.MediaCategory?>? mediaCategory,
  }) {
    return ExtractMediaRequest(
      url: (url != null ? url.value : this.url),
      releaseRef: (releaseRef != null ? releaseRef.value : this.releaseRef),
      userName: (userName != null ? userName.value : this.userName),
      userId: (userId != null ? userId.value : this.userId),
      mediaCategory: (mediaCategory != null ? mediaCategory.value : this.mediaCategory),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SelectSeasonRequest {
  const SelectSeasonRequest({this.url, this.releaseRef, this.season, this.userName, this.userId, this.mediaCategory});

  factory SelectSeasonRequest.fromJson(Map<String, dynamic> json) => _$SelectSeasonRequestFromJson(json);

  static const toJsonFactory = _$SelectSeasonRequestToJson;
  Map<String, dynamic> toJson() => _$SelectSeasonRequestToJson(this);

  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'releaseRef', includeIfNull: false)
  final String? releaseRef;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'userName', includeIfNull: false)
  final String? userName;
  @JsonKey(name: 'userId', includeIfNull: false)
  final String? userId;
  @JsonKey(
    name: 'mediaCategory',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? mediaCategory;
  static const fromJsonFactory = _$SelectSeasonRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SelectSeasonRequest &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.releaseRef, releaseRef) ||
                const DeepCollectionEquality().equals(other.releaseRef, releaseRef)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.userName, userName) || const DeepCollectionEquality().equals(other.userName, userName)) &&
            (identical(other.userId, userId) || const DeepCollectionEquality().equals(other.userId, userId)) &&
            (identical(other.mediaCategory, mediaCategory) ||
                const DeepCollectionEquality().equals(other.mediaCategory, mediaCategory)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(releaseRef) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(userName) ^
      const DeepCollectionEquality().hash(userId) ^
      const DeepCollectionEquality().hash(mediaCategory) ^
      runtimeType.hashCode;
}

extension $SelectSeasonRequestExtension on SelectSeasonRequest {
  SelectSeasonRequest copyWith({
    String? url,
    String? releaseRef,
    int? season,
    String? userName,
    String? userId,
    enums.MediaCategory? mediaCategory,
  }) {
    return SelectSeasonRequest(
      url: url ?? this.url,
      releaseRef: releaseRef ?? this.releaseRef,
      season: season ?? this.season,
      userName: userName ?? this.userName,
      userId: userId ?? this.userId,
      mediaCategory: mediaCategory ?? this.mediaCategory,
    );
  }

  SelectSeasonRequest copyWithWrapped({
    Wrapped<String?>? url,
    Wrapped<String?>? releaseRef,
    Wrapped<int?>? season,
    Wrapped<String?>? userName,
    Wrapped<String?>? userId,
    Wrapped<enums.MediaCategory?>? mediaCategory,
  }) {
    return SelectSeasonRequest(
      url: (url != null ? url.value : this.url),
      releaseRef: (releaseRef != null ? releaseRef.value : this.releaseRef),
      season: (season != null ? season.value : this.season),
      userName: (userName != null ? userName.value : this.userName),
      userId: (userId != null ? userId.value : this.userId),
      mediaCategory: (mediaCategory != null ? mediaCategory.value : this.mediaCategory),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ExtractMediaConfirmationRequest {
  const ExtractMediaConfirmationRequest({this.addToken, this.mediaTitle, this.posterUrl});

  factory ExtractMediaConfirmationRequest.fromJson(Map<String, dynamic> json) =>
      _$ExtractMediaConfirmationRequestFromJson(json);

  static const toJsonFactory = _$ExtractMediaConfirmationRequestToJson;
  Map<String, dynamic> toJson() => _$ExtractMediaConfirmationRequestToJson(this);

  @JsonKey(name: 'addToken', includeIfNull: false)
  final String? addToken;
  @JsonKey(name: 'mediaTitle', includeIfNull: false)
  final String? mediaTitle;
  @JsonKey(name: 'posterUrl', includeIfNull: false)
  final String? posterUrl;
  static const fromJsonFactory = _$ExtractMediaConfirmationRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ExtractMediaConfirmationRequest &&
            (identical(other.addToken, addToken) || const DeepCollectionEquality().equals(other.addToken, addToken)) &&
            (identical(other.mediaTitle, mediaTitle) ||
                const DeepCollectionEquality().equals(other.mediaTitle, mediaTitle)) &&
            (identical(other.posterUrl, posterUrl) ||
                const DeepCollectionEquality().equals(other.posterUrl, posterUrl)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(addToken) ^
      const DeepCollectionEquality().hash(mediaTitle) ^
      const DeepCollectionEquality().hash(posterUrl) ^
      runtimeType.hashCode;
}

extension $ExtractMediaConfirmationRequestExtension on ExtractMediaConfirmationRequest {
  ExtractMediaConfirmationRequest copyWith({String? addToken, String? mediaTitle, String? posterUrl}) {
    return ExtractMediaConfirmationRequest(
      addToken: addToken ?? this.addToken,
      mediaTitle: mediaTitle ?? this.mediaTitle,
      posterUrl: posterUrl ?? this.posterUrl,
    );
  }

  ExtractMediaConfirmationRequest copyWithWrapped({
    Wrapped<String?>? addToken,
    Wrapped<String?>? mediaTitle,
    Wrapped<String?>? posterUrl,
  }) {
    return ExtractMediaConfirmationRequest(
      addToken: (addToken != null ? addToken.value : this.addToken),
      mediaTitle: (mediaTitle != null ? mediaTitle.value : this.mediaTitle),
      posterUrl: (posterUrl != null ? posterUrl.value : this.posterUrl),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class RenameLinkResult {
  const RenameLinkResult({this.isSuccess, this.error, this.oldName, this.newName});

  factory RenameLinkResult.fromJson(Map<String, dynamic> json) => _$RenameLinkResultFromJson(json);

  static const toJsonFactory = _$RenameLinkResultToJson;
  Map<String, dynamic> toJson() => _$RenameLinkResultToJson(this);

  @JsonKey(name: 'isSuccess', includeIfNull: false)
  final bool? isSuccess;
  @JsonKey(name: 'error', includeIfNull: false)
  final String? error;
  @JsonKey(name: 'oldName', includeIfNull: false)
  final String? oldName;
  @JsonKey(name: 'newName', includeIfNull: false)
  final String? newName;
  static const fromJsonFactory = _$RenameLinkResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is RenameLinkResult &&
            (identical(other.isSuccess, isSuccess) ||
                const DeepCollectionEquality().equals(other.isSuccess, isSuccess)) &&
            (identical(other.error, error) || const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.oldName, oldName) || const DeepCollectionEquality().equals(other.oldName, oldName)) &&
            (identical(other.newName, newName) || const DeepCollectionEquality().equals(other.newName, newName)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(isSuccess) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(oldName) ^
      const DeepCollectionEquality().hash(newName) ^
      runtimeType.hashCode;
}

extension $RenameLinkResultExtension on RenameLinkResult {
  RenameLinkResult copyWith({bool? isSuccess, String? error, String? oldName, String? newName}) {
    return RenameLinkResult(
      isSuccess: isSuccess ?? this.isSuccess,
      error: error ?? this.error,
      oldName: oldName ?? this.oldName,
      newName: newName ?? this.newName,
    );
  }

  RenameLinkResult copyWithWrapped({
    Wrapped<bool?>? isSuccess,
    Wrapped<String?>? error,
    Wrapped<String?>? oldName,
    Wrapped<String?>? newName,
  }) {
    return RenameLinkResult(
      isSuccess: (isSuccess != null ? isSuccess.value : this.isSuccess),
      error: (error != null ? error.value : this.error),
      oldName: (oldName != null ? oldName.value : this.oldName),
      newName: (newName != null ? newName.value : this.newName),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class RenameCrawlLinkRequest {
  const RenameCrawlLinkRequest({this.newName});

  factory RenameCrawlLinkRequest.fromJson(Map<String, dynamic> json) => _$RenameCrawlLinkRequestFromJson(json);

  static const toJsonFactory = _$RenameCrawlLinkRequestToJson;
  Map<String, dynamic> toJson() => _$RenameCrawlLinkRequestToJson(this);

  @JsonKey(name: 'newName', includeIfNull: false)
  final String? newName;
  static const fromJsonFactory = _$RenameCrawlLinkRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is RenameCrawlLinkRequest &&
            (identical(other.newName, newName) || const DeepCollectionEquality().equals(other.newName, newName)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode => const DeepCollectionEquality().hash(newName) ^ runtimeType.hashCode;
}

extension $RenameCrawlLinkRequestExtension on RenameCrawlLinkRequest {
  RenameCrawlLinkRequest copyWith({String? newName}) {
    return RenameCrawlLinkRequest(newName: newName ?? this.newName);
  }

  RenameCrawlLinkRequest copyWithWrapped({Wrapped<String?>? newName}) {
    return RenameCrawlLinkRequest(newName: (newName != null ? newName.value : this.newName));
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateCrawlLinkRequest {
  const UpdateCrawlLinkRequest({
    this.name,
    this.secondName,
    this.url,
    this.providerCategory,
    this.category,
    this.thumbnailUrl,
    this.airedEpisodesCount,
    this.totalEpisodesCount,
    this.season,
    this.quality,
    this.version,
    this.productionYear,
    this.lastChecked,
    this.clearLastChecked,
    this.downloaded,
    this.hasError,
    this.isEnabled,
    this.disabledHosts,
  });

  factory UpdateCrawlLinkRequest.fromJson(Map<String, dynamic> json) => _$UpdateCrawlLinkRequestFromJson(json);

  static const toJsonFactory = _$UpdateCrawlLinkRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateCrawlLinkRequestToJson(this);

  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'secondName', includeIfNull: false)
  final String? secondName;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'providerCategory', includeIfNull: false)
  final String? providerCategory;
  @JsonKey(name: 'category', includeIfNull: false)
  final dynamic category;
  @JsonKey(name: 'thumbnailUrl', includeIfNull: false)
  final String? thumbnailUrl;
  @JsonKey(name: 'airedEpisodesCount', includeIfNull: false)
  final int? airedEpisodesCount;
  @JsonKey(name: 'totalEpisodesCount', includeIfNull: false)
  final int? totalEpisodesCount;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'quality', includeIfNull: false)
  final String? quality;
  @JsonKey(name: 'version', includeIfNull: false)
  final String? version;
  @JsonKey(name: 'productionYear', includeIfNull: false)
  final int? productionYear;
  @JsonKey(name: 'lastChecked', includeIfNull: false)
  final DateTime? lastChecked;
  @JsonKey(name: 'clearLastChecked', includeIfNull: false)
  final bool? clearLastChecked;
  @JsonKey(name: 'downloaded', includeIfNull: false)
  final bool? downloaded;
  @JsonKey(name: 'hasError', includeIfNull: false)
  final bool? hasError;
  @JsonKey(name: 'isEnabled', includeIfNull: false)
  final bool? isEnabled;
  @JsonKey(name: 'disabledHosts', includeIfNull: false, defaultValue: <String>[])
  final List<String>? disabledHosts;
  static const fromJsonFactory = _$UpdateCrawlLinkRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateCrawlLinkRequest &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.secondName, secondName) ||
                const DeepCollectionEquality().equals(other.secondName, secondName)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.providerCategory, providerCategory) ||
                const DeepCollectionEquality().equals(other.providerCategory, providerCategory)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                const DeepCollectionEquality().equals(other.thumbnailUrl, thumbnailUrl)) &&
            (identical(other.airedEpisodesCount, airedEpisodesCount) ||
                const DeepCollectionEquality().equals(other.airedEpisodesCount, airedEpisodesCount)) &&
            (identical(other.totalEpisodesCount, totalEpisodesCount) ||
                const DeepCollectionEquality().equals(other.totalEpisodesCount, totalEpisodesCount)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.quality, quality) || const DeepCollectionEquality().equals(other.quality, quality)) &&
            (identical(other.version, version) || const DeepCollectionEquality().equals(other.version, version)) &&
            (identical(other.productionYear, productionYear) ||
                const DeepCollectionEquality().equals(other.productionYear, productionYear)) &&
            (identical(other.lastChecked, lastChecked) ||
                const DeepCollectionEquality().equals(other.lastChecked, lastChecked)) &&
            (identical(other.clearLastChecked, clearLastChecked) ||
                const DeepCollectionEquality().equals(other.clearLastChecked, clearLastChecked)) &&
            (identical(other.downloaded, downloaded) ||
                const DeepCollectionEquality().equals(other.downloaded, downloaded)) &&
            (identical(other.hasError, hasError) || const DeepCollectionEquality().equals(other.hasError, hasError)) &&
            (identical(other.isEnabled, isEnabled) ||
                const DeepCollectionEquality().equals(other.isEnabled, isEnabled)) &&
            (identical(other.disabledHosts, disabledHosts) ||
                const DeepCollectionEquality().equals(other.disabledHosts, disabledHosts)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(secondName) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(providerCategory) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(thumbnailUrl) ^
      const DeepCollectionEquality().hash(airedEpisodesCount) ^
      const DeepCollectionEquality().hash(totalEpisodesCount) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(quality) ^
      const DeepCollectionEquality().hash(version) ^
      const DeepCollectionEquality().hash(productionYear) ^
      const DeepCollectionEquality().hash(lastChecked) ^
      const DeepCollectionEquality().hash(clearLastChecked) ^
      const DeepCollectionEquality().hash(downloaded) ^
      const DeepCollectionEquality().hash(hasError) ^
      const DeepCollectionEquality().hash(isEnabled) ^
      const DeepCollectionEquality().hash(disabledHosts) ^
      runtimeType.hashCode;
}

extension $UpdateCrawlLinkRequestExtension on UpdateCrawlLinkRequest {
  UpdateCrawlLinkRequest copyWith({
    String? name,
    String? secondName,
    String? url,
    String? providerCategory,
    dynamic category,
    String? thumbnailUrl,
    int? airedEpisodesCount,
    int? totalEpisodesCount,
    int? season,
    String? quality,
    String? version,
    int? productionYear,
    DateTime? lastChecked,
    bool? clearLastChecked,
    bool? downloaded,
    bool? hasError,
    bool? isEnabled,
    List<String>? disabledHosts,
  }) {
    return UpdateCrawlLinkRequest(
      name: name ?? this.name,
      secondName: secondName ?? this.secondName,
      url: url ?? this.url,
      providerCategory: providerCategory ?? this.providerCategory,
      category: category ?? this.category,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      airedEpisodesCount: airedEpisodesCount ?? this.airedEpisodesCount,
      totalEpisodesCount: totalEpisodesCount ?? this.totalEpisodesCount,
      season: season ?? this.season,
      quality: quality ?? this.quality,
      version: version ?? this.version,
      productionYear: productionYear ?? this.productionYear,
      lastChecked: lastChecked ?? this.lastChecked,
      clearLastChecked: clearLastChecked ?? this.clearLastChecked,
      downloaded: downloaded ?? this.downloaded,
      hasError: hasError ?? this.hasError,
      isEnabled: isEnabled ?? this.isEnabled,
      disabledHosts: disabledHosts ?? this.disabledHosts,
    );
  }

  UpdateCrawlLinkRequest copyWithWrapped({
    Wrapped<String?>? name,
    Wrapped<String?>? secondName,
    Wrapped<String?>? url,
    Wrapped<String?>? providerCategory,
    Wrapped<dynamic>? category,
    Wrapped<String?>? thumbnailUrl,
    Wrapped<int?>? airedEpisodesCount,
    Wrapped<int?>? totalEpisodesCount,
    Wrapped<int?>? season,
    Wrapped<String?>? quality,
    Wrapped<String?>? version,
    Wrapped<int?>? productionYear,
    Wrapped<DateTime?>? lastChecked,
    Wrapped<bool?>? clearLastChecked,
    Wrapped<bool?>? downloaded,
    Wrapped<bool?>? hasError,
    Wrapped<bool?>? isEnabled,
    Wrapped<List<String>?>? disabledHosts,
  }) {
    return UpdateCrawlLinkRequest(
      name: (name != null ? name.value : this.name),
      secondName: (secondName != null ? secondName.value : this.secondName),
      url: (url != null ? url.value : this.url),
      providerCategory: (providerCategory != null ? providerCategory.value : this.providerCategory),
      category: (category != null ? category.value : this.category),
      thumbnailUrl: (thumbnailUrl != null ? thumbnailUrl.value : this.thumbnailUrl),
      airedEpisodesCount: (airedEpisodesCount != null ? airedEpisodesCount.value : this.airedEpisodesCount),
      totalEpisodesCount: (totalEpisodesCount != null ? totalEpisodesCount.value : this.totalEpisodesCount),
      season: (season != null ? season.value : this.season),
      quality: (quality != null ? quality.value : this.quality),
      version: (version != null ? version.value : this.version),
      productionYear: (productionYear != null ? productionYear.value : this.productionYear),
      lastChecked: (lastChecked != null ? lastChecked.value : this.lastChecked),
      clearLastChecked: (clearLastChecked != null ? clearLastChecked.value : this.clearLastChecked),
      downloaded: (downloaded != null ? downloaded.value : this.downloaded),
      hasError: (hasError != null ? hasError.value : this.hasError),
      isEnabled: (isEnabled != null ? isEnabled.value : this.isEnabled),
      disabledHosts: (disabledHosts != null ? disabledHosts.value : this.disabledHosts),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateDisabledHostsRequest {
  const UpdateDisabledHostsRequest({this.hosts});

  factory UpdateDisabledHostsRequest.fromJson(Map<String, dynamic> json) => _$UpdateDisabledHostsRequestFromJson(json);

  static const toJsonFactory = _$UpdateDisabledHostsRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateDisabledHostsRequestToJson(this);

  @JsonKey(name: 'hosts', includeIfNull: false, defaultValue: <String>[])
  final List<String>? hosts;
  static const fromJsonFactory = _$UpdateDisabledHostsRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateDisabledHostsRequest &&
            (identical(other.hosts, hosts) || const DeepCollectionEquality().equals(other.hosts, hosts)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode => const DeepCollectionEquality().hash(hosts) ^ runtimeType.hashCode;
}

extension $UpdateDisabledHostsRequestExtension on UpdateDisabledHostsRequest {
  UpdateDisabledHostsRequest copyWith({List<String>? hosts}) {
    return UpdateDisabledHostsRequest(hosts: hosts ?? this.hosts);
  }

  UpdateDisabledHostsRequest copyWithWrapped({Wrapped<List<String>?>? hosts}) {
    return UpdateDisabledHostsRequest(hosts: (hosts != null ? hosts.value : this.hosts));
  }
}

@JsonSerializable(explicitToJson: true)
class DownloadDto {
  const DownloadDto({
    this.name,
    this.fileName,
    this.url,
    this.destinationFolder,
    this.isRunning,
    this.isCancelled,
    this.isCompleted,
    this.isDeadLink,
    this.episodeIndex,
    this.progress,
    this.speed,
    this.speedUnit,
    this.averageSpeed,
    this.averageSpeedUnit,
    this.sizeReceived,
    this.sizeUnit,
    this.totalSize,
    this.totalSizeUnit,
    this.estimatedTime,
    this.estimatedTimeUnit,
  });

  factory DownloadDto.fromJson(Map<String, dynamic> json) => _$DownloadDtoFromJson(json);

  static const toJsonFactory = _$DownloadDtoToJson;
  Map<String, dynamic> toJson() => _$DownloadDtoToJson(this);

  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'fileName', includeIfNull: false)
  final String? fileName;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'destinationFolder', includeIfNull: false)
  final String? destinationFolder;
  @JsonKey(name: 'isRunning', includeIfNull: false)
  final bool? isRunning;
  @JsonKey(name: 'isCancelled', includeIfNull: false)
  final bool? isCancelled;
  @JsonKey(name: 'isCompleted', includeIfNull: false)
  final bool? isCompleted;
  @JsonKey(name: 'isDeadLink', includeIfNull: false)
  final bool? isDeadLink;
  @JsonKey(name: 'episodeIndex', includeIfNull: false)
  final int? episodeIndex;
  @JsonKey(name: 'progress', includeIfNull: false)
  final double? progress;
  @JsonKey(name: 'speed', includeIfNull: false)
  final double? speed;
  @JsonKey(name: 'speedUnit', includeIfNull: false)
  final String? speedUnit;
  @JsonKey(name: 'averageSpeed', includeIfNull: false)
  final double? averageSpeed;
  @JsonKey(name: 'averageSpeedUnit', includeIfNull: false)
  final String? averageSpeedUnit;
  @JsonKey(name: 'sizeReceived', includeIfNull: false)
  final double? sizeReceived;
  @JsonKey(name: 'sizeUnit', includeIfNull: false)
  final String? sizeUnit;
  @JsonKey(name: 'totalSize', includeIfNull: false)
  final double? totalSize;
  @JsonKey(name: 'totalSizeUnit', includeIfNull: false)
  final String? totalSizeUnit;
  @JsonKey(name: 'estimatedTime', includeIfNull: false)
  final int? estimatedTime;
  @JsonKey(name: 'estimatedTimeUnit', includeIfNull: false)
  final String? estimatedTimeUnit;
  static const fromJsonFactory = _$DownloadDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DownloadDto &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.fileName, fileName) || const DeepCollectionEquality().equals(other.fileName, fileName)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.destinationFolder, destinationFolder) ||
                const DeepCollectionEquality().equals(other.destinationFolder, destinationFolder)) &&
            (identical(other.isRunning, isRunning) ||
                const DeepCollectionEquality().equals(other.isRunning, isRunning)) &&
            (identical(other.isCancelled, isCancelled) ||
                const DeepCollectionEquality().equals(other.isCancelled, isCancelled)) &&
            (identical(other.isCompleted, isCompleted) ||
                const DeepCollectionEquality().equals(other.isCompleted, isCompleted)) &&
            (identical(other.isDeadLink, isDeadLink) ||
                const DeepCollectionEquality().equals(other.isDeadLink, isDeadLink)) &&
            (identical(other.episodeIndex, episodeIndex) ||
                const DeepCollectionEquality().equals(other.episodeIndex, episodeIndex)) &&
            (identical(other.progress, progress) || const DeepCollectionEquality().equals(other.progress, progress)) &&
            (identical(other.speed, speed) || const DeepCollectionEquality().equals(other.speed, speed)) &&
            (identical(other.speedUnit, speedUnit) ||
                const DeepCollectionEquality().equals(other.speedUnit, speedUnit)) &&
            (identical(other.averageSpeed, averageSpeed) ||
                const DeepCollectionEquality().equals(other.averageSpeed, averageSpeed)) &&
            (identical(other.averageSpeedUnit, averageSpeedUnit) ||
                const DeepCollectionEquality().equals(other.averageSpeedUnit, averageSpeedUnit)) &&
            (identical(other.sizeReceived, sizeReceived) ||
                const DeepCollectionEquality().equals(other.sizeReceived, sizeReceived)) &&
            (identical(other.sizeUnit, sizeUnit) || const DeepCollectionEquality().equals(other.sizeUnit, sizeUnit)) &&
            (identical(other.totalSize, totalSize) ||
                const DeepCollectionEquality().equals(other.totalSize, totalSize)) &&
            (identical(other.totalSizeUnit, totalSizeUnit) ||
                const DeepCollectionEquality().equals(other.totalSizeUnit, totalSizeUnit)) &&
            (identical(other.estimatedTime, estimatedTime) ||
                const DeepCollectionEquality().equals(other.estimatedTime, estimatedTime)) &&
            (identical(other.estimatedTimeUnit, estimatedTimeUnit) ||
                const DeepCollectionEquality().equals(other.estimatedTimeUnit, estimatedTimeUnit)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(fileName) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(destinationFolder) ^
      const DeepCollectionEquality().hash(isRunning) ^
      const DeepCollectionEquality().hash(isCancelled) ^
      const DeepCollectionEquality().hash(isCompleted) ^
      const DeepCollectionEquality().hash(isDeadLink) ^
      const DeepCollectionEquality().hash(episodeIndex) ^
      const DeepCollectionEquality().hash(progress) ^
      const DeepCollectionEquality().hash(speed) ^
      const DeepCollectionEquality().hash(speedUnit) ^
      const DeepCollectionEquality().hash(averageSpeed) ^
      const DeepCollectionEquality().hash(averageSpeedUnit) ^
      const DeepCollectionEquality().hash(sizeReceived) ^
      const DeepCollectionEquality().hash(sizeUnit) ^
      const DeepCollectionEquality().hash(totalSize) ^
      const DeepCollectionEquality().hash(totalSizeUnit) ^
      const DeepCollectionEquality().hash(estimatedTime) ^
      const DeepCollectionEquality().hash(estimatedTimeUnit) ^
      runtimeType.hashCode;
}

extension $DownloadDtoExtension on DownloadDto {
  DownloadDto copyWith({
    String? name,
    String? fileName,
    String? url,
    String? destinationFolder,
    bool? isRunning,
    bool? isCancelled,
    bool? isCompleted,
    bool? isDeadLink,
    int? episodeIndex,
    double? progress,
    double? speed,
    String? speedUnit,
    double? averageSpeed,
    String? averageSpeedUnit,
    double? sizeReceived,
    String? sizeUnit,
    double? totalSize,
    String? totalSizeUnit,
    int? estimatedTime,
    String? estimatedTimeUnit,
  }) {
    return DownloadDto(
      name: name ?? this.name,
      fileName: fileName ?? this.fileName,
      url: url ?? this.url,
      destinationFolder: destinationFolder ?? this.destinationFolder,
      isRunning: isRunning ?? this.isRunning,
      isCancelled: isCancelled ?? this.isCancelled,
      isCompleted: isCompleted ?? this.isCompleted,
      isDeadLink: isDeadLink ?? this.isDeadLink,
      episodeIndex: episodeIndex ?? this.episodeIndex,
      progress: progress ?? this.progress,
      speed: speed ?? this.speed,
      speedUnit: speedUnit ?? this.speedUnit,
      averageSpeed: averageSpeed ?? this.averageSpeed,
      averageSpeedUnit: averageSpeedUnit ?? this.averageSpeedUnit,
      sizeReceived: sizeReceived ?? this.sizeReceived,
      sizeUnit: sizeUnit ?? this.sizeUnit,
      totalSize: totalSize ?? this.totalSize,
      totalSizeUnit: totalSizeUnit ?? this.totalSizeUnit,
      estimatedTime: estimatedTime ?? this.estimatedTime,
      estimatedTimeUnit: estimatedTimeUnit ?? this.estimatedTimeUnit,
    );
  }

  DownloadDto copyWithWrapped({
    Wrapped<String?>? name,
    Wrapped<String?>? fileName,
    Wrapped<String?>? url,
    Wrapped<String?>? destinationFolder,
    Wrapped<bool?>? isRunning,
    Wrapped<bool?>? isCancelled,
    Wrapped<bool?>? isCompleted,
    Wrapped<bool?>? isDeadLink,
    Wrapped<int?>? episodeIndex,
    Wrapped<double?>? progress,
    Wrapped<double?>? speed,
    Wrapped<String?>? speedUnit,
    Wrapped<double?>? averageSpeed,
    Wrapped<String?>? averageSpeedUnit,
    Wrapped<double?>? sizeReceived,
    Wrapped<String?>? sizeUnit,
    Wrapped<double?>? totalSize,
    Wrapped<String?>? totalSizeUnit,
    Wrapped<int?>? estimatedTime,
    Wrapped<String?>? estimatedTimeUnit,
  }) {
    return DownloadDto(
      name: (name != null ? name.value : this.name),
      fileName: (fileName != null ? fileName.value : this.fileName),
      url: (url != null ? url.value : this.url),
      destinationFolder: (destinationFolder != null ? destinationFolder.value : this.destinationFolder),
      isRunning: (isRunning != null ? isRunning.value : this.isRunning),
      isCancelled: (isCancelled != null ? isCancelled.value : this.isCancelled),
      isCompleted: (isCompleted != null ? isCompleted.value : this.isCompleted),
      isDeadLink: (isDeadLink != null ? isDeadLink.value : this.isDeadLink),
      episodeIndex: (episodeIndex != null ? episodeIndex.value : this.episodeIndex),
      progress: (progress != null ? progress.value : this.progress),
      speed: (speed != null ? speed.value : this.speed),
      speedUnit: (speedUnit != null ? speedUnit.value : this.speedUnit),
      averageSpeed: (averageSpeed != null ? averageSpeed.value : this.averageSpeed),
      averageSpeedUnit: (averageSpeedUnit != null ? averageSpeedUnit.value : this.averageSpeedUnit),
      sizeReceived: (sizeReceived != null ? sizeReceived.value : this.sizeReceived),
      sizeUnit: (sizeUnit != null ? sizeUnit.value : this.sizeUnit),
      totalSize: (totalSize != null ? totalSize.value : this.totalSize),
      totalSizeUnit: (totalSizeUnit != null ? totalSizeUnit.value : this.totalSizeUnit),
      estimatedTime: (estimatedTime != null ? estimatedTime.value : this.estimatedTime),
      estimatedTimeUnit: (estimatedTimeUnit != null ? estimatedTimeUnit.value : this.estimatedTimeUnit),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class MediaServerInviteRequest {
  const MediaServerInviteRequest({this.email, this.libraries});

  factory MediaServerInviteRequest.fromJson(Map<String, dynamic> json) => _$MediaServerInviteRequestFromJson(json);

  static const toJsonFactory = _$MediaServerInviteRequestToJson;
  Map<String, dynamic> toJson() => _$MediaServerInviteRequestToJson(this);

  @JsonKey(name: 'email', includeIfNull: false)
  final String? email;
  @JsonKey(name: 'libraries', includeIfNull: false, defaultValue: <String>[])
  final List<String>? libraries;
  static const fromJsonFactory = _$MediaServerInviteRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MediaServerInviteRequest &&
            (identical(other.email, email) || const DeepCollectionEquality().equals(other.email, email)) &&
            (identical(other.libraries, libraries) ||
                const DeepCollectionEquality().equals(other.libraries, libraries)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(email) ^
      const DeepCollectionEquality().hash(libraries) ^
      runtimeType.hashCode;
}

extension $MediaServerInviteRequestExtension on MediaServerInviteRequest {
  MediaServerInviteRequest copyWith({String? email, List<String>? libraries}) {
    return MediaServerInviteRequest(email: email ?? this.email, libraries: libraries ?? this.libraries);
  }

  MediaServerInviteRequest copyWithWrapped({Wrapped<String?>? email, Wrapped<List<String>?>? libraries}) {
    return MediaServerInviteRequest(
      email: (email != null ? email.value : this.email),
      libraries: (libraries != null ? libraries.value : this.libraries),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ScheduledJob {
  const ScheduledJob({this.id, this.type, this.status, this.startedAt});

  factory ScheduledJob.fromJson(Map<String, dynamic> json) => _$ScheduledJobFromJson(json);

  static const toJsonFactory = _$ScheduledJobToJson;
  Map<String, dynamic> toJson() => _$ScheduledJobToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'type', includeIfNull: false)
  final String? type;
  @JsonKey(name: 'status', includeIfNull: false)
  final String? status;
  @JsonKey(name: 'startedAt', includeIfNull: false)
  final DateTime? startedAt;
  static const fromJsonFactory = _$ScheduledJobFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ScheduledJob &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.type, type) || const DeepCollectionEquality().equals(other.type, type)) &&
            (identical(other.status, status) || const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.startedAt, startedAt) ||
                const DeepCollectionEquality().equals(other.startedAt, startedAt)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(type) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(startedAt) ^
      runtimeType.hashCode;
}

extension $ScheduledJobExtension on ScheduledJob {
  ScheduledJob copyWith({String? id, String? type, String? status, DateTime? startedAt}) {
    return ScheduledJob(
      id: id ?? this.id,
      type: type ?? this.type,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
    );
  }

  ScheduledJob copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? type,
    Wrapped<String?>? status,
    Wrapped<DateTime?>? startedAt,
  }) {
    return ScheduledJob(
      id: (id != null ? id.value : this.id),
      type: (type != null ? type.value : this.type),
      status: (status != null ? status.value : this.status),
      startedAt: (startedAt != null ? startedAt.value : this.startedAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class TriggerJobRequest {
  const TriggerJobRequest({this.jobType});

  factory TriggerJobRequest.fromJson(Map<String, dynamic> json) => _$TriggerJobRequestFromJson(json);

  static const toJsonFactory = _$TriggerJobRequestToJson;
  Map<String, dynamic> toJson() => _$TriggerJobRequestToJson(this);

  @JsonKey(name: 'jobType', includeIfNull: false)
  final String? jobType;
  static const fromJsonFactory = _$TriggerJobRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TriggerJobRequest &&
            (identical(other.jobType, jobType) || const DeepCollectionEquality().equals(other.jobType, jobType)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode => const DeepCollectionEquality().hash(jobType) ^ runtimeType.hashCode;
}

extension $TriggerJobRequestExtension on TriggerJobRequest {
  TriggerJobRequest copyWith({String? jobType}) {
    return TriggerJobRequest(jobType: jobType ?? this.jobType);
  }

  TriggerJobRequest copyWithWrapped({Wrapped<String?>? jobType}) {
    return TriggerJobRequest(jobType: (jobType != null ? jobType.value : this.jobType));
  }
}

@JsonSerializable(explicitToJson: true)
class LiveTvChannelDto {
  const LiveTvChannelDto({
    this.id,
    this.name,
    this.originalName,
    this.iconUrl,
    this.originalIconUrl,
    this.category,
    this.originalCategory,
    this.region,
    this.language,
    this.customName,
    this.customCategory,
    this.customIconUrl,
    this.isEnabled,
    this.streamUrl,
    this.expiresAt,
    this.streams,
    this.createdAt,
    this.updatedAt,
  });

  factory LiveTvChannelDto.fromJson(Map<String, dynamic> json) => _$LiveTvChannelDtoFromJson(json);

  static const toJsonFactory = _$LiveTvChannelDtoToJson;
  Map<String, dynamic> toJson() => _$LiveTvChannelDtoToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'originalName', includeIfNull: false)
  final String? originalName;
  @JsonKey(name: 'iconUrl', includeIfNull: false)
  final String? iconUrl;
  @JsonKey(name: 'originalIconUrl', includeIfNull: false)
  final String? originalIconUrl;
  @JsonKey(
    name: 'category',
    includeIfNull: false,
    toJson: liveTvChannelCategoryNullableToJson,
    fromJson: liveTvChannelCategoryNullableFromJson,
  )
  final enums.LiveTvChannelCategory? category;
  @JsonKey(
    name: 'originalCategory',
    includeIfNull: false,
    toJson: liveTvChannelCategoryNullableToJson,
    fromJson: liveTvChannelCategoryNullableFromJson,
  )
  final enums.LiveTvChannelCategory? originalCategory;
  @JsonKey(name: 'region', includeIfNull: false)
  final String? region;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'customName', includeIfNull: false)
  final String? customName;
  @JsonKey(name: 'customCategory', includeIfNull: false)
  final dynamic customCategory;
  @JsonKey(name: 'customIconUrl', includeIfNull: false)
  final String? customIconUrl;
  @JsonKey(name: 'isEnabled', includeIfNull: false)
  final bool? isEnabled;
  @JsonKey(name: 'streamUrl', includeIfNull: false)
  final String? streamUrl;
  @JsonKey(name: 'expiresAt', includeIfNull: false)
  final DateTime? expiresAt;
  @JsonKey(name: 'streams', includeIfNull: false, defaultValue: <LiveTvStreamDto>[])
  final List<LiveTvStreamDto>? streams;
  @JsonKey(name: 'createdAt', includeIfNull: false)
  final DateTime? createdAt;
  @JsonKey(name: 'updatedAt', includeIfNull: false)
  final DateTime? updatedAt;
  static const fromJsonFactory = _$LiveTvChannelDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LiveTvChannelDto &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.originalName, originalName) ||
                const DeepCollectionEquality().equals(other.originalName, originalName)) &&
            (identical(other.iconUrl, iconUrl) || const DeepCollectionEquality().equals(other.iconUrl, iconUrl)) &&
            (identical(other.originalIconUrl, originalIconUrl) ||
                const DeepCollectionEquality().equals(other.originalIconUrl, originalIconUrl)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.originalCategory, originalCategory) ||
                const DeepCollectionEquality().equals(other.originalCategory, originalCategory)) &&
            (identical(other.region, region) || const DeepCollectionEquality().equals(other.region, region)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.customName, customName) ||
                const DeepCollectionEquality().equals(other.customName, customName)) &&
            (identical(other.customCategory, customCategory) ||
                const DeepCollectionEquality().equals(other.customCategory, customCategory)) &&
            (identical(other.customIconUrl, customIconUrl) ||
                const DeepCollectionEquality().equals(other.customIconUrl, customIconUrl)) &&
            (identical(other.isEnabled, isEnabled) ||
                const DeepCollectionEquality().equals(other.isEnabled, isEnabled)) &&
            (identical(other.streamUrl, streamUrl) ||
                const DeepCollectionEquality().equals(other.streamUrl, streamUrl)) &&
            (identical(other.expiresAt, expiresAt) ||
                const DeepCollectionEquality().equals(other.expiresAt, expiresAt)) &&
            (identical(other.streams, streams) || const DeepCollectionEquality().equals(other.streams, streams)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(other.createdAt, createdAt)) &&
            (identical(other.updatedAt, updatedAt) ||
                const DeepCollectionEquality().equals(other.updatedAt, updatedAt)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(originalName) ^
      const DeepCollectionEquality().hash(iconUrl) ^
      const DeepCollectionEquality().hash(originalIconUrl) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(originalCategory) ^
      const DeepCollectionEquality().hash(region) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(customName) ^
      const DeepCollectionEquality().hash(customCategory) ^
      const DeepCollectionEquality().hash(customIconUrl) ^
      const DeepCollectionEquality().hash(isEnabled) ^
      const DeepCollectionEquality().hash(streamUrl) ^
      const DeepCollectionEquality().hash(expiresAt) ^
      const DeepCollectionEquality().hash(streams) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(updatedAt) ^
      runtimeType.hashCode;
}

extension $LiveTvChannelDtoExtension on LiveTvChannelDto {
  LiveTvChannelDto copyWith({
    String? id,
    String? name,
    String? originalName,
    String? iconUrl,
    String? originalIconUrl,
    enums.LiveTvChannelCategory? category,
    enums.LiveTvChannelCategory? originalCategory,
    String? region,
    String? language,
    String? customName,
    dynamic customCategory,
    String? customIconUrl,
    bool? isEnabled,
    String? streamUrl,
    DateTime? expiresAt,
    List<LiveTvStreamDto>? streams,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LiveTvChannelDto(
      id: id ?? this.id,
      name: name ?? this.name,
      originalName: originalName ?? this.originalName,
      iconUrl: iconUrl ?? this.iconUrl,
      originalIconUrl: originalIconUrl ?? this.originalIconUrl,
      category: category ?? this.category,
      originalCategory: originalCategory ?? this.originalCategory,
      region: region ?? this.region,
      language: language ?? this.language,
      customName: customName ?? this.customName,
      customCategory: customCategory ?? this.customCategory,
      customIconUrl: customIconUrl ?? this.customIconUrl,
      isEnabled: isEnabled ?? this.isEnabled,
      streamUrl: streamUrl ?? this.streamUrl,
      expiresAt: expiresAt ?? this.expiresAt,
      streams: streams ?? this.streams,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  LiveTvChannelDto copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? name,
    Wrapped<String?>? originalName,
    Wrapped<String?>? iconUrl,
    Wrapped<String?>? originalIconUrl,
    Wrapped<enums.LiveTvChannelCategory?>? category,
    Wrapped<enums.LiveTvChannelCategory?>? originalCategory,
    Wrapped<String?>? region,
    Wrapped<String?>? language,
    Wrapped<String?>? customName,
    Wrapped<dynamic>? customCategory,
    Wrapped<String?>? customIconUrl,
    Wrapped<bool?>? isEnabled,
    Wrapped<String?>? streamUrl,
    Wrapped<DateTime?>? expiresAt,
    Wrapped<List<LiveTvStreamDto>?>? streams,
    Wrapped<DateTime?>? createdAt,
    Wrapped<DateTime?>? updatedAt,
  }) {
    return LiveTvChannelDto(
      id: (id != null ? id.value : this.id),
      name: (name != null ? name.value : this.name),
      originalName: (originalName != null ? originalName.value : this.originalName),
      iconUrl: (iconUrl != null ? iconUrl.value : this.iconUrl),
      originalIconUrl: (originalIconUrl != null ? originalIconUrl.value : this.originalIconUrl),
      category: (category != null ? category.value : this.category),
      originalCategory: (originalCategory != null ? originalCategory.value : this.originalCategory),
      region: (region != null ? region.value : this.region),
      language: (language != null ? language.value : this.language),
      customName: (customName != null ? customName.value : this.customName),
      customCategory: (customCategory != null ? customCategory.value : this.customCategory),
      customIconUrl: (customIconUrl != null ? customIconUrl.value : this.customIconUrl),
      isEnabled: (isEnabled != null ? isEnabled.value : this.isEnabled),
      streamUrl: (streamUrl != null ? streamUrl.value : this.streamUrl),
      expiresAt: (expiresAt != null ? expiresAt.value : this.expiresAt),
      streams: (streams != null ? streams.value : this.streams),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      updatedAt: (updatedAt != null ? updatedAt.value : this.updatedAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LiveTvStreamDto {
  const LiveTvStreamDto({
    this.id,
    this.source,
    this.url,
    this.expiresAt,
    this.isRefreshable,
    this.isExpired,
    this.referer,
  });

  factory LiveTvStreamDto.fromJson(Map<String, dynamic> json) => _$LiveTvStreamDtoFromJson(json);

  static const toJsonFactory = _$LiveTvStreamDtoToJson;
  Map<String, dynamic> toJson() => _$LiveTvStreamDtoToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'source', includeIfNull: false)
  final String? source;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'expiresAt', includeIfNull: false)
  final DateTime? expiresAt;
  @JsonKey(name: 'isRefreshable', includeIfNull: false)
  final bool? isRefreshable;
  @JsonKey(name: 'isExpired', includeIfNull: false)
  final bool? isExpired;
  @JsonKey(name: 'referer', includeIfNull: false)
  final String? referer;
  static const fromJsonFactory = _$LiveTvStreamDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LiveTvStreamDto &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.source, source) || const DeepCollectionEquality().equals(other.source, source)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.expiresAt, expiresAt) ||
                const DeepCollectionEquality().equals(other.expiresAt, expiresAt)) &&
            (identical(other.isRefreshable, isRefreshable) ||
                const DeepCollectionEquality().equals(other.isRefreshable, isRefreshable)) &&
            (identical(other.isExpired, isExpired) ||
                const DeepCollectionEquality().equals(other.isExpired, isExpired)) &&
            (identical(other.referer, referer) || const DeepCollectionEquality().equals(other.referer, referer)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(source) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(expiresAt) ^
      const DeepCollectionEquality().hash(isRefreshable) ^
      const DeepCollectionEquality().hash(isExpired) ^
      const DeepCollectionEquality().hash(referer) ^
      runtimeType.hashCode;
}

extension $LiveTvStreamDtoExtension on LiveTvStreamDto {
  LiveTvStreamDto copyWith({
    String? id,
    String? source,
    String? url,
    DateTime? expiresAt,
    bool? isRefreshable,
    bool? isExpired,
    String? referer,
  }) {
    return LiveTvStreamDto(
      id: id ?? this.id,
      source: source ?? this.source,
      url: url ?? this.url,
      expiresAt: expiresAt ?? this.expiresAt,
      isRefreshable: isRefreshable ?? this.isRefreshable,
      isExpired: isExpired ?? this.isExpired,
      referer: referer ?? this.referer,
    );
  }

  LiveTvStreamDto copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? source,
    Wrapped<String?>? url,
    Wrapped<DateTime?>? expiresAt,
    Wrapped<bool?>? isRefreshable,
    Wrapped<bool?>? isExpired,
    Wrapped<String?>? referer,
  }) {
    return LiveTvStreamDto(
      id: (id != null ? id.value : this.id),
      source: (source != null ? source.value : this.source),
      url: (url != null ? url.value : this.url),
      expiresAt: (expiresAt != null ? expiresAt.value : this.expiresAt),
      isRefreshable: (isRefreshable != null ? isRefreshable.value : this.isRefreshable),
      isExpired: (isExpired != null ? isExpired.value : this.isExpired),
      referer: (referer != null ? referer.value : this.referer),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DebridLinkResult {
  const DebridLinkResult({this.isSuccess, this.error, this.debridedUrl});

  factory DebridLinkResult.fromJson(Map<String, dynamic> json) => _$DebridLinkResultFromJson(json);

  static const toJsonFactory = _$DebridLinkResultToJson;
  Map<String, dynamic> toJson() => _$DebridLinkResultToJson(this);

  @JsonKey(name: 'isSuccess', includeIfNull: false)
  final bool? isSuccess;
  @JsonKey(name: 'error', includeIfNull: false)
  final String? error;
  @JsonKey(name: 'debridedUrl', includeIfNull: false)
  final String? debridedUrl;
  static const fromJsonFactory = _$DebridLinkResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DebridLinkResult &&
            (identical(other.isSuccess, isSuccess) ||
                const DeepCollectionEquality().equals(other.isSuccess, isSuccess)) &&
            (identical(other.error, error) || const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.debridedUrl, debridedUrl) ||
                const DeepCollectionEquality().equals(other.debridedUrl, debridedUrl)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(isSuccess) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(debridedUrl) ^
      runtimeType.hashCode;
}

extension $DebridLinkResultExtension on DebridLinkResult {
  DebridLinkResult copyWith({bool? isSuccess, String? error, String? debridedUrl}) {
    return DebridLinkResult(
      isSuccess: isSuccess ?? this.isSuccess,
      error: error ?? this.error,
      debridedUrl: debridedUrl ?? this.debridedUrl,
    );
  }

  DebridLinkResult copyWithWrapped({
    Wrapped<bool?>? isSuccess,
    Wrapped<String?>? error,
    Wrapped<String?>? debridedUrl,
  }) {
    return DebridLinkResult(
      isSuccess: (isSuccess != null ? isSuccess.value : this.isSuccess),
      error: (error != null ? error.value : this.error),
      debridedUrl: (debridedUrl != null ? debridedUrl.value : this.debridedUrl),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DebridLinkRequest {
  const DebridLinkRequest({this.link});

  factory DebridLinkRequest.fromJson(Map<String, dynamic> json) => _$DebridLinkRequestFromJson(json);

  static const toJsonFactory = _$DebridLinkRequestToJson;
  Map<String, dynamic> toJson() => _$DebridLinkRequestToJson(this);

  @JsonKey(name: 'link', includeIfNull: false)
  final String? link;
  static const fromJsonFactory = _$DebridLinkRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DebridLinkRequest &&
            (identical(other.link, link) || const DeepCollectionEquality().equals(other.link, link)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode => const DeepCollectionEquality().hash(link) ^ runtimeType.hashCode;
}

extension $DebridLinkRequestExtension on DebridLinkRequest {
  DebridLinkRequest copyWith({String? link}) {
    return DebridLinkRequest(link: link ?? this.link);
  }

  DebridLinkRequest copyWithWrapped({Wrapped<String?>? link}) {
    return DebridLinkRequest(link: (link != null ? link.value : this.link));
  }
}

@JsonSerializable(explicitToJson: true)
class RemoveLinkResult {
  const RemoveLinkResult({this.isSuccess, this.error, this.removedLink});

  factory RemoveLinkResult.fromJson(Map<String, dynamic> json) => _$RemoveLinkResultFromJson(json);

  static const toJsonFactory = _$RemoveLinkResultToJson;
  Map<String, dynamic> toJson() => _$RemoveLinkResultToJson(this);

  @JsonKey(name: 'isSuccess', includeIfNull: false)
  final bool? isSuccess;
  @JsonKey(name: 'error', includeIfNull: false)
  final String? error;
  @JsonKey(name: 'removedLink', includeIfNull: false)
  final String? removedLink;
  static const fromJsonFactory = _$RemoveLinkResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is RemoveLinkResult &&
            (identical(other.isSuccess, isSuccess) ||
                const DeepCollectionEquality().equals(other.isSuccess, isSuccess)) &&
            (identical(other.error, error) || const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.removedLink, removedLink) ||
                const DeepCollectionEquality().equals(other.removedLink, removedLink)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(isSuccess) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(removedLink) ^
      runtimeType.hashCode;
}

extension $RemoveLinkResultExtension on RemoveLinkResult {
  RemoveLinkResult copyWith({bool? isSuccess, String? error, String? removedLink}) {
    return RemoveLinkResult(
      isSuccess: isSuccess ?? this.isSuccess,
      error: error ?? this.error,
      removedLink: removedLink ?? this.removedLink,
    );
  }

  RemoveLinkResult copyWithWrapped({
    Wrapped<bool?>? isSuccess,
    Wrapped<String?>? error,
    Wrapped<String?>? removedLink,
  }) {
    return RemoveLinkResult(
      isSuccess: (isSuccess != null ? isSuccess.value : this.isSuccess),
      error: (error != null ? error.value : this.error),
      removedLink: (removedLink != null ? removedLink.value : this.removedLink),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class RemoveCorruptedFileResult {
  const RemoveCorruptedFileResult({this.isSuccess, this.error, this.episodesRemoved});

  factory RemoveCorruptedFileResult.fromJson(Map<String, dynamic> json) => _$RemoveCorruptedFileResultFromJson(json);

  static const toJsonFactory = _$RemoveCorruptedFileResultToJson;
  Map<String, dynamic> toJson() => _$RemoveCorruptedFileResultToJson(this);

  @JsonKey(name: 'isSuccess', includeIfNull: false)
  final bool? isSuccess;
  @JsonKey(name: 'error', includeIfNull: false)
  final String? error;
  @JsonKey(name: 'episodesRemoved', includeIfNull: false)
  final int? episodesRemoved;
  static const fromJsonFactory = _$RemoveCorruptedFileResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is RemoveCorruptedFileResult &&
            (identical(other.isSuccess, isSuccess) ||
                const DeepCollectionEquality().equals(other.isSuccess, isSuccess)) &&
            (identical(other.error, error) || const DeepCollectionEquality().equals(other.error, error)) &&
            (identical(other.episodesRemoved, episodesRemoved) ||
                const DeepCollectionEquality().equals(other.episodesRemoved, episodesRemoved)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(isSuccess) ^
      const DeepCollectionEquality().hash(error) ^
      const DeepCollectionEquality().hash(episodesRemoved) ^
      runtimeType.hashCode;
}

extension $RemoveCorruptedFileResultExtension on RemoveCorruptedFileResult {
  RemoveCorruptedFileResult copyWith({bool? isSuccess, String? error, int? episodesRemoved}) {
    return RemoveCorruptedFileResult(
      isSuccess: isSuccess ?? this.isSuccess,
      error: error ?? this.error,
      episodesRemoved: episodesRemoved ?? this.episodesRemoved,
    );
  }

  RemoveCorruptedFileResult copyWithWrapped({
    Wrapped<bool?>? isSuccess,
    Wrapped<String?>? error,
    Wrapped<int?>? episodesRemoved,
  }) {
    return RemoveCorruptedFileResult(
      isSuccess: (isSuccess != null ? isSuccess.value : this.isSuccess),
      error: (error != null ? error.value : this.error),
      episodesRemoved: (episodesRemoved != null ? episodesRemoved.value : this.episodesRemoved),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class RemoveCorruptedFileRequest {
  const RemoveCorruptedFileRequest({this.crawlLinkId, this.episodeIndexes});

  factory RemoveCorruptedFileRequest.fromJson(Map<String, dynamic> json) => _$RemoveCorruptedFileRequestFromJson(json);

  static const toJsonFactory = _$RemoveCorruptedFileRequestToJson;
  Map<String, dynamic> toJson() => _$RemoveCorruptedFileRequestToJson(this);

  @JsonKey(name: 'crawlLinkId', includeIfNull: false)
  final String? crawlLinkId;
  @JsonKey(name: 'episodeIndexes', includeIfNull: false, defaultValue: <int>[])
  final List<int>? episodeIndexes;
  static const fromJsonFactory = _$RemoveCorruptedFileRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is RemoveCorruptedFileRequest &&
            (identical(other.crawlLinkId, crawlLinkId) ||
                const DeepCollectionEquality().equals(other.crawlLinkId, crawlLinkId)) &&
            (identical(other.episodeIndexes, episodeIndexes) ||
                const DeepCollectionEquality().equals(other.episodeIndexes, episodeIndexes)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(crawlLinkId) ^
      const DeepCollectionEquality().hash(episodeIndexes) ^
      runtimeType.hashCode;
}

extension $RemoveCorruptedFileRequestExtension on RemoveCorruptedFileRequest {
  RemoveCorruptedFileRequest copyWith({String? crawlLinkId, List<int>? episodeIndexes}) {
    return RemoveCorruptedFileRequest(
      crawlLinkId: crawlLinkId ?? this.crawlLinkId,
      episodeIndexes: episodeIndexes ?? this.episodeIndexes,
    );
  }

  RemoveCorruptedFileRequest copyWithWrapped({Wrapped<String?>? crawlLinkId, Wrapped<List<int>?>? episodeIndexes}) {
    return RemoveCorruptedFileRequest(
      crawlLinkId: (crawlLinkId != null ? crawlLinkId.value : this.crawlLinkId),
      episodeIndexes: (episodeIndexes != null ? episodeIndexes.value : this.episodeIndexes),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class IProvider {
  const IProvider({
    this.id,
    this.displayName,
    this.name,
    this.url,
    this.enabled,
    this.searchEnabled,
    this.isManuallyDisabled,
    this.allowed,
    this.offers,
    this.crawlLinksRef,
    this.tvCountries,
  });

  factory IProvider.fromJson(Map<String, dynamic> json) => _$IProviderFromJson(json);

  static const toJsonFactory = _$IProviderToJson;
  Map<String, dynamic> toJson() => _$IProviderToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'displayName', includeIfNull: false)
  final String? displayName;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'enabled', includeIfNull: false)
  final bool? enabled;
  @JsonKey(name: 'searchEnabled', includeIfNull: false)
  final bool? searchEnabled;
  @JsonKey(name: 'isManuallyDisabled', includeIfNull: false)
  final bool? isManuallyDisabled;
  @JsonKey(name: 'allowed', includeIfNull: false)
  final dynamic allowed;
  @JsonKey(name: 'offers', includeIfNull: false)
  final dynamic offers;
  @JsonKey(name: 'crawlLinksRef', includeIfNull: false, defaultValue: <ICrawlLink>[])
  final List<ICrawlLink>? crawlLinksRef;
  @JsonKey(name: 'tvCountries', includeIfNull: false, defaultValue: <String>[])
  final List<String>? tvCountries;
  static const fromJsonFactory = _$IProviderFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is IProvider &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.displayName, displayName) ||
                const DeepCollectionEquality().equals(other.displayName, displayName)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.enabled, enabled) || const DeepCollectionEquality().equals(other.enabled, enabled)) &&
            (identical(other.searchEnabled, searchEnabled) ||
                const DeepCollectionEquality().equals(other.searchEnabled, searchEnabled)) &&
            (identical(other.isManuallyDisabled, isManuallyDisabled) ||
                const DeepCollectionEquality().equals(other.isManuallyDisabled, isManuallyDisabled)) &&
            (identical(other.allowed, allowed) || const DeepCollectionEquality().equals(other.allowed, allowed)) &&
            (identical(other.offers, offers) || const DeepCollectionEquality().equals(other.offers, offers)) &&
            (identical(other.crawlLinksRef, crawlLinksRef) ||
                const DeepCollectionEquality().equals(other.crawlLinksRef, crawlLinksRef)) &&
            (identical(other.tvCountries, tvCountries) ||
                const DeepCollectionEquality().equals(other.tvCountries, tvCountries)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(displayName) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(enabled) ^
      const DeepCollectionEquality().hash(searchEnabled) ^
      const DeepCollectionEquality().hash(isManuallyDisabled) ^
      const DeepCollectionEquality().hash(allowed) ^
      const DeepCollectionEquality().hash(offers) ^
      const DeepCollectionEquality().hash(crawlLinksRef) ^
      const DeepCollectionEquality().hash(tvCountries) ^
      runtimeType.hashCode;
}

extension $IProviderExtension on IProvider {
  IProvider copyWith({
    String? id,
    String? displayName,
    String? name,
    String? url,
    bool? enabled,
    bool? searchEnabled,
    bool? isManuallyDisabled,
    dynamic allowed,
    dynamic offers,
    List<ICrawlLink>? crawlLinksRef,
    List<String>? tvCountries,
  }) {
    return IProvider(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      name: name ?? this.name,
      url: url ?? this.url,
      enabled: enabled ?? this.enabled,
      searchEnabled: searchEnabled ?? this.searchEnabled,
      isManuallyDisabled: isManuallyDisabled ?? this.isManuallyDisabled,
      allowed: allowed ?? this.allowed,
      offers: offers ?? this.offers,
      crawlLinksRef: crawlLinksRef ?? this.crawlLinksRef,
      tvCountries: tvCountries ?? this.tvCountries,
    );
  }

  IProvider copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? displayName,
    Wrapped<String?>? name,
    Wrapped<String?>? url,
    Wrapped<bool?>? enabled,
    Wrapped<bool?>? searchEnabled,
    Wrapped<bool?>? isManuallyDisabled,
    Wrapped<dynamic>? allowed,
    Wrapped<dynamic>? offers,
    Wrapped<List<ICrawlLink>?>? crawlLinksRef,
    Wrapped<List<String>?>? tvCountries,
  }) {
    return IProvider(
      id: (id != null ? id.value : this.id),
      displayName: (displayName != null ? displayName.value : this.displayName),
      name: (name != null ? name.value : this.name),
      url: (url != null ? url.value : this.url),
      enabled: (enabled != null ? enabled.value : this.enabled),
      searchEnabled: (searchEnabled != null ? searchEnabled.value : this.searchEnabled),
      isManuallyDisabled: (isManuallyDisabled != null ? isManuallyDisabled.value : this.isManuallyDisabled),
      allowed: (allowed != null ? allowed.value : this.allowed),
      offers: (offers != null ? offers.value : this.offers),
      crawlLinksRef: (crawlLinksRef != null ? crawlLinksRef.value : this.crawlLinksRef),
      tvCountries: (tvCountries != null ? tvCountries.value : this.tvCountries),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ICrawlLink {
  const ICrawlLink({
    this.id,
    this.mediaId,
    this.name,
    this.secondName,
    this.formattedName,
    this.providerId,
    this.providerRef,
    this.providerItemId,
    this.providerCategory,
    this.category,
    this.url,
    this.thumbnailUrl,
    this.airedEpisodesCount,
    this.totalEpisodesCount,
    this.season,
    this.quality,
    this.version,
    this.productionYear,
    this.lastChecked,
    this.downloaded,
    this.hasError,
    this.createdBy,
    this.authorId,
    this.isEnabled,
    this.createdAt,
    this.origin,
    this.mediaServerType,
    this.runningCrawl,
  });

  factory ICrawlLink.fromJson(Map<String, dynamic> json) => _$ICrawlLinkFromJson(json);

  static const toJsonFactory = _$ICrawlLinkToJson;
  Map<String, dynamic> toJson() => _$ICrawlLinkToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'mediaId', includeIfNull: false)
  final String? mediaId;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'secondName', includeIfNull: false)
  final String? secondName;
  @JsonKey(name: 'formattedName', includeIfNull: false)
  final String? formattedName;
  @JsonKey(name: 'providerId', includeIfNull: false)
  final String? providerId;
  @JsonKey(name: 'providerRef', includeIfNull: false)
  final IProvider? providerRef;
  @JsonKey(name: 'providerItemId', includeIfNull: false)
  final String? providerItemId;
  @JsonKey(name: 'providerCategory', includeIfNull: false)
  final String? providerCategory;
  @JsonKey(
    name: 'category',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? category;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'thumbnailUrl', includeIfNull: false)
  final String? thumbnailUrl;
  @JsonKey(name: 'airedEpisodesCount', includeIfNull: false)
  final int? airedEpisodesCount;
  @JsonKey(name: 'totalEpisodesCount', includeIfNull: false)
  final int? totalEpisodesCount;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'quality', includeIfNull: false)
  final String? quality;
  @JsonKey(name: 'version', includeIfNull: false)
  final String? version;
  @JsonKey(name: 'productionYear', includeIfNull: false)
  final int? productionYear;
  @JsonKey(name: 'lastChecked', includeIfNull: false)
  final DateTime? lastChecked;
  @JsonKey(name: 'downloaded', includeIfNull: false)
  final bool? downloaded;
  @JsonKey(name: 'hasError', includeIfNull: false)
  final bool? hasError;
  @JsonKey(name: 'createdBy', includeIfNull: false)
  final String? createdBy;
  @JsonKey(name: 'authorId', includeIfNull: false)
  final String? authorId;
  @JsonKey(name: 'isEnabled', includeIfNull: false)
  final bool? isEnabled;
  @JsonKey(name: 'createdAt', includeIfNull: false)
  final DateTime? createdAt;
  @JsonKey(
    name: 'origin',
    includeIfNull: false,
    toJson: creationOriginNullableToJson,
    fromJson: creationOriginNullableFromJson,
  )
  final enums.CreationOrigin? origin;
  @JsonKey(
    name: 'mediaServerType',
    includeIfNull: false,
    toJson: mediaServerTypeNullableToJson,
    fromJson: mediaServerTypeNullableFromJson,
  )
  final enums.MediaServerType? mediaServerType;
  @JsonKey(name: 'runningCrawl', includeIfNull: false)
  final dynamic runningCrawl;
  static const fromJsonFactory = _$ICrawlLinkFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ICrawlLink &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.mediaId, mediaId) || const DeepCollectionEquality().equals(other.mediaId, mediaId)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.secondName, secondName) ||
                const DeepCollectionEquality().equals(other.secondName, secondName)) &&
            (identical(other.formattedName, formattedName) ||
                const DeepCollectionEquality().equals(other.formattedName, formattedName)) &&
            (identical(other.providerId, providerId) ||
                const DeepCollectionEquality().equals(other.providerId, providerId)) &&
            (identical(other.providerRef, providerRef) ||
                const DeepCollectionEquality().equals(other.providerRef, providerRef)) &&
            (identical(other.providerItemId, providerItemId) ||
                const DeepCollectionEquality().equals(other.providerItemId, providerItemId)) &&
            (identical(other.providerCategory, providerCategory) ||
                const DeepCollectionEquality().equals(other.providerCategory, providerCategory)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                const DeepCollectionEquality().equals(other.thumbnailUrl, thumbnailUrl)) &&
            (identical(other.airedEpisodesCount, airedEpisodesCount) ||
                const DeepCollectionEquality().equals(other.airedEpisodesCount, airedEpisodesCount)) &&
            (identical(other.totalEpisodesCount, totalEpisodesCount) ||
                const DeepCollectionEquality().equals(other.totalEpisodesCount, totalEpisodesCount)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.quality, quality) || const DeepCollectionEquality().equals(other.quality, quality)) &&
            (identical(other.version, version) || const DeepCollectionEquality().equals(other.version, version)) &&
            (identical(other.productionYear, productionYear) ||
                const DeepCollectionEquality().equals(other.productionYear, productionYear)) &&
            (identical(other.lastChecked, lastChecked) ||
                const DeepCollectionEquality().equals(other.lastChecked, lastChecked)) &&
            (identical(other.downloaded, downloaded) ||
                const DeepCollectionEquality().equals(other.downloaded, downloaded)) &&
            (identical(other.hasError, hasError) || const DeepCollectionEquality().equals(other.hasError, hasError)) &&
            (identical(other.createdBy, createdBy) ||
                const DeepCollectionEquality().equals(other.createdBy, createdBy)) &&
            (identical(other.authorId, authorId) || const DeepCollectionEquality().equals(other.authorId, authorId)) &&
            (identical(other.isEnabled, isEnabled) ||
                const DeepCollectionEquality().equals(other.isEnabled, isEnabled)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(other.createdAt, createdAt)) &&
            (identical(other.origin, origin) || const DeepCollectionEquality().equals(other.origin, origin)) &&
            (identical(other.mediaServerType, mediaServerType) ||
                const DeepCollectionEquality().equals(other.mediaServerType, mediaServerType)) &&
            (identical(other.runningCrawl, runningCrawl) ||
                const DeepCollectionEquality().equals(other.runningCrawl, runningCrawl)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(mediaId) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(secondName) ^
      const DeepCollectionEquality().hash(formattedName) ^
      const DeepCollectionEquality().hash(providerId) ^
      const DeepCollectionEquality().hash(providerRef) ^
      const DeepCollectionEquality().hash(providerItemId) ^
      const DeepCollectionEquality().hash(providerCategory) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(thumbnailUrl) ^
      const DeepCollectionEquality().hash(airedEpisodesCount) ^
      const DeepCollectionEquality().hash(totalEpisodesCount) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(quality) ^
      const DeepCollectionEquality().hash(version) ^
      const DeepCollectionEquality().hash(productionYear) ^
      const DeepCollectionEquality().hash(lastChecked) ^
      const DeepCollectionEquality().hash(downloaded) ^
      const DeepCollectionEquality().hash(hasError) ^
      const DeepCollectionEquality().hash(createdBy) ^
      const DeepCollectionEquality().hash(authorId) ^
      const DeepCollectionEquality().hash(isEnabled) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(origin) ^
      const DeepCollectionEquality().hash(mediaServerType) ^
      const DeepCollectionEquality().hash(runningCrawl) ^
      runtimeType.hashCode;
}

extension $ICrawlLinkExtension on ICrawlLink {
  ICrawlLink copyWith({
    String? id,
    String? mediaId,
    String? name,
    String? secondName,
    String? formattedName,
    String? providerId,
    IProvider? providerRef,
    String? providerItemId,
    String? providerCategory,
    enums.MediaCategory? category,
    String? url,
    String? thumbnailUrl,
    int? airedEpisodesCount,
    int? totalEpisodesCount,
    int? season,
    String? quality,
    String? version,
    int? productionYear,
    DateTime? lastChecked,
    bool? downloaded,
    bool? hasError,
    String? createdBy,
    String? authorId,
    bool? isEnabled,
    DateTime? createdAt,
    enums.CreationOrigin? origin,
    enums.MediaServerType? mediaServerType,
    dynamic runningCrawl,
  }) {
    return ICrawlLink(
      id: id ?? this.id,
      mediaId: mediaId ?? this.mediaId,
      name: name ?? this.name,
      secondName: secondName ?? this.secondName,
      formattedName: formattedName ?? this.formattedName,
      providerId: providerId ?? this.providerId,
      providerRef: providerRef ?? this.providerRef,
      providerItemId: providerItemId ?? this.providerItemId,
      providerCategory: providerCategory ?? this.providerCategory,
      category: category ?? this.category,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      airedEpisodesCount: airedEpisodesCount ?? this.airedEpisodesCount,
      totalEpisodesCount: totalEpisodesCount ?? this.totalEpisodesCount,
      season: season ?? this.season,
      quality: quality ?? this.quality,
      version: version ?? this.version,
      productionYear: productionYear ?? this.productionYear,
      lastChecked: lastChecked ?? this.lastChecked,
      downloaded: downloaded ?? this.downloaded,
      hasError: hasError ?? this.hasError,
      createdBy: createdBy ?? this.createdBy,
      authorId: authorId ?? this.authorId,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
      origin: origin ?? this.origin,
      mediaServerType: mediaServerType ?? this.mediaServerType,
      runningCrawl: runningCrawl ?? this.runningCrawl,
    );
  }

  ICrawlLink copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? mediaId,
    Wrapped<String?>? name,
    Wrapped<String?>? secondName,
    Wrapped<String?>? formattedName,
    Wrapped<String?>? providerId,
    Wrapped<IProvider?>? providerRef,
    Wrapped<String?>? providerItemId,
    Wrapped<String?>? providerCategory,
    Wrapped<enums.MediaCategory?>? category,
    Wrapped<String?>? url,
    Wrapped<String?>? thumbnailUrl,
    Wrapped<int?>? airedEpisodesCount,
    Wrapped<int?>? totalEpisodesCount,
    Wrapped<int?>? season,
    Wrapped<String?>? quality,
    Wrapped<String?>? version,
    Wrapped<int?>? productionYear,
    Wrapped<DateTime?>? lastChecked,
    Wrapped<bool?>? downloaded,
    Wrapped<bool?>? hasError,
    Wrapped<String?>? createdBy,
    Wrapped<String?>? authorId,
    Wrapped<bool?>? isEnabled,
    Wrapped<DateTime?>? createdAt,
    Wrapped<enums.CreationOrigin?>? origin,
    Wrapped<enums.MediaServerType?>? mediaServerType,
    Wrapped<dynamic>? runningCrawl,
  }) {
    return ICrawlLink(
      id: (id != null ? id.value : this.id),
      mediaId: (mediaId != null ? mediaId.value : this.mediaId),
      name: (name != null ? name.value : this.name),
      secondName: (secondName != null ? secondName.value : this.secondName),
      formattedName: (formattedName != null ? formattedName.value : this.formattedName),
      providerId: (providerId != null ? providerId.value : this.providerId),
      providerRef: (providerRef != null ? providerRef.value : this.providerRef),
      providerItemId: (providerItemId != null ? providerItemId.value : this.providerItemId),
      providerCategory: (providerCategory != null ? providerCategory.value : this.providerCategory),
      category: (category != null ? category.value : this.category),
      url: (url != null ? url.value : this.url),
      thumbnailUrl: (thumbnailUrl != null ? thumbnailUrl.value : this.thumbnailUrl),
      airedEpisodesCount: (airedEpisodesCount != null ? airedEpisodesCount.value : this.airedEpisodesCount),
      totalEpisodesCount: (totalEpisodesCount != null ? totalEpisodesCount.value : this.totalEpisodesCount),
      season: (season != null ? season.value : this.season),
      quality: (quality != null ? quality.value : this.quality),
      version: (version != null ? version.value : this.version),
      productionYear: (productionYear != null ? productionYear.value : this.productionYear),
      lastChecked: (lastChecked != null ? lastChecked.value : this.lastChecked),
      downloaded: (downloaded != null ? downloaded.value : this.downloaded),
      hasError: (hasError != null ? hasError.value : this.hasError),
      createdBy: (createdBy != null ? createdBy.value : this.createdBy),
      authorId: (authorId != null ? authorId.value : this.authorId),
      isEnabled: (isEnabled != null ? isEnabled.value : this.isEnabled),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      origin: (origin != null ? origin.value : this.origin),
      mediaServerType: (mediaServerType != null ? mediaServerType.value : this.mediaServerType),
      runningCrawl: (runningCrawl != null ? runningCrawl.value : this.runningCrawl),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class IScheduledCrawl {
  const IScheduledCrawl({
    this.id,
    this.crawlLinkId,
    this.jobId,
    this.crawlLinkRef,
    this.name,
    this.mediaName,
    this.mediaFolder,
    this.url,
    this.thumbnailUrl,
    this.downloadLinks,
    this.extractedLinks,
    this.failedEpisodes,
    this.successfulDownloads,
    this.skippedDownloads,
    this.status,
    this.hasError,
    this.createdAt,
    this.extractedItemInfo,
  });

  factory IScheduledCrawl.fromJson(Map<String, dynamic> json) => _$IScheduledCrawlFromJson(json);

  static const toJsonFactory = _$IScheduledCrawlToJson;
  Map<String, dynamic> toJson() => _$IScheduledCrawlToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'crawlLinkId', includeIfNull: false)
  final String? crawlLinkId;
  @JsonKey(name: 'jobId', includeIfNull: false)
  final String? jobId;
  @JsonKey(name: 'crawlLinkRef', includeIfNull: false)
  final ICrawlLink? crawlLinkRef;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'mediaName', includeIfNull: false)
  final String? mediaName;
  @JsonKey(name: 'mediaFolder', includeIfNull: false)
  final String? mediaFolder;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'thumbnailUrl', includeIfNull: false)
  final String? thumbnailUrl;
  @JsonKey(name: 'downloadLinks', includeIfNull: false, defaultValue: <DownloadLink>[])
  final List<DownloadLink>? downloadLinks;
  @JsonKey(name: 'extractedLinks', includeIfNull: false, defaultValue: <DownloadLink>[])
  final List<DownloadLink>? extractedLinks;
  @JsonKey(name: 'failedEpisodes', includeIfNull: false, defaultValue: <int>[])
  final List<int>? failedEpisodes;
  @JsonKey(name: 'successfulDownloads', includeIfNull: false)
  final int? successfulDownloads;
  @JsonKey(name: 'skippedDownloads', includeIfNull: false)
  final int? skippedDownloads;
  @JsonKey(
    name: 'status',
    includeIfNull: false,
    toJson: crawlStatusNullableToJson,
    fromJson: crawlStatusNullableFromJson,
  )
  final enums.CrawlStatus? status;
  @JsonKey(name: 'hasError', includeIfNull: false)
  final bool? hasError;
  @JsonKey(name: 'createdAt', includeIfNull: false)
  final DateTime? createdAt;
  @JsonKey(name: 'extractedItemInfo', includeIfNull: false)
  final dynamic extractedItemInfo;
  static const fromJsonFactory = _$IScheduledCrawlFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is IScheduledCrawl &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.crawlLinkId, crawlLinkId) ||
                const DeepCollectionEquality().equals(other.crawlLinkId, crawlLinkId)) &&
            (identical(other.jobId, jobId) || const DeepCollectionEquality().equals(other.jobId, jobId)) &&
            (identical(other.crawlLinkRef, crawlLinkRef) ||
                const DeepCollectionEquality().equals(other.crawlLinkRef, crawlLinkRef)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.mediaName, mediaName) ||
                const DeepCollectionEquality().equals(other.mediaName, mediaName)) &&
            (identical(other.mediaFolder, mediaFolder) ||
                const DeepCollectionEquality().equals(other.mediaFolder, mediaFolder)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                const DeepCollectionEquality().equals(other.thumbnailUrl, thumbnailUrl)) &&
            (identical(other.downloadLinks, downloadLinks) ||
                const DeepCollectionEquality().equals(other.downloadLinks, downloadLinks)) &&
            (identical(other.extractedLinks, extractedLinks) ||
                const DeepCollectionEquality().equals(other.extractedLinks, extractedLinks)) &&
            (identical(other.failedEpisodes, failedEpisodes) ||
                const DeepCollectionEquality().equals(other.failedEpisodes, failedEpisodes)) &&
            (identical(other.successfulDownloads, successfulDownloads) ||
                const DeepCollectionEquality().equals(other.successfulDownloads, successfulDownloads)) &&
            (identical(other.skippedDownloads, skippedDownloads) ||
                const DeepCollectionEquality().equals(other.skippedDownloads, skippedDownloads)) &&
            (identical(other.status, status) || const DeepCollectionEquality().equals(other.status, status)) &&
            (identical(other.hasError, hasError) || const DeepCollectionEquality().equals(other.hasError, hasError)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(other.createdAt, createdAt)) &&
            (identical(other.extractedItemInfo, extractedItemInfo) ||
                const DeepCollectionEquality().equals(other.extractedItemInfo, extractedItemInfo)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(crawlLinkId) ^
      const DeepCollectionEquality().hash(jobId) ^
      const DeepCollectionEquality().hash(crawlLinkRef) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(mediaName) ^
      const DeepCollectionEquality().hash(mediaFolder) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(thumbnailUrl) ^
      const DeepCollectionEquality().hash(downloadLinks) ^
      const DeepCollectionEquality().hash(extractedLinks) ^
      const DeepCollectionEquality().hash(failedEpisodes) ^
      const DeepCollectionEquality().hash(successfulDownloads) ^
      const DeepCollectionEquality().hash(skippedDownloads) ^
      const DeepCollectionEquality().hash(status) ^
      const DeepCollectionEquality().hash(hasError) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(extractedItemInfo) ^
      runtimeType.hashCode;
}

extension $IScheduledCrawlExtension on IScheduledCrawl {
  IScheduledCrawl copyWith({
    String? id,
    String? crawlLinkId,
    String? jobId,
    ICrawlLink? crawlLinkRef,
    String? name,
    String? mediaName,
    String? mediaFolder,
    String? url,
    String? thumbnailUrl,
    List<DownloadLink>? downloadLinks,
    List<DownloadLink>? extractedLinks,
    List<int>? failedEpisodes,
    int? successfulDownloads,
    int? skippedDownloads,
    enums.CrawlStatus? status,
    bool? hasError,
    DateTime? createdAt,
    dynamic extractedItemInfo,
  }) {
    return IScheduledCrawl(
      id: id ?? this.id,
      crawlLinkId: crawlLinkId ?? this.crawlLinkId,
      jobId: jobId ?? this.jobId,
      crawlLinkRef: crawlLinkRef ?? this.crawlLinkRef,
      name: name ?? this.name,
      mediaName: mediaName ?? this.mediaName,
      mediaFolder: mediaFolder ?? this.mediaFolder,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      downloadLinks: downloadLinks ?? this.downloadLinks,
      extractedLinks: extractedLinks ?? this.extractedLinks,
      failedEpisodes: failedEpisodes ?? this.failedEpisodes,
      successfulDownloads: successfulDownloads ?? this.successfulDownloads,
      skippedDownloads: skippedDownloads ?? this.skippedDownloads,
      status: status ?? this.status,
      hasError: hasError ?? this.hasError,
      createdAt: createdAt ?? this.createdAt,
      extractedItemInfo: extractedItemInfo ?? this.extractedItemInfo,
    );
  }

  IScheduledCrawl copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? crawlLinkId,
    Wrapped<String?>? jobId,
    Wrapped<ICrawlLink?>? crawlLinkRef,
    Wrapped<String?>? name,
    Wrapped<String?>? mediaName,
    Wrapped<String?>? mediaFolder,
    Wrapped<String?>? url,
    Wrapped<String?>? thumbnailUrl,
    Wrapped<List<DownloadLink>?>? downloadLinks,
    Wrapped<List<DownloadLink>?>? extractedLinks,
    Wrapped<List<int>?>? failedEpisodes,
    Wrapped<int?>? successfulDownloads,
    Wrapped<int?>? skippedDownloads,
    Wrapped<enums.CrawlStatus?>? status,
    Wrapped<bool?>? hasError,
    Wrapped<DateTime?>? createdAt,
    Wrapped<dynamic>? extractedItemInfo,
  }) {
    return IScheduledCrawl(
      id: (id != null ? id.value : this.id),
      crawlLinkId: (crawlLinkId != null ? crawlLinkId.value : this.crawlLinkId),
      jobId: (jobId != null ? jobId.value : this.jobId),
      crawlLinkRef: (crawlLinkRef != null ? crawlLinkRef.value : this.crawlLinkRef),
      name: (name != null ? name.value : this.name),
      mediaName: (mediaName != null ? mediaName.value : this.mediaName),
      mediaFolder: (mediaFolder != null ? mediaFolder.value : this.mediaFolder),
      url: (url != null ? url.value : this.url),
      thumbnailUrl: (thumbnailUrl != null ? thumbnailUrl.value : this.thumbnailUrl),
      downloadLinks: (downloadLinks != null ? downloadLinks.value : this.downloadLinks),
      extractedLinks: (extractedLinks != null ? extractedLinks.value : this.extractedLinks),
      failedEpisodes: (failedEpisodes != null ? failedEpisodes.value : this.failedEpisodes),
      successfulDownloads: (successfulDownloads != null ? successfulDownloads.value : this.successfulDownloads),
      skippedDownloads: (skippedDownloads != null ? skippedDownloads.value : this.skippedDownloads),
      status: (status != null ? status.value : this.status),
      hasError: (hasError != null ? hasError.value : this.hasError),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      extractedItemInfo: (extractedItemInfo != null ? extractedItemInfo.value : this.extractedItemInfo),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class DownloadLink {
  const DownloadLink({
    this.index,
    this.link,
    this.version,
    this.qualityLabel,
    this.quality,
    this.size,
    this.sizeUnit,
    this.fileHost,
    this.isFullSeason,
  });

  factory DownloadLink.fromJson(Map<String, dynamic> json) => _$DownloadLinkFromJson(json);

  static const toJsonFactory = _$DownloadLinkToJson;
  Map<String, dynamic> toJson() => _$DownloadLinkToJson(this);

  @JsonKey(name: 'index', includeIfNull: false)
  final int? index;
  @JsonKey(name: 'link', includeIfNull: false)
  final String? link;
  @JsonKey(name: 'version', includeIfNull: false)
  final String? version;
  @JsonKey(name: 'quality_label', includeIfNull: false)
  final String? qualityLabel;
  @JsonKey(
    name: 'quality',
    includeIfNull: false,
    toJson: mediaQualityNullableToJson,
    fromJson: mediaQualityNullableFromJson,
  )
  final enums.MediaQuality? quality;
  @JsonKey(name: 'size', includeIfNull: false)
  final double? size;
  @JsonKey(name: 'size_unit', includeIfNull: false)
  final String? sizeUnit;
  @JsonKey(name: 'file_host', includeIfNull: false)
  final String? fileHost;
  @JsonKey(name: 'is_full_season', includeIfNull: false)
  final bool? isFullSeason;
  static const fromJsonFactory = _$DownloadLinkFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DownloadLink &&
            (identical(other.index, index) || const DeepCollectionEquality().equals(other.index, index)) &&
            (identical(other.link, link) || const DeepCollectionEquality().equals(other.link, link)) &&
            (identical(other.version, version) || const DeepCollectionEquality().equals(other.version, version)) &&
            (identical(other.qualityLabel, qualityLabel) ||
                const DeepCollectionEquality().equals(other.qualityLabel, qualityLabel)) &&
            (identical(other.quality, quality) || const DeepCollectionEquality().equals(other.quality, quality)) &&
            (identical(other.size, size) || const DeepCollectionEquality().equals(other.size, size)) &&
            (identical(other.sizeUnit, sizeUnit) || const DeepCollectionEquality().equals(other.sizeUnit, sizeUnit)) &&
            (identical(other.fileHost, fileHost) || const DeepCollectionEquality().equals(other.fileHost, fileHost)) &&
            (identical(other.isFullSeason, isFullSeason) ||
                const DeepCollectionEquality().equals(other.isFullSeason, isFullSeason)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(index) ^
      const DeepCollectionEquality().hash(link) ^
      const DeepCollectionEquality().hash(version) ^
      const DeepCollectionEquality().hash(qualityLabel) ^
      const DeepCollectionEquality().hash(quality) ^
      const DeepCollectionEquality().hash(size) ^
      const DeepCollectionEquality().hash(sizeUnit) ^
      const DeepCollectionEquality().hash(fileHost) ^
      const DeepCollectionEquality().hash(isFullSeason) ^
      runtimeType.hashCode;
}

extension $DownloadLinkExtension on DownloadLink {
  DownloadLink copyWith({
    int? index,
    String? link,
    String? version,
    String? qualityLabel,
    enums.MediaQuality? quality,
    double? size,
    String? sizeUnit,
    String? fileHost,
    bool? isFullSeason,
  }) {
    return DownloadLink(
      index: index ?? this.index,
      link: link ?? this.link,
      version: version ?? this.version,
      qualityLabel: qualityLabel ?? this.qualityLabel,
      quality: quality ?? this.quality,
      size: size ?? this.size,
      sizeUnit: sizeUnit ?? this.sizeUnit,
      fileHost: fileHost ?? this.fileHost,
      isFullSeason: isFullSeason ?? this.isFullSeason,
    );
  }

  DownloadLink copyWithWrapped({
    Wrapped<int?>? index,
    Wrapped<String?>? link,
    Wrapped<String?>? version,
    Wrapped<String?>? qualityLabel,
    Wrapped<enums.MediaQuality?>? quality,
    Wrapped<double?>? size,
    Wrapped<String?>? sizeUnit,
    Wrapped<String?>? fileHost,
    Wrapped<bool?>? isFullSeason,
  }) {
    return DownloadLink(
      index: (index != null ? index.value : this.index),
      link: (link != null ? link.value : this.link),
      version: (version != null ? version.value : this.version),
      qualityLabel: (qualityLabel != null ? qualityLabel.value : this.qualityLabel),
      quality: (quality != null ? quality.value : this.quality),
      size: (size != null ? size.value : this.size),
      sizeUnit: (sizeUnit != null ? sizeUnit.value : this.sizeUnit),
      fileHost: (fileHost != null ? fileHost.value : this.fileHost),
      isFullSeason: (isFullSeason != null ? isFullSeason.value : this.isFullSeason),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class IExtractedItemInfo {
  const IExtractedItemInfo({
    this.provider,
    this.title,
    this.originalTitle,
    this.relativeUrl,
    this.version,
    this.providerId,
    this.season,
    this.airedEpisodesCount,
    this.totalEpisodesCount,
    this.seasonCount,
    this.quality,
    this.providerCategory,
    this.productionYear,
    this.category,
    this.downloadLinks,
    this.thumbnailUrl,
  });

  factory IExtractedItemInfo.fromJson(Map<String, dynamic> json) => _$IExtractedItemInfoFromJson(json);

  static const toJsonFactory = _$IExtractedItemInfoToJson;
  Map<String, dynamic> toJson() => _$IExtractedItemInfoToJson(this);

  @JsonKey(name: 'provider', includeIfNull: false)
  final IProvider? provider;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'originalTitle', includeIfNull: false)
  final String? originalTitle;
  @JsonKey(name: 'relativeUrl', includeIfNull: false)
  final String? relativeUrl;
  @JsonKey(name: 'version', includeIfNull: false)
  final String? version;
  @JsonKey(name: 'providerId', includeIfNull: false)
  final String? providerId;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'airedEpisodesCount', includeIfNull: false)
  final int? airedEpisodesCount;
  @JsonKey(name: 'totalEpisodesCount', includeIfNull: false)
  final int? totalEpisodesCount;
  @JsonKey(name: 'seasonCount', includeIfNull: false)
  final int? seasonCount;
  @JsonKey(name: 'quality', includeIfNull: false)
  final String? quality;
  @JsonKey(name: 'providerCategory', includeIfNull: false)
  final String? providerCategory;
  @JsonKey(name: 'productionYear', includeIfNull: false)
  final int? productionYear;
  @JsonKey(
    name: 'category',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? category;
  @JsonKey(name: 'downloadLinks', includeIfNull: false, defaultValue: <DownloadLink>[])
  final List<DownloadLink>? downloadLinks;
  @JsonKey(name: 'thumbnailUrl', includeIfNull: false)
  final String? thumbnailUrl;
  static const fromJsonFactory = _$IExtractedItemInfoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is IExtractedItemInfo &&
            (identical(other.provider, provider) || const DeepCollectionEquality().equals(other.provider, provider)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.originalTitle, originalTitle) ||
                const DeepCollectionEquality().equals(other.originalTitle, originalTitle)) &&
            (identical(other.relativeUrl, relativeUrl) ||
                const DeepCollectionEquality().equals(other.relativeUrl, relativeUrl)) &&
            (identical(other.version, version) || const DeepCollectionEquality().equals(other.version, version)) &&
            (identical(other.providerId, providerId) ||
                const DeepCollectionEquality().equals(other.providerId, providerId)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.airedEpisodesCount, airedEpisodesCount) ||
                const DeepCollectionEquality().equals(other.airedEpisodesCount, airedEpisodesCount)) &&
            (identical(other.totalEpisodesCount, totalEpisodesCount) ||
                const DeepCollectionEquality().equals(other.totalEpisodesCount, totalEpisodesCount)) &&
            (identical(other.seasonCount, seasonCount) ||
                const DeepCollectionEquality().equals(other.seasonCount, seasonCount)) &&
            (identical(other.quality, quality) || const DeepCollectionEquality().equals(other.quality, quality)) &&
            (identical(other.providerCategory, providerCategory) ||
                const DeepCollectionEquality().equals(other.providerCategory, providerCategory)) &&
            (identical(other.productionYear, productionYear) ||
                const DeepCollectionEquality().equals(other.productionYear, productionYear)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.downloadLinks, downloadLinks) ||
                const DeepCollectionEquality().equals(other.downloadLinks, downloadLinks)) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                const DeepCollectionEquality().equals(other.thumbnailUrl, thumbnailUrl)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(provider) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(originalTitle) ^
      const DeepCollectionEquality().hash(relativeUrl) ^
      const DeepCollectionEquality().hash(version) ^
      const DeepCollectionEquality().hash(providerId) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(airedEpisodesCount) ^
      const DeepCollectionEquality().hash(totalEpisodesCount) ^
      const DeepCollectionEquality().hash(seasonCount) ^
      const DeepCollectionEquality().hash(quality) ^
      const DeepCollectionEquality().hash(providerCategory) ^
      const DeepCollectionEquality().hash(productionYear) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(downloadLinks) ^
      const DeepCollectionEquality().hash(thumbnailUrl) ^
      runtimeType.hashCode;
}

extension $IExtractedItemInfoExtension on IExtractedItemInfo {
  IExtractedItemInfo copyWith({
    IProvider? provider,
    String? title,
    String? originalTitle,
    String? relativeUrl,
    String? version,
    String? providerId,
    int? season,
    int? airedEpisodesCount,
    int? totalEpisodesCount,
    int? seasonCount,
    String? quality,
    String? providerCategory,
    int? productionYear,
    enums.MediaCategory? category,
    List<DownloadLink>? downloadLinks,
    String? thumbnailUrl,
  }) {
    return IExtractedItemInfo(
      provider: provider ?? this.provider,
      title: title ?? this.title,
      originalTitle: originalTitle ?? this.originalTitle,
      relativeUrl: relativeUrl ?? this.relativeUrl,
      version: version ?? this.version,
      providerId: providerId ?? this.providerId,
      season: season ?? this.season,
      airedEpisodesCount: airedEpisodesCount ?? this.airedEpisodesCount,
      totalEpisodesCount: totalEpisodesCount ?? this.totalEpisodesCount,
      seasonCount: seasonCount ?? this.seasonCount,
      quality: quality ?? this.quality,
      providerCategory: providerCategory ?? this.providerCategory,
      productionYear: productionYear ?? this.productionYear,
      category: category ?? this.category,
      downloadLinks: downloadLinks ?? this.downloadLinks,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
    );
  }

  IExtractedItemInfo copyWithWrapped({
    Wrapped<IProvider?>? provider,
    Wrapped<String?>? title,
    Wrapped<String?>? originalTitle,
    Wrapped<String?>? relativeUrl,
    Wrapped<String?>? version,
    Wrapped<String?>? providerId,
    Wrapped<int?>? season,
    Wrapped<int?>? airedEpisodesCount,
    Wrapped<int?>? totalEpisodesCount,
    Wrapped<int?>? seasonCount,
    Wrapped<String?>? quality,
    Wrapped<String?>? providerCategory,
    Wrapped<int?>? productionYear,
    Wrapped<enums.MediaCategory?>? category,
    Wrapped<List<DownloadLink>?>? downloadLinks,
    Wrapped<String?>? thumbnailUrl,
  }) {
    return IExtractedItemInfo(
      provider: (provider != null ? provider.value : this.provider),
      title: (title != null ? title.value : this.title),
      originalTitle: (originalTitle != null ? originalTitle.value : this.originalTitle),
      relativeUrl: (relativeUrl != null ? relativeUrl.value : this.relativeUrl),
      version: (version != null ? version.value : this.version),
      providerId: (providerId != null ? providerId.value : this.providerId),
      season: (season != null ? season.value : this.season),
      airedEpisodesCount: (airedEpisodesCount != null ? airedEpisodesCount.value : this.airedEpisodesCount),
      totalEpisodesCount: (totalEpisodesCount != null ? totalEpisodesCount.value : this.totalEpisodesCount),
      seasonCount: (seasonCount != null ? seasonCount.value : this.seasonCount),
      quality: (quality != null ? quality.value : this.quality),
      providerCategory: (providerCategory != null ? providerCategory.value : this.providerCategory),
      productionYear: (productionYear != null ? productionYear.value : this.productionYear),
      category: (category != null ? category.value : this.category),
      downloadLinks: (downloadLinks != null ? downloadLinks.value : this.downloadLinks),
      thumbnailUrl: (thumbnailUrl != null ? thumbnailUrl.value : this.thumbnailUrl),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateProviderRequest {
  const UpdateProviderRequest({
    this.displayName,
    this.url,
    this.enabled,
    this.searchEnabled,
    this.isManuallyDisabled,
    this.allowed,
    this.tvCountries,
  });

  factory UpdateProviderRequest.fromJson(Map<String, dynamic> json) => _$UpdateProviderRequestFromJson(json);

  static const toJsonFactory = _$UpdateProviderRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateProviderRequestToJson(this);

  @JsonKey(name: 'displayName', includeIfNull: false)
  final String? displayName;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'enabled', includeIfNull: false)
  final bool? enabled;
  @JsonKey(name: 'searchEnabled', includeIfNull: false)
  final bool? searchEnabled;
  @JsonKey(name: 'isManuallyDisabled', includeIfNull: false)
  final bool? isManuallyDisabled;
  @JsonKey(name: 'allowed', includeIfNull: false)
  final dynamic allowed;
  @JsonKey(name: 'tvCountries', includeIfNull: false, defaultValue: <String>[])
  final List<String>? tvCountries;
  static const fromJsonFactory = _$UpdateProviderRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateProviderRequest &&
            (identical(other.displayName, displayName) ||
                const DeepCollectionEquality().equals(other.displayName, displayName)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.enabled, enabled) || const DeepCollectionEquality().equals(other.enabled, enabled)) &&
            (identical(other.searchEnabled, searchEnabled) ||
                const DeepCollectionEquality().equals(other.searchEnabled, searchEnabled)) &&
            (identical(other.isManuallyDisabled, isManuallyDisabled) ||
                const DeepCollectionEquality().equals(other.isManuallyDisabled, isManuallyDisabled)) &&
            (identical(other.allowed, allowed) || const DeepCollectionEquality().equals(other.allowed, allowed)) &&
            (identical(other.tvCountries, tvCountries) ||
                const DeepCollectionEquality().equals(other.tvCountries, tvCountries)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(displayName) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(enabled) ^
      const DeepCollectionEquality().hash(searchEnabled) ^
      const DeepCollectionEquality().hash(isManuallyDisabled) ^
      const DeepCollectionEquality().hash(allowed) ^
      const DeepCollectionEquality().hash(tvCountries) ^
      runtimeType.hashCode;
}

extension $UpdateProviderRequestExtension on UpdateProviderRequest {
  UpdateProviderRequest copyWith({
    String? displayName,
    String? url,
    bool? enabled,
    bool? searchEnabled,
    bool? isManuallyDisabled,
    dynamic allowed,
    List<String>? tvCountries,
  }) {
    return UpdateProviderRequest(
      displayName: displayName ?? this.displayName,
      url: url ?? this.url,
      enabled: enabled ?? this.enabled,
      searchEnabled: searchEnabled ?? this.searchEnabled,
      isManuallyDisabled: isManuallyDisabled ?? this.isManuallyDisabled,
      allowed: allowed ?? this.allowed,
      tvCountries: tvCountries ?? this.tvCountries,
    );
  }

  UpdateProviderRequest copyWithWrapped({
    Wrapped<String?>? displayName,
    Wrapped<String?>? url,
    Wrapped<bool?>? enabled,
    Wrapped<bool?>? searchEnabled,
    Wrapped<bool?>? isManuallyDisabled,
    Wrapped<dynamic>? allowed,
    Wrapped<List<String>?>? tvCountries,
  }) {
    return UpdateProviderRequest(
      displayName: (displayName != null ? displayName.value : this.displayName),
      url: (url != null ? url.value : this.url),
      enabled: (enabled != null ? enabled.value : this.enabled),
      searchEnabled: (searchEnabled != null ? searchEnabled.value : this.searchEnabled),
      isManuallyDisabled: (isManuallyDisabled != null ? isManuallyDisabled.value : this.isManuallyDisabled),
      allowed: (allowed != null ? allowed.value : this.allowed),
      tvCountries: (tvCountries != null ? tvCountries.value : this.tvCountries),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ISearchFilter {
  const ISearchFilter({this.label, this.name, this.value, this.valueLabel, this.options});

  factory ISearchFilter.fromJson(Map<String, dynamic> json) => _$ISearchFilterFromJson(json);

  static const toJsonFactory = _$ISearchFilterToJson;
  Map<String, dynamic> toJson() => _$ISearchFilterToJson(this);

  @JsonKey(name: 'label', includeIfNull: false)
  final String? label;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'value', includeIfNull: false)
  final String? value;
  @JsonKey(name: 'valueLabel', includeIfNull: false)
  final String? valueLabel;
  @JsonKey(name: 'options', includeIfNull: false, defaultValue: <ISearchFilterOption>[])
  final List<ISearchFilterOption>? options;
  static const fromJsonFactory = _$ISearchFilterFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ISearchFilter &&
            (identical(other.label, label) || const DeepCollectionEquality().equals(other.label, label)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.value, value) || const DeepCollectionEquality().equals(other.value, value)) &&
            (identical(other.valueLabel, valueLabel) ||
                const DeepCollectionEquality().equals(other.valueLabel, valueLabel)) &&
            (identical(other.options, options) || const DeepCollectionEquality().equals(other.options, options)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(label) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(value) ^
      const DeepCollectionEquality().hash(valueLabel) ^
      const DeepCollectionEquality().hash(options) ^
      runtimeType.hashCode;
}

extension $ISearchFilterExtension on ISearchFilter {
  ISearchFilter copyWith({
    String? label,
    String? name,
    String? value,
    String? valueLabel,
    List<ISearchFilterOption>? options,
  }) {
    return ISearchFilter(
      label: label ?? this.label,
      name: name ?? this.name,
      value: value ?? this.value,
      valueLabel: valueLabel ?? this.valueLabel,
      options: options ?? this.options,
    );
  }

  ISearchFilter copyWithWrapped({
    Wrapped<String?>? label,
    Wrapped<String?>? name,
    Wrapped<String?>? value,
    Wrapped<String?>? valueLabel,
    Wrapped<List<ISearchFilterOption>?>? options,
  }) {
    return ISearchFilter(
      label: (label != null ? label.value : this.label),
      name: (name != null ? name.value : this.name),
      value: (value != null ? value.value : this.value),
      valueLabel: (valueLabel != null ? valueLabel.value : this.valueLabel),
      options: (options != null ? options.value : this.options),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ISearchFilterOption {
  const ISearchFilterOption({this.label, this.value});

  factory ISearchFilterOption.fromJson(Map<String, dynamic> json) => _$ISearchFilterOptionFromJson(json);

  static const toJsonFactory = _$ISearchFilterOptionToJson;
  Map<String, dynamic> toJson() => _$ISearchFilterOptionToJson(this);

  @JsonKey(name: 'label', includeIfNull: false)
  final String? label;
  @JsonKey(name: 'value', includeIfNull: false)
  final String? value;
  static const fromJsonFactory = _$ISearchFilterOptionFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ISearchFilterOption &&
            (identical(other.label, label) || const DeepCollectionEquality().equals(other.label, label)) &&
            (identical(other.value, value) || const DeepCollectionEquality().equals(other.value, value)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(label) ^ const DeepCollectionEquality().hash(value) ^ runtimeType.hashCode;
}

extension $ISearchFilterOptionExtension on ISearchFilterOption {
  ISearchFilterOption copyWith({String? label, String? value}) {
    return ISearchFilterOption(label: label ?? this.label, value: value ?? this.value);
  }

  ISearchFilterOption copyWithWrapped({Wrapped<String?>? label, Wrapped<String?>? value}) {
    return ISearchFilterOption(
      label: (label != null ? label.value : this.label),
      value: (value != null ? value.value : this.value),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class PaginatedResponseOfProviderSearchItemDto {
  const PaginatedResponseOfProviderSearchItemDto({
    this.currentPage,
    this.totalPages,
    this.pageSize,
    this.totalCount,
    this.items,
  });

  factory PaginatedResponseOfProviderSearchItemDto.fromJson(Map<String, dynamic> json) =>
      _$PaginatedResponseOfProviderSearchItemDtoFromJson(json);

  static const toJsonFactory = _$PaginatedResponseOfProviderSearchItemDtoToJson;
  Map<String, dynamic> toJson() => _$PaginatedResponseOfProviderSearchItemDtoToJson(this);

  @JsonKey(name: 'currentPage', includeIfNull: false)
  final int? currentPage;
  @JsonKey(name: 'totalPages', includeIfNull: false)
  final int? totalPages;
  @JsonKey(name: 'pageSize', includeIfNull: false)
  final int? pageSize;
  @JsonKey(name: 'totalCount', includeIfNull: false)
  final int? totalCount;
  @JsonKey(name: 'items', includeIfNull: false, defaultValue: <ProviderSearchItemDto>[])
  final List<ProviderSearchItemDto>? items;
  static const fromJsonFactory = _$PaginatedResponseOfProviderSearchItemDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is PaginatedResponseOfProviderSearchItemDto &&
            (identical(other.currentPage, currentPage) ||
                const DeepCollectionEquality().equals(other.currentPage, currentPage)) &&
            (identical(other.totalPages, totalPages) ||
                const DeepCollectionEquality().equals(other.totalPages, totalPages)) &&
            (identical(other.pageSize, pageSize) || const DeepCollectionEquality().equals(other.pageSize, pageSize)) &&
            (identical(other.totalCount, totalCount) ||
                const DeepCollectionEquality().equals(other.totalCount, totalCount)) &&
            (identical(other.items, items) || const DeepCollectionEquality().equals(other.items, items)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(currentPage) ^
      const DeepCollectionEquality().hash(totalPages) ^
      const DeepCollectionEquality().hash(pageSize) ^
      const DeepCollectionEquality().hash(totalCount) ^
      const DeepCollectionEquality().hash(items) ^
      runtimeType.hashCode;
}

extension $PaginatedResponseOfProviderSearchItemDtoExtension on PaginatedResponseOfProviderSearchItemDto {
  PaginatedResponseOfProviderSearchItemDto copyWith({
    int? currentPage,
    int? totalPages,
    int? pageSize,
    int? totalCount,
    List<ProviderSearchItemDto>? items,
  }) {
    return PaginatedResponseOfProviderSearchItemDto(
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      pageSize: pageSize ?? this.pageSize,
      totalCount: totalCount ?? this.totalCount,
      items: items ?? this.items,
    );
  }

  PaginatedResponseOfProviderSearchItemDto copyWithWrapped({
    Wrapped<int?>? currentPage,
    Wrapped<int?>? totalPages,
    Wrapped<int?>? pageSize,
    Wrapped<int?>? totalCount,
    Wrapped<List<ProviderSearchItemDto>?>? items,
  }) {
    return PaginatedResponseOfProviderSearchItemDto(
      currentPage: (currentPage != null ? currentPage.value : this.currentPage),
      totalPages: (totalPages != null ? totalPages.value : this.totalPages),
      pageSize: (pageSize != null ? pageSize.value : this.pageSize),
      totalCount: (totalCount != null ? totalCount.value : this.totalCount),
      items: (items != null ? items.value : this.items),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ProviderSearchItemDto {
  const ProviderSearchItemDto({
    this.title,
    this.description,
    this.url,
    this.thumbnailUrl,
    this.season,
    this.quality,
    this.language,
    this.year,
    this.score,
  });

  factory ProviderSearchItemDto.fromJson(Map<String, dynamic> json) => _$ProviderSearchItemDtoFromJson(json);

  static const toJsonFactory = _$ProviderSearchItemDtoToJson;
  Map<String, dynamic> toJson() => _$ProviderSearchItemDtoToJson(this);

  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'description', includeIfNull: false)
  final String? description;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'thumbnailUrl', includeIfNull: false)
  final String? thumbnailUrl;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'quality', includeIfNull: false)
  final String? quality;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'year', includeIfNull: false)
  final int? year;
  @JsonKey(name: 'score', includeIfNull: false)
  final double? score;
  static const fromJsonFactory = _$ProviderSearchItemDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ProviderSearchItemDto &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.description, description) ||
                const DeepCollectionEquality().equals(other.description, description)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                const DeepCollectionEquality().equals(other.thumbnailUrl, thumbnailUrl)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.quality, quality) || const DeepCollectionEquality().equals(other.quality, quality)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.year, year) || const DeepCollectionEquality().equals(other.year, year)) &&
            (identical(other.score, score) || const DeepCollectionEquality().equals(other.score, score)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(description) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(thumbnailUrl) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(quality) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(year) ^
      const DeepCollectionEquality().hash(score) ^
      runtimeType.hashCode;
}

extension $ProviderSearchItemDtoExtension on ProviderSearchItemDto {
  ProviderSearchItemDto copyWith({
    String? title,
    String? description,
    String? url,
    String? thumbnailUrl,
    int? season,
    String? quality,
    String? language,
    int? year,
    double? score,
  }) {
    return ProviderSearchItemDto(
      title: title ?? this.title,
      description: description ?? this.description,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      season: season ?? this.season,
      quality: quality ?? this.quality,
      language: language ?? this.language,
      year: year ?? this.year,
      score: score ?? this.score,
    );
  }

  ProviderSearchItemDto copyWithWrapped({
    Wrapped<String?>? title,
    Wrapped<String?>? description,
    Wrapped<String?>? url,
    Wrapped<String?>? thumbnailUrl,
    Wrapped<int?>? season,
    Wrapped<String?>? quality,
    Wrapped<String?>? language,
    Wrapped<int?>? year,
    Wrapped<double?>? score,
  }) {
    return ProviderSearchItemDto(
      title: (title != null ? title.value : this.title),
      description: (description != null ? description.value : this.description),
      url: (url != null ? url.value : this.url),
      thumbnailUrl: (thumbnailUrl != null ? thumbnailUrl.value : this.thumbnailUrl),
      season: (season != null ? season.value : this.season),
      quality: (quality != null ? quality.value : this.quality),
      language: (language != null ? language.value : this.language),
      year: (year != null ? year.value : this.year),
      score: (score != null ? score.value : this.score),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiMediaSearchRequest {
  const ApiMediaSearchRequest({
    this.filters,
    this.page,
    this.pageSize,
    this.query,
    this.category,
    this.exactMatch,
    this.minScore,
  });

  factory ApiMediaSearchRequest.fromJson(Map<String, dynamic> json) => _$ApiMediaSearchRequestFromJson(json);

  static const toJsonFactory = _$ApiMediaSearchRequestToJson;
  Map<String, dynamic> toJson() => _$ApiMediaSearchRequestToJson(this);

  @JsonKey(name: 'filters', includeIfNull: false, defaultValue: <SearchFilter>[])
  final List<SearchFilter>? filters;
  @JsonKey(name: 'page', includeIfNull: false)
  final int? page;
  @JsonKey(name: 'pageSize', includeIfNull: false)
  final int? pageSize;
  @JsonKey(name: 'query', includeIfNull: false)
  final String? query;
  @JsonKey(
    name: 'category',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? category;
  @JsonKey(name: 'exactMatch', includeIfNull: false)
  final bool? exactMatch;
  @JsonKey(name: 'minScore', includeIfNull: false)
  final double? minScore;
  static const fromJsonFactory = _$ApiMediaSearchRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiMediaSearchRequest &&
            (identical(other.filters, filters) || const DeepCollectionEquality().equals(other.filters, filters)) &&
            (identical(other.page, page) || const DeepCollectionEquality().equals(other.page, page)) &&
            (identical(other.pageSize, pageSize) || const DeepCollectionEquality().equals(other.pageSize, pageSize)) &&
            (identical(other.query, query) || const DeepCollectionEquality().equals(other.query, query)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.exactMatch, exactMatch) ||
                const DeepCollectionEquality().equals(other.exactMatch, exactMatch)) &&
            (identical(other.minScore, minScore) || const DeepCollectionEquality().equals(other.minScore, minScore)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(filters) ^
      const DeepCollectionEquality().hash(page) ^
      const DeepCollectionEquality().hash(pageSize) ^
      const DeepCollectionEquality().hash(query) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(exactMatch) ^
      const DeepCollectionEquality().hash(minScore) ^
      runtimeType.hashCode;
}

extension $ApiMediaSearchRequestExtension on ApiMediaSearchRequest {
  ApiMediaSearchRequest copyWith({
    List<SearchFilter>? filters,
    int? page,
    int? pageSize,
    String? query,
    enums.MediaCategory? category,
    bool? exactMatch,
    double? minScore,
  }) {
    return ApiMediaSearchRequest(
      filters: filters ?? this.filters,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      query: query ?? this.query,
      category: category ?? this.category,
      exactMatch: exactMatch ?? this.exactMatch,
      minScore: minScore ?? this.minScore,
    );
  }

  ApiMediaSearchRequest copyWithWrapped({
    Wrapped<List<SearchFilter>?>? filters,
    Wrapped<int?>? page,
    Wrapped<int?>? pageSize,
    Wrapped<String?>? query,
    Wrapped<enums.MediaCategory?>? category,
    Wrapped<bool?>? exactMatch,
    Wrapped<double?>? minScore,
  }) {
    return ApiMediaSearchRequest(
      filters: (filters != null ? filters.value : this.filters),
      page: (page != null ? page.value : this.page),
      pageSize: (pageSize != null ? pageSize.value : this.pageSize),
      query: (query != null ? query.value : this.query),
      category: (category != null ? category.value : this.category),
      exactMatch: (exactMatch != null ? exactMatch.value : this.exactMatch),
      minScore: (minScore != null ? minScore.value : this.minScore),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SearchFilter {
  const SearchFilter({this.label, this.name, this.value, this.valueLabel, this.options});

  factory SearchFilter.fromJson(Map<String, dynamic> json) => _$SearchFilterFromJson(json);

  static const toJsonFactory = _$SearchFilterToJson;
  Map<String, dynamic> toJson() => _$SearchFilterToJson(this);

  @JsonKey(name: 'label', includeIfNull: false)
  final String? label;
  @JsonKey(name: 'name', includeIfNull: false)
  final String? name;
  @JsonKey(name: 'value', includeIfNull: false)
  final String? value;
  @JsonKey(name: 'valueLabel', includeIfNull: false)
  final String? valueLabel;
  @JsonKey(name: 'options', includeIfNull: false, defaultValue: <ISearchFilterOption>[])
  final List<ISearchFilterOption>? options;
  static const fromJsonFactory = _$SearchFilterFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SearchFilter &&
            (identical(other.label, label) || const DeepCollectionEquality().equals(other.label, label)) &&
            (identical(other.name, name) || const DeepCollectionEquality().equals(other.name, name)) &&
            (identical(other.value, value) || const DeepCollectionEquality().equals(other.value, value)) &&
            (identical(other.valueLabel, valueLabel) ||
                const DeepCollectionEquality().equals(other.valueLabel, valueLabel)) &&
            (identical(other.options, options) || const DeepCollectionEquality().equals(other.options, options)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(label) ^
      const DeepCollectionEquality().hash(name) ^
      const DeepCollectionEquality().hash(value) ^
      const DeepCollectionEquality().hash(valueLabel) ^
      const DeepCollectionEquality().hash(options) ^
      runtimeType.hashCode;
}

extension $SearchFilterExtension on SearchFilter {
  SearchFilter copyWith({
    String? label,
    String? name,
    String? value,
    String? valueLabel,
    List<ISearchFilterOption>? options,
  }) {
    return SearchFilter(
      label: label ?? this.label,
      name: name ?? this.name,
      value: value ?? this.value,
      valueLabel: valueLabel ?? this.valueLabel,
      options: options ?? this.options,
    );
  }

  SearchFilter copyWithWrapped({
    Wrapped<String?>? label,
    Wrapped<String?>? name,
    Wrapped<String?>? value,
    Wrapped<String?>? valueLabel,
    Wrapped<List<ISearchFilterOption>?>? options,
  }) {
    return SearchFilter(
      label: (label != null ? label.value : this.label),
      name: (name != null ? name.value : this.name),
      value: (value != null ? value.value : this.value),
      valueLabel: (valueLabel != null ? valueLabel.value : this.valueLabel),
      options: (options != null ? options.value : this.options),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class MediaSearchRequest {
  const MediaSearchRequest({this.query, this.category, this.exactMatch, this.minScore});

  factory MediaSearchRequest.fromJson(Map<String, dynamic> json) => _$MediaSearchRequestFromJson(json);

  static const toJsonFactory = _$MediaSearchRequestToJson;
  Map<String, dynamic> toJson() => _$MediaSearchRequestToJson(this);

  @JsonKey(name: 'query', includeIfNull: false)
  final String? query;
  @JsonKey(
    name: 'category',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? category;
  @JsonKey(name: 'exactMatch', includeIfNull: false)
  final bool? exactMatch;
  @JsonKey(name: 'minScore', includeIfNull: false)
  final double? minScore;
  static const fromJsonFactory = _$MediaSearchRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MediaSearchRequest &&
            (identical(other.query, query) || const DeepCollectionEquality().equals(other.query, query)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.exactMatch, exactMatch) ||
                const DeepCollectionEquality().equals(other.exactMatch, exactMatch)) &&
            (identical(other.minScore, minScore) || const DeepCollectionEquality().equals(other.minScore, minScore)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(query) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(exactMatch) ^
      const DeepCollectionEquality().hash(minScore) ^
      runtimeType.hashCode;
}

extension $MediaSearchRequestExtension on MediaSearchRequest {
  MediaSearchRequest copyWith({String? query, enums.MediaCategory? category, bool? exactMatch, double? minScore}) {
    return MediaSearchRequest(
      query: query ?? this.query,
      category: category ?? this.category,
      exactMatch: exactMatch ?? this.exactMatch,
      minScore: minScore ?? this.minScore,
    );
  }

  MediaSearchRequest copyWithWrapped({
    Wrapped<String?>? query,
    Wrapped<enums.MediaCategory?>? category,
    Wrapped<bool?>? exactMatch,
    Wrapped<double?>? minScore,
  }) {
    return MediaSearchRequest(
      query: (query != null ? query.value : this.query),
      category: (category != null ? category.value : this.category),
      exactMatch: (exactMatch != null ? exactMatch.value : this.exactMatch),
      minScore: (minScore != null ? minScore.value : this.minScore),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class LiveTvSourceResult {
  const LiveTvSourceResult({this.baseUrl, this.countries, this.fromDatabase});

  factory LiveTvSourceResult.fromJson(Map<String, dynamic> json) => _$LiveTvSourceResultFromJson(json);

  static const toJsonFactory = _$LiveTvSourceResultToJson;
  Map<String, dynamic> toJson() => _$LiveTvSourceResultToJson(this);

  @JsonKey(name: 'baseUrl', includeIfNull: false)
  final String? baseUrl;
  @JsonKey(name: 'countries', includeIfNull: false, defaultValue: <String>[])
  final List<String>? countries;
  @JsonKey(name: 'fromDatabase', includeIfNull: false)
  final bool? fromDatabase;
  static const fromJsonFactory = _$LiveTvSourceResultFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is LiveTvSourceResult &&
            (identical(other.baseUrl, baseUrl) || const DeepCollectionEquality().equals(other.baseUrl, baseUrl)) &&
            (identical(other.countries, countries) ||
                const DeepCollectionEquality().equals(other.countries, countries)) &&
            (identical(other.fromDatabase, fromDatabase) ||
                const DeepCollectionEquality().equals(other.fromDatabase, fromDatabase)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(baseUrl) ^
      const DeepCollectionEquality().hash(countries) ^
      const DeepCollectionEquality().hash(fromDatabase) ^
      runtimeType.hashCode;
}

extension $LiveTvSourceResultExtension on LiveTvSourceResult {
  LiveTvSourceResult copyWith({String? baseUrl, List<String>? countries, bool? fromDatabase}) {
    return LiveTvSourceResult(
      baseUrl: baseUrl ?? this.baseUrl,
      countries: countries ?? this.countries,
      fromDatabase: fromDatabase ?? this.fromDatabase,
    );
  }

  LiveTvSourceResult copyWithWrapped({
    Wrapped<String?>? baseUrl,
    Wrapped<List<String>?>? countries,
    Wrapped<bool?>? fromDatabase,
  }) {
    return LiveTvSourceResult(
      baseUrl: (baseUrl != null ? baseUrl.value : this.baseUrl),
      countries: (countries != null ? countries.value : this.countries),
      fromDatabase: (fromDatabase != null ? fromDatabase.value : this.fromDatabase),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class UpdateLiveTvSourceRequest {
  const UpdateLiveTvSourceRequest({this.baseUrl, this.countries});

  factory UpdateLiveTvSourceRequest.fromJson(Map<String, dynamic> json) => _$UpdateLiveTvSourceRequestFromJson(json);

  static const toJsonFactory = _$UpdateLiveTvSourceRequestToJson;
  Map<String, dynamic> toJson() => _$UpdateLiveTvSourceRequestToJson(this);

  @JsonKey(name: 'baseUrl', includeIfNull: false)
  final String? baseUrl;
  @JsonKey(name: 'countries', includeIfNull: false, defaultValue: <String>[])
  final List<String>? countries;
  static const fromJsonFactory = _$UpdateLiveTvSourceRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UpdateLiveTvSourceRequest &&
            (identical(other.baseUrl, baseUrl) || const DeepCollectionEquality().equals(other.baseUrl, baseUrl)) &&
            (identical(other.countries, countries) ||
                const DeepCollectionEquality().equals(other.countries, countries)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(baseUrl) ^
      const DeepCollectionEquality().hash(countries) ^
      runtimeType.hashCode;
}

extension $UpdateLiveTvSourceRequestExtension on UpdateLiveTvSourceRequest {
  UpdateLiveTvSourceRequest copyWith({String? baseUrl, List<String>? countries}) {
    return UpdateLiveTvSourceRequest(baseUrl: baseUrl ?? this.baseUrl, countries: countries ?? this.countries);
  }

  UpdateLiveTvSourceRequest copyWithWrapped({Wrapped<String?>? baseUrl, Wrapped<List<String>?>? countries}) {
    return UpdateLiveTvSourceRequest(
      baseUrl: (baseUrl != null ? baseUrl.value : this.baseUrl),
      countries: (countries != null ? countries.value : this.countries),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ReadyNotificationDto {
  const ReadyNotificationDto({
    this.id,
    this.kind,
    this.crawlLinkId,
    this.jellyfinItemId,
    this.seriesId,
    this.title,
    this.seasonNumber,
    this.episodeNumbers,
    this.bookUnits,
    this.language,
    this.createdAt,
  });

  factory ReadyNotificationDto.fromJson(Map<String, dynamic> json) => _$ReadyNotificationDtoFromJson(json);

  static const toJsonFactory = _$ReadyNotificationDtoToJson;
  Map<String, dynamic> toJson() => _$ReadyNotificationDtoToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final int? id;
  @JsonKey(
    name: 'kind',
    includeIfNull: false,
    toJson: readyNotificationKindNullableToJson,
    fromJson: readyNotificationKindNullableFromJson,
  )
  final enums.ReadyNotificationKind? kind;
  @JsonKey(name: 'crawlLinkId', includeIfNull: false)
  final String? crawlLinkId;
  @JsonKey(name: 'jellyfinItemId', includeIfNull: false)
  final String? jellyfinItemId;
  @JsonKey(name: 'seriesId', includeIfNull: false)
  final String? seriesId;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'seasonNumber', includeIfNull: false)
  final int? seasonNumber;
  @JsonKey(name: 'episodeNumbers', includeIfNull: false, defaultValue: <int>[])
  final List<int>? episodeNumbers;
  @JsonKey(name: 'bookUnits', includeIfNull: false, defaultValue: <String>[])
  final List<String>? bookUnits;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'createdAt', includeIfNull: false)
  final DateTime? createdAt;
  static const fromJsonFactory = _$ReadyNotificationDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReadyNotificationDto &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.kind, kind) || const DeepCollectionEquality().equals(other.kind, kind)) &&
            (identical(other.crawlLinkId, crawlLinkId) ||
                const DeepCollectionEquality().equals(other.crawlLinkId, crawlLinkId)) &&
            (identical(other.jellyfinItemId, jellyfinItemId) ||
                const DeepCollectionEquality().equals(other.jellyfinItemId, jellyfinItemId)) &&
            (identical(other.seriesId, seriesId) || const DeepCollectionEquality().equals(other.seriesId, seriesId)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.seasonNumber, seasonNumber) ||
                const DeepCollectionEquality().equals(other.seasonNumber, seasonNumber)) &&
            (identical(other.episodeNumbers, episodeNumbers) ||
                const DeepCollectionEquality().equals(other.episodeNumbers, episodeNumbers)) &&
            (identical(other.bookUnits, bookUnits) ||
                const DeepCollectionEquality().equals(other.bookUnits, bookUnits)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(other.createdAt, createdAt)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(kind) ^
      const DeepCollectionEquality().hash(crawlLinkId) ^
      const DeepCollectionEquality().hash(jellyfinItemId) ^
      const DeepCollectionEquality().hash(seriesId) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(seasonNumber) ^
      const DeepCollectionEquality().hash(episodeNumbers) ^
      const DeepCollectionEquality().hash(bookUnits) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(createdAt) ^
      runtimeType.hashCode;
}

extension $ReadyNotificationDtoExtension on ReadyNotificationDto {
  ReadyNotificationDto copyWith({
    int? id,
    enums.ReadyNotificationKind? kind,
    String? crawlLinkId,
    String? jellyfinItemId,
    String? seriesId,
    String? title,
    int? seasonNumber,
    List<int>? episodeNumbers,
    List<String>? bookUnits,
    String? language,
    DateTime? createdAt,
  }) {
    return ReadyNotificationDto(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      crawlLinkId: crawlLinkId ?? this.crawlLinkId,
      jellyfinItemId: jellyfinItemId ?? this.jellyfinItemId,
      seriesId: seriesId ?? this.seriesId,
      title: title ?? this.title,
      seasonNumber: seasonNumber ?? this.seasonNumber,
      episodeNumbers: episodeNumbers ?? this.episodeNumbers,
      bookUnits: bookUnits ?? this.bookUnits,
      language: language ?? this.language,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  ReadyNotificationDto copyWithWrapped({
    Wrapped<int?>? id,
    Wrapped<enums.ReadyNotificationKind?>? kind,
    Wrapped<String?>? crawlLinkId,
    Wrapped<String?>? jellyfinItemId,
    Wrapped<String?>? seriesId,
    Wrapped<String?>? title,
    Wrapped<int?>? seasonNumber,
    Wrapped<List<int>?>? episodeNumbers,
    Wrapped<List<String>?>? bookUnits,
    Wrapped<String?>? language,
    Wrapped<DateTime?>? createdAt,
  }) {
    return ReadyNotificationDto(
      id: (id != null ? id.value : this.id),
      kind: (kind != null ? kind.value : this.kind),
      crawlLinkId: (crawlLinkId != null ? crawlLinkId.value : this.crawlLinkId),
      jellyfinItemId: (jellyfinItemId != null ? jellyfinItemId.value : this.jellyfinItemId),
      seriesId: (seriesId != null ? seriesId.value : this.seriesId),
      title: (title != null ? title.value : this.title),
      seasonNumber: (seasonNumber != null ? seasonNumber.value : this.seasonNumber),
      episodeNumbers: (episodeNumbers != null ? episodeNumbers.value : this.episodeNumbers),
      bookUnits: (bookUnits != null ? bookUnits.value : this.bookUnits),
      language: (language != null ? language.value : this.language),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ReadyNotificationsResponse {
  const ReadyNotificationsResponse({this.items, this.latestId, this.lastReadId, this.enabled});

  factory ReadyNotificationsResponse.fromJson(Map<String, dynamic> json) => _$ReadyNotificationsResponseFromJson(json);

  static const toJsonFactory = _$ReadyNotificationsResponseToJson;
  Map<String, dynamic> toJson() => _$ReadyNotificationsResponseToJson(this);

  @JsonKey(name: 'items', includeIfNull: false, defaultValue: <ReadyNotificationDto>[])
  final List<ReadyNotificationDto>? items;
  @JsonKey(name: 'latestId', includeIfNull: false)
  final int? latestId;
  @JsonKey(name: 'lastReadId', includeIfNull: false)
  final int? lastReadId;
  @JsonKey(name: 'enabled', includeIfNull: false)
  final bool? enabled;
  static const fromJsonFactory = _$ReadyNotificationsResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReadyNotificationsResponse &&
            (identical(other.items, items) || const DeepCollectionEquality().equals(other.items, items)) &&
            (identical(other.latestId, latestId) || const DeepCollectionEquality().equals(other.latestId, latestId)) &&
            (identical(other.lastReadId, lastReadId) ||
                const DeepCollectionEquality().equals(other.lastReadId, lastReadId)) &&
            (identical(other.enabled, enabled) || const DeepCollectionEquality().equals(other.enabled, enabled)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(items) ^
      const DeepCollectionEquality().hash(latestId) ^
      const DeepCollectionEquality().hash(lastReadId) ^
      const DeepCollectionEquality().hash(enabled) ^
      runtimeType.hashCode;
}

extension $ReadyNotificationsResponseExtension on ReadyNotificationsResponse {
  ReadyNotificationsResponse copyWith({
    List<ReadyNotificationDto>? items,
    int? latestId,
    int? lastReadId,
    bool? enabled,
  }) {
    return ReadyNotificationsResponse(
      items: items ?? this.items,
      latestId: latestId ?? this.latestId,
      lastReadId: lastReadId ?? this.lastReadId,
      enabled: enabled ?? this.enabled,
    );
  }

  ReadyNotificationsResponse copyWithWrapped({
    Wrapped<List<ReadyNotificationDto>?>? items,
    Wrapped<int?>? latestId,
    Wrapped<int?>? lastReadId,
    Wrapped<bool?>? enabled,
  }) {
    return ReadyNotificationsResponse(
      items: (items != null ? items.value : this.items),
      latestId: (latestId != null ? latestId.value : this.latestId),
      lastReadId: (lastReadId != null ? lastReadId.value : this.lastReadId),
      enabled: (enabled != null ? enabled.value : this.enabled),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class NotificationPreferencesDto {
  const NotificationPreferencesDto({this.enabled, this.onlyMine});

  factory NotificationPreferencesDto.fromJson(Map<String, dynamic> json) => _$NotificationPreferencesDtoFromJson(json);

  static const toJsonFactory = _$NotificationPreferencesDtoToJson;
  Map<String, dynamic> toJson() => _$NotificationPreferencesDtoToJson(this);

  @JsonKey(name: 'enabled', includeIfNull: false)
  final bool? enabled;
  @JsonKey(name: 'onlyMine', includeIfNull: false)
  final bool? onlyMine;
  static const fromJsonFactory = _$NotificationPreferencesDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is NotificationPreferencesDto &&
            (identical(other.enabled, enabled) || const DeepCollectionEquality().equals(other.enabled, enabled)) &&
            (identical(other.onlyMine, onlyMine) || const DeepCollectionEquality().equals(other.onlyMine, onlyMine)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(enabled) ^
      const DeepCollectionEquality().hash(onlyMine) ^
      runtimeType.hashCode;
}

extension $NotificationPreferencesDtoExtension on NotificationPreferencesDto {
  NotificationPreferencesDto copyWith({bool? enabled, bool? onlyMine}) {
    return NotificationPreferencesDto(enabled: enabled ?? this.enabled, onlyMine: onlyMine ?? this.onlyMine);
  }

  NotificationPreferencesDto copyWithWrapped({Wrapped<bool?>? enabled, Wrapped<bool?>? onlyMine}) {
    return NotificationPreferencesDto(
      enabled: (enabled != null ? enabled.value : this.enabled),
      onlyMine: (onlyMine != null ? onlyMine.value : this.onlyMine),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class SeriesSubscriptionDto {
  const SeriesSubscriptionDto({this.subscribed, this.tracked});

  factory SeriesSubscriptionDto.fromJson(Map<String, dynamic> json) => _$SeriesSubscriptionDtoFromJson(json);

  static const toJsonFactory = _$SeriesSubscriptionDtoToJson;
  Map<String, dynamic> toJson() => _$SeriesSubscriptionDtoToJson(this);

  @JsonKey(name: 'subscribed', includeIfNull: false)
  final bool? subscribed;
  @JsonKey(name: 'tracked', includeIfNull: false)
  final bool? tracked;
  static const fromJsonFactory = _$SeriesSubscriptionDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SeriesSubscriptionDto &&
            (identical(other.subscribed, subscribed) ||
                const DeepCollectionEquality().equals(other.subscribed, subscribed)) &&
            (identical(other.tracked, tracked) || const DeepCollectionEquality().equals(other.tracked, tracked)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(subscribed) ^
      const DeepCollectionEquality().hash(tracked) ^
      runtimeType.hashCode;
}

extension $SeriesSubscriptionDtoExtension on SeriesSubscriptionDto {
  SeriesSubscriptionDto copyWith({bool? subscribed, bool? tracked}) {
    return SeriesSubscriptionDto(subscribed: subscribed ?? this.subscribed, tracked: tracked ?? this.tracked);
  }

  SeriesSubscriptionDto copyWithWrapped({Wrapped<bool?>? subscribed, Wrapped<bool?>? tracked}) {
    return SeriesSubscriptionDto(
      subscribed: (subscribed != null ? subscribed.value : this.subscribed),
      tracked: (tracked != null ? tracked.value : this.tracked),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ReadyNotificationHistoryResponse {
  const ReadyNotificationHistoryResponse({this.items, this.lastReadId});

  factory ReadyNotificationHistoryResponse.fromJson(Map<String, dynamic> json) =>
      _$ReadyNotificationHistoryResponseFromJson(json);

  static const toJsonFactory = _$ReadyNotificationHistoryResponseToJson;
  Map<String, dynamic> toJson() => _$ReadyNotificationHistoryResponseToJson(this);

  @JsonKey(name: 'items', includeIfNull: false, defaultValue: <ReadyNotificationDto>[])
  final List<ReadyNotificationDto>? items;
  @JsonKey(name: 'lastReadId', includeIfNull: false)
  final int? lastReadId;
  static const fromJsonFactory = _$ReadyNotificationHistoryResponseFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ReadyNotificationHistoryResponse &&
            (identical(other.items, items) || const DeepCollectionEquality().equals(other.items, items)) &&
            (identical(other.lastReadId, lastReadId) ||
                const DeepCollectionEquality().equals(other.lastReadId, lastReadId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(items) ^
      const DeepCollectionEquality().hash(lastReadId) ^
      runtimeType.hashCode;
}

extension $ReadyNotificationHistoryResponseExtension on ReadyNotificationHistoryResponse {
  ReadyNotificationHistoryResponse copyWith({List<ReadyNotificationDto>? items, int? lastReadId}) {
    return ReadyNotificationHistoryResponse(items: items ?? this.items, lastReadId: lastReadId ?? this.lastReadId);
  }

  ReadyNotificationHistoryResponse copyWithWrapped({
    Wrapped<List<ReadyNotificationDto>?>? items,
    Wrapped<int?>? lastReadId,
  }) {
    return ReadyNotificationHistoryResponse(
      items: (items != null ? items.value : this.items),
      lastReadId: (lastReadId != null ? lastReadId.value : this.lastReadId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class MarkNotificationsReadRequest {
  const MarkNotificationsReadRequest({this.lastReadId});

  factory MarkNotificationsReadRequest.fromJson(Map<String, dynamic> json) =>
      _$MarkNotificationsReadRequestFromJson(json);

  static const toJsonFactory = _$MarkNotificationsReadRequestToJson;
  Map<String, dynamic> toJson() => _$MarkNotificationsReadRequestToJson(this);

  @JsonKey(name: 'lastReadId', includeIfNull: false)
  final int? lastReadId;
  static const fromJsonFactory = _$MarkNotificationsReadRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MarkNotificationsReadRequest &&
            (identical(other.lastReadId, lastReadId) ||
                const DeepCollectionEquality().equals(other.lastReadId, lastReadId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode => const DeepCollectionEquality().hash(lastReadId) ^ runtimeType.hashCode;
}

extension $MarkNotificationsReadRequestExtension on MarkNotificationsReadRequest {
  MarkNotificationsReadRequest copyWith({int? lastReadId}) {
    return MarkNotificationsReadRequest(lastReadId: lastReadId ?? this.lastReadId);
  }

  MarkNotificationsReadRequest copyWithWrapped({Wrapped<int?>? lastReadId}) {
    return MarkNotificationsReadRequest(lastReadId: (lastReadId != null ? lastReadId.value : this.lastReadId));
  }
}

@JsonSerializable(explicitToJson: true)
class TopTitleDto {
  const TopTitleDto({this.itemId, this.title, this.minutes, this.viewers, this.posterUrl});

  factory TopTitleDto.fromJson(Map<String, dynamic> json) => _$TopTitleDtoFromJson(json);

  static const toJsonFactory = _$TopTitleDtoToJson;
  Map<String, dynamic> toJson() => _$TopTitleDtoToJson(this);

  @JsonKey(name: 'itemId', includeIfNull: false)
  final String? itemId;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'minutes', includeIfNull: false)
  final int? minutes;
  @JsonKey(name: 'viewers', includeIfNull: false)
  final int? viewers;
  @JsonKey(name: 'posterUrl', includeIfNull: false)
  final String? posterUrl;
  static const fromJsonFactory = _$TopTitleDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is TopTitleDto &&
            (identical(other.itemId, itemId) || const DeepCollectionEquality().equals(other.itemId, itemId)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.minutes, minutes) || const DeepCollectionEquality().equals(other.minutes, minutes)) &&
            (identical(other.viewers, viewers) || const DeepCollectionEquality().equals(other.viewers, viewers)) &&
            (identical(other.posterUrl, posterUrl) ||
                const DeepCollectionEquality().equals(other.posterUrl, posterUrl)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(itemId) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(minutes) ^
      const DeepCollectionEquality().hash(viewers) ^
      const DeepCollectionEquality().hash(posterUrl) ^
      runtimeType.hashCode;
}

extension $TopTitleDtoExtension on TopTitleDto {
  TopTitleDto copyWith({String? itemId, String? title, int? minutes, int? viewers, String? posterUrl}) {
    return TopTitleDto(
      itemId: itemId ?? this.itemId,
      title: title ?? this.title,
      minutes: minutes ?? this.minutes,
      viewers: viewers ?? this.viewers,
      posterUrl: posterUrl ?? this.posterUrl,
    );
  }

  TopTitleDto copyWithWrapped({
    Wrapped<String?>? itemId,
    Wrapped<String?>? title,
    Wrapped<int?>? minutes,
    Wrapped<int?>? viewers,
    Wrapped<String?>? posterUrl,
  }) {
    return TopTitleDto(
      itemId: (itemId != null ? itemId.value : this.itemId),
      title: (title != null ? title.value : this.title),
      minutes: (minutes != null ? minutes.value : this.minutes),
      viewers: (viewers != null ? viewers.value : this.viewers),
      posterUrl: (posterUrl != null ? posterUrl.value : this.posterUrl),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AdditionDto {
  const AdditionDto({
    this.id,
    this.title,
    this.year,
    this.type,
    this.season,
    this.posterUrl,
    this.createdAt,
    this.addedByName,
    this.addedByMe,
    this.state,
    this.arrived,
    this.progress,
    this.etaSeconds,
    this.newEpisodeDownloading,
    this.episodesReady,
    this.episodesTotal,
    this.tomesReady,
    this.chaptersReady,
    this.language,
    this.jellyfinItemId,
    this.readyAt,
    this.problem,
    this.retrying,
  });

  factory AdditionDto.fromJson(Map<String, dynamic> json) => _$AdditionDtoFromJson(json);

  static const toJsonFactory = _$AdditionDtoToJson;
  Map<String, dynamic> toJson() => _$AdditionDtoToJson(this);

  @JsonKey(name: 'id', includeIfNull: false)
  final String? id;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'year', includeIfNull: false)
  final int? year;
  @JsonKey(
    name: 'type',
    includeIfNull: false,
    toJson: addTitleTypeNullableToJson,
    fromJson: addTitleTypeNullableFromJson,
  )
  final enums.AddTitleType? type;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'posterUrl', includeIfNull: false)
  final String? posterUrl;
  @JsonKey(name: 'createdAt', includeIfNull: false)
  final DateTime? createdAt;
  @JsonKey(name: 'addedByName', includeIfNull: false)
  final String? addedByName;
  @JsonKey(name: 'addedByMe', includeIfNull: false)
  final bool? addedByMe;
  @JsonKey(
    name: 'state',
    includeIfNull: false,
    toJson: additionStateNullableToJson,
    fromJson: additionStateNullableFromJson,
  )
  final enums.AdditionState? state;
  @JsonKey(name: 'arrived', includeIfNull: false)
  final bool? arrived;
  @JsonKey(name: 'progress', includeIfNull: false)
  final int? progress;
  @JsonKey(name: 'etaSeconds', includeIfNull: false)
  final int? etaSeconds;
  @JsonKey(name: 'newEpisodeDownloading', includeIfNull: false)
  final bool? newEpisodeDownloading;
  @JsonKey(name: 'episodesReady', includeIfNull: false)
  final int? episodesReady;
  @JsonKey(name: 'episodesTotal', includeIfNull: false)
  final int? episodesTotal;
  @JsonKey(name: 'tomesReady', includeIfNull: false)
  final int? tomesReady;
  @JsonKey(name: 'chaptersReady', includeIfNull: false)
  final int? chaptersReady;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'jellyfinItemId', includeIfNull: false)
  final String? jellyfinItemId;
  @JsonKey(name: 'readyAt', includeIfNull: false)
  final DateTime? readyAt;
  @JsonKey(name: 'problem', includeIfNull: false)
  final dynamic problem;
  @JsonKey(name: 'retrying', includeIfNull: false)
  final bool? retrying;
  static const fromJsonFactory = _$AdditionDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AdditionDto &&
            (identical(other.id, id) || const DeepCollectionEquality().equals(other.id, id)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.year, year) || const DeepCollectionEquality().equals(other.year, year)) &&
            (identical(other.type, type) || const DeepCollectionEquality().equals(other.type, type)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.posterUrl, posterUrl) ||
                const DeepCollectionEquality().equals(other.posterUrl, posterUrl)) &&
            (identical(other.createdAt, createdAt) ||
                const DeepCollectionEquality().equals(other.createdAt, createdAt)) &&
            (identical(other.addedByName, addedByName) ||
                const DeepCollectionEquality().equals(other.addedByName, addedByName)) &&
            (identical(other.addedByMe, addedByMe) ||
                const DeepCollectionEquality().equals(other.addedByMe, addedByMe)) &&
            (identical(other.state, state) || const DeepCollectionEquality().equals(other.state, state)) &&
            (identical(other.arrived, arrived) || const DeepCollectionEquality().equals(other.arrived, arrived)) &&
            (identical(other.progress, progress) || const DeepCollectionEquality().equals(other.progress, progress)) &&
            (identical(other.etaSeconds, etaSeconds) ||
                const DeepCollectionEquality().equals(other.etaSeconds, etaSeconds)) &&
            (identical(other.newEpisodeDownloading, newEpisodeDownloading) ||
                const DeepCollectionEquality().equals(other.newEpisodeDownloading, newEpisodeDownloading)) &&
            (identical(other.episodesReady, episodesReady) ||
                const DeepCollectionEquality().equals(other.episodesReady, episodesReady)) &&
            (identical(other.episodesTotal, episodesTotal) ||
                const DeepCollectionEquality().equals(other.episodesTotal, episodesTotal)) &&
            (identical(other.tomesReady, tomesReady) ||
                const DeepCollectionEquality().equals(other.tomesReady, tomesReady)) &&
            (identical(other.chaptersReady, chaptersReady) ||
                const DeepCollectionEquality().equals(other.chaptersReady, chaptersReady)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.jellyfinItemId, jellyfinItemId) ||
                const DeepCollectionEquality().equals(other.jellyfinItemId, jellyfinItemId)) &&
            (identical(other.readyAt, readyAt) || const DeepCollectionEquality().equals(other.readyAt, readyAt)) &&
            (identical(other.problem, problem) || const DeepCollectionEquality().equals(other.problem, problem)) &&
            (identical(other.retrying, retrying) || const DeepCollectionEquality().equals(other.retrying, retrying)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(id) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(year) ^
      const DeepCollectionEquality().hash(type) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(posterUrl) ^
      const DeepCollectionEquality().hash(createdAt) ^
      const DeepCollectionEquality().hash(addedByName) ^
      const DeepCollectionEquality().hash(addedByMe) ^
      const DeepCollectionEquality().hash(state) ^
      const DeepCollectionEquality().hash(arrived) ^
      const DeepCollectionEquality().hash(progress) ^
      const DeepCollectionEquality().hash(etaSeconds) ^
      const DeepCollectionEquality().hash(newEpisodeDownloading) ^
      const DeepCollectionEquality().hash(episodesReady) ^
      const DeepCollectionEquality().hash(episodesTotal) ^
      const DeepCollectionEquality().hash(tomesReady) ^
      const DeepCollectionEquality().hash(chaptersReady) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(jellyfinItemId) ^
      const DeepCollectionEquality().hash(readyAt) ^
      const DeepCollectionEquality().hash(problem) ^
      const DeepCollectionEquality().hash(retrying) ^
      runtimeType.hashCode;
}

extension $AdditionDtoExtension on AdditionDto {
  AdditionDto copyWith({
    String? id,
    String? title,
    int? year,
    enums.AddTitleType? type,
    int? season,
    String? posterUrl,
    DateTime? createdAt,
    String? addedByName,
    bool? addedByMe,
    enums.AdditionState? state,
    bool? arrived,
    int? progress,
    int? etaSeconds,
    bool? newEpisodeDownloading,
    int? episodesReady,
    int? episodesTotal,
    int? tomesReady,
    int? chaptersReady,
    String? language,
    String? jellyfinItemId,
    DateTime? readyAt,
    dynamic problem,
    bool? retrying,
  }) {
    return AdditionDto(
      id: id ?? this.id,
      title: title ?? this.title,
      year: year ?? this.year,
      type: type ?? this.type,
      season: season ?? this.season,
      posterUrl: posterUrl ?? this.posterUrl,
      createdAt: createdAt ?? this.createdAt,
      addedByName: addedByName ?? this.addedByName,
      addedByMe: addedByMe ?? this.addedByMe,
      state: state ?? this.state,
      arrived: arrived ?? this.arrived,
      progress: progress ?? this.progress,
      etaSeconds: etaSeconds ?? this.etaSeconds,
      newEpisodeDownloading: newEpisodeDownloading ?? this.newEpisodeDownloading,
      episodesReady: episodesReady ?? this.episodesReady,
      episodesTotal: episodesTotal ?? this.episodesTotal,
      tomesReady: tomesReady ?? this.tomesReady,
      chaptersReady: chaptersReady ?? this.chaptersReady,
      language: language ?? this.language,
      jellyfinItemId: jellyfinItemId ?? this.jellyfinItemId,
      readyAt: readyAt ?? this.readyAt,
      problem: problem ?? this.problem,
      retrying: retrying ?? this.retrying,
    );
  }

  AdditionDto copyWithWrapped({
    Wrapped<String?>? id,
    Wrapped<String?>? title,
    Wrapped<int?>? year,
    Wrapped<enums.AddTitleType?>? type,
    Wrapped<int?>? season,
    Wrapped<String?>? posterUrl,
    Wrapped<DateTime?>? createdAt,
    Wrapped<String?>? addedByName,
    Wrapped<bool?>? addedByMe,
    Wrapped<enums.AdditionState?>? state,
    Wrapped<bool?>? arrived,
    Wrapped<int?>? progress,
    Wrapped<int?>? etaSeconds,
    Wrapped<bool?>? newEpisodeDownloading,
    Wrapped<int?>? episodesReady,
    Wrapped<int?>? episodesTotal,
    Wrapped<int?>? tomesReady,
    Wrapped<int?>? chaptersReady,
    Wrapped<String?>? language,
    Wrapped<String?>? jellyfinItemId,
    Wrapped<DateTime?>? readyAt,
    Wrapped<dynamic>? problem,
    Wrapped<bool?>? retrying,
  }) {
    return AdditionDto(
      id: (id != null ? id.value : this.id),
      title: (title != null ? title.value : this.title),
      year: (year != null ? year.value : this.year),
      type: (type != null ? type.value : this.type),
      season: (season != null ? season.value : this.season),
      posterUrl: (posterUrl != null ? posterUrl.value : this.posterUrl),
      createdAt: (createdAt != null ? createdAt.value : this.createdAt),
      addedByName: (addedByName != null ? addedByName.value : this.addedByName),
      addedByMe: (addedByMe != null ? addedByMe.value : this.addedByMe),
      state: (state != null ? state.value : this.state),
      arrived: (arrived != null ? arrived.value : this.arrived),
      progress: (progress != null ? progress.value : this.progress),
      etaSeconds: (etaSeconds != null ? etaSeconds.value : this.etaSeconds),
      newEpisodeDownloading: (newEpisodeDownloading != null ? newEpisodeDownloading.value : this.newEpisodeDownloading),
      episodesReady: (episodesReady != null ? episodesReady.value : this.episodesReady),
      episodesTotal: (episodesTotal != null ? episodesTotal.value : this.episodesTotal),
      tomesReady: (tomesReady != null ? tomesReady.value : this.tomesReady),
      chaptersReady: (chaptersReady != null ? chaptersReady.value : this.chaptersReady),
      language: (language != null ? language.value : this.language),
      jellyfinItemId: (jellyfinItemId != null ? jellyfinItemId.value : this.jellyfinItemId),
      readyAt: (readyAt != null ? readyAt.value : this.readyAt),
      problem: (problem != null ? problem.value : this.problem),
      retrying: (retrying != null ? retrying.value : this.retrying),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class MyAccessDto {
  const MyAccessDto({this.canAdd});

  factory MyAccessDto.fromJson(Map<String, dynamic> json) => _$MyAccessDtoFromJson(json);

  static const toJsonFactory = _$MyAccessDtoToJson;
  Map<String, dynamic> toJson() => _$MyAccessDtoToJson(this);

  @JsonKey(name: 'canAdd', includeIfNull: false)
  final bool? canAdd;
  static const fromJsonFactory = _$MyAccessDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is MyAccessDto &&
            (identical(other.canAdd, canAdd) || const DeepCollectionEquality().equals(other.canAdd, canAdd)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode => const DeepCollectionEquality().hash(canAdd) ^ runtimeType.hashCode;
}

extension $MyAccessDtoExtension on MyAccessDto {
  MyAccessDto copyWith({bool? canAdd}) {
    return MyAccessDto(canAdd: canAdd ?? this.canAdd);
  }

  MyAccessDto copyWithWrapped({Wrapped<bool?>? canAdd}) {
    return MyAccessDto(canAdd: (canAdd != null ? canAdd.value : this.canAdd));
  }
}

@JsonSerializable(explicitToJson: true)
class AddSearchResponseDto {
  const AddSearchResponseDto({
    this.groups,
    this.failedProviders,
    this.complete,
    this.searchId,
    this.revision,
    this.sitesAwaited,
    this.failedSites,
  });

  factory AddSearchResponseDto.fromJson(Map<String, dynamic> json) => _$AddSearchResponseDtoFromJson(json);

  static const toJsonFactory = _$AddSearchResponseDtoToJson;
  Map<String, dynamic> toJson() => _$AddSearchResponseDtoToJson(this);

  @JsonKey(name: 'groups', includeIfNull: false, defaultValue: <AddTitleDto>[])
  final List<AddTitleDto>? groups;
  @JsonKey(name: 'failedProviders', includeIfNull: false)
  final int? failedProviders;
  @JsonKey(name: 'complete', includeIfNull: false)
  final bool? complete;
  @JsonKey(name: 'searchId', includeIfNull: false)
  final String? searchId;
  @JsonKey(name: 'revision', includeIfNull: false)
  final int? revision;
  @JsonKey(name: 'sitesAwaited', includeIfNull: false)
  final int? sitesAwaited;
  @JsonKey(name: 'failedSites', includeIfNull: false, defaultValue: <String>[])
  final List<String>? failedSites;
  static const fromJsonFactory = _$AddSearchResponseDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddSearchResponseDto &&
            (identical(other.groups, groups) || const DeepCollectionEquality().equals(other.groups, groups)) &&
            (identical(other.failedProviders, failedProviders) ||
                const DeepCollectionEquality().equals(other.failedProviders, failedProviders)) &&
            (identical(other.complete, complete) || const DeepCollectionEquality().equals(other.complete, complete)) &&
            (identical(other.searchId, searchId) || const DeepCollectionEquality().equals(other.searchId, searchId)) &&
            (identical(other.revision, revision) || const DeepCollectionEquality().equals(other.revision, revision)) &&
            (identical(other.sitesAwaited, sitesAwaited) ||
                const DeepCollectionEquality().equals(other.sitesAwaited, sitesAwaited)) &&
            (identical(other.failedSites, failedSites) ||
                const DeepCollectionEquality().equals(other.failedSites, failedSites)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(groups) ^
      const DeepCollectionEquality().hash(failedProviders) ^
      const DeepCollectionEquality().hash(complete) ^
      const DeepCollectionEquality().hash(searchId) ^
      const DeepCollectionEquality().hash(revision) ^
      const DeepCollectionEquality().hash(sitesAwaited) ^
      const DeepCollectionEquality().hash(failedSites) ^
      runtimeType.hashCode;
}

extension $AddSearchResponseDtoExtension on AddSearchResponseDto {
  AddSearchResponseDto copyWith({
    List<AddTitleDto>? groups,
    int? failedProviders,
    bool? complete,
    String? searchId,
    int? revision,
    int? sitesAwaited,
    List<String>? failedSites,
  }) {
    return AddSearchResponseDto(
      groups: groups ?? this.groups,
      failedProviders: failedProviders ?? this.failedProviders,
      complete: complete ?? this.complete,
      searchId: searchId ?? this.searchId,
      revision: revision ?? this.revision,
      sitesAwaited: sitesAwaited ?? this.sitesAwaited,
      failedSites: failedSites ?? this.failedSites,
    );
  }

  AddSearchResponseDto copyWithWrapped({
    Wrapped<List<AddTitleDto>?>? groups,
    Wrapped<int?>? failedProviders,
    Wrapped<bool?>? complete,
    Wrapped<String?>? searchId,
    Wrapped<int?>? revision,
    Wrapped<int?>? sitesAwaited,
    Wrapped<List<String>?>? failedSites,
  }) {
    return AddSearchResponseDto(
      groups: (groups != null ? groups.value : this.groups),
      failedProviders: (failedProviders != null ? failedProviders.value : this.failedProviders),
      complete: (complete != null ? complete.value : this.complete),
      searchId: (searchId != null ? searchId.value : this.searchId),
      revision: (revision != null ? revision.value : this.revision),
      sitesAwaited: (sitesAwaited != null ? sitesAwaited.value : this.sitesAwaited),
      failedSites: (failedSites != null ? failedSites.value : this.failedSites),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddTitleDto {
  const AddTitleDto({
    this.key,
    this.formerKeys,
    this.title,
    this.year,
    this.type,
    this.posterUrl,
    this.overview,
    this.runtimeMinutes,
    this.seasons,
    this.onServer,
    this.jellyfinItemId,
    this.onServerSeasons,
    this.book,
    this.best,
    this.versions,
  });

  factory AddTitleDto.fromJson(Map<String, dynamic> json) => _$AddTitleDtoFromJson(json);

  static const toJsonFactory = _$AddTitleDtoToJson;
  Map<String, dynamic> toJson() => _$AddTitleDtoToJson(this);

  @JsonKey(name: 'key', includeIfNull: false)
  final String? key;
  @JsonKey(name: 'formerKeys', includeIfNull: false, defaultValue: <String>[])
  final List<String>? formerKeys;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'year', includeIfNull: false)
  final int? year;
  @JsonKey(
    name: 'type',
    includeIfNull: false,
    toJson: addTitleTypeNullableToJson,
    fromJson: addTitleTypeNullableFromJson,
  )
  final enums.AddTitleType? type;
  @JsonKey(name: 'posterUrl', includeIfNull: false)
  final String? posterUrl;
  @JsonKey(name: 'overview', includeIfNull: false)
  final String? overview;
  @JsonKey(name: 'runtimeMinutes', includeIfNull: false)
  final int? runtimeMinutes;
  @JsonKey(name: 'seasons', includeIfNull: false, defaultValue: <AddSeasonDto>[])
  final List<AddSeasonDto>? seasons;
  @JsonKey(name: 'onServer', includeIfNull: false)
  final bool? onServer;
  @JsonKey(name: 'jellyfinItemId', includeIfNull: false)
  final String? jellyfinItemId;
  @JsonKey(name: 'onServerSeasons', includeIfNull: false, defaultValue: <int>[])
  final List<int>? onServerSeasons;
  @JsonKey(name: 'book', includeIfNull: false)
  final dynamic book;
  @JsonKey(name: 'best', includeIfNull: false)
  final AddReleaseDto? best;
  @JsonKey(name: 'versions', includeIfNull: false, defaultValue: <AddReleaseDto>[])
  final List<AddReleaseDto>? versions;
  static const fromJsonFactory = _$AddTitleDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddTitleDto &&
            (identical(other.key, key) || const DeepCollectionEquality().equals(other.key, key)) &&
            (identical(other.formerKeys, formerKeys) ||
                const DeepCollectionEquality().equals(other.formerKeys, formerKeys)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.year, year) || const DeepCollectionEquality().equals(other.year, year)) &&
            (identical(other.type, type) || const DeepCollectionEquality().equals(other.type, type)) &&
            (identical(other.posterUrl, posterUrl) ||
                const DeepCollectionEquality().equals(other.posterUrl, posterUrl)) &&
            (identical(other.overview, overview) || const DeepCollectionEquality().equals(other.overview, overview)) &&
            (identical(other.runtimeMinutes, runtimeMinutes) ||
                const DeepCollectionEquality().equals(other.runtimeMinutes, runtimeMinutes)) &&
            (identical(other.seasons, seasons) || const DeepCollectionEquality().equals(other.seasons, seasons)) &&
            (identical(other.onServer, onServer) || const DeepCollectionEquality().equals(other.onServer, onServer)) &&
            (identical(other.jellyfinItemId, jellyfinItemId) ||
                const DeepCollectionEquality().equals(other.jellyfinItemId, jellyfinItemId)) &&
            (identical(other.onServerSeasons, onServerSeasons) ||
                const DeepCollectionEquality().equals(other.onServerSeasons, onServerSeasons)) &&
            (identical(other.book, book) || const DeepCollectionEquality().equals(other.book, book)) &&
            (identical(other.best, best) || const DeepCollectionEquality().equals(other.best, best)) &&
            (identical(other.versions, versions) || const DeepCollectionEquality().equals(other.versions, versions)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(key) ^
      const DeepCollectionEquality().hash(formerKeys) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(year) ^
      const DeepCollectionEquality().hash(type) ^
      const DeepCollectionEquality().hash(posterUrl) ^
      const DeepCollectionEquality().hash(overview) ^
      const DeepCollectionEquality().hash(runtimeMinutes) ^
      const DeepCollectionEquality().hash(seasons) ^
      const DeepCollectionEquality().hash(onServer) ^
      const DeepCollectionEquality().hash(jellyfinItemId) ^
      const DeepCollectionEquality().hash(onServerSeasons) ^
      const DeepCollectionEquality().hash(book) ^
      const DeepCollectionEquality().hash(best) ^
      const DeepCollectionEquality().hash(versions) ^
      runtimeType.hashCode;
}

extension $AddTitleDtoExtension on AddTitleDto {
  AddTitleDto copyWith({
    String? key,
    List<String>? formerKeys,
    String? title,
    int? year,
    enums.AddTitleType? type,
    String? posterUrl,
    String? overview,
    int? runtimeMinutes,
    List<AddSeasonDto>? seasons,
    bool? onServer,
    String? jellyfinItemId,
    List<int>? onServerSeasons,
    dynamic book,
    AddReleaseDto? best,
    List<AddReleaseDto>? versions,
  }) {
    return AddTitleDto(
      key: key ?? this.key,
      formerKeys: formerKeys ?? this.formerKeys,
      title: title ?? this.title,
      year: year ?? this.year,
      type: type ?? this.type,
      posterUrl: posterUrl ?? this.posterUrl,
      overview: overview ?? this.overview,
      runtimeMinutes: runtimeMinutes ?? this.runtimeMinutes,
      seasons: seasons ?? this.seasons,
      onServer: onServer ?? this.onServer,
      jellyfinItemId: jellyfinItemId ?? this.jellyfinItemId,
      onServerSeasons: onServerSeasons ?? this.onServerSeasons,
      book: book ?? this.book,
      best: best ?? this.best,
      versions: versions ?? this.versions,
    );
  }

  AddTitleDto copyWithWrapped({
    Wrapped<String?>? key,
    Wrapped<List<String>?>? formerKeys,
    Wrapped<String?>? title,
    Wrapped<int?>? year,
    Wrapped<enums.AddTitleType?>? type,
    Wrapped<String?>? posterUrl,
    Wrapped<String?>? overview,
    Wrapped<int?>? runtimeMinutes,
    Wrapped<List<AddSeasonDto>?>? seasons,
    Wrapped<bool?>? onServer,
    Wrapped<String?>? jellyfinItemId,
    Wrapped<List<int>?>? onServerSeasons,
    Wrapped<dynamic>? book,
    Wrapped<AddReleaseDto?>? best,
    Wrapped<List<AddReleaseDto>?>? versions,
  }) {
    return AddTitleDto(
      key: (key != null ? key.value : this.key),
      formerKeys: (formerKeys != null ? formerKeys.value : this.formerKeys),
      title: (title != null ? title.value : this.title),
      year: (year != null ? year.value : this.year),
      type: (type != null ? type.value : this.type),
      posterUrl: (posterUrl != null ? posterUrl.value : this.posterUrl),
      overview: (overview != null ? overview.value : this.overview),
      runtimeMinutes: (runtimeMinutes != null ? runtimeMinutes.value : this.runtimeMinutes),
      seasons: (seasons != null ? seasons.value : this.seasons),
      onServer: (onServer != null ? onServer.value : this.onServer),
      jellyfinItemId: (jellyfinItemId != null ? jellyfinItemId.value : this.jellyfinItemId),
      onServerSeasons: (onServerSeasons != null ? onServerSeasons.value : this.onServerSeasons),
      book: (book != null ? book.value : this.book),
      best: (best != null ? best.value : this.best),
      versions: (versions != null ? versions.value : this.versions),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddReleaseDto {
  const AddReleaseDto({
    this.releaseRef,
    this.season,
    this.providerId,
    this.providerName,
    this.title,
    this.url,
    this.thumbnailUrl,
    this.quality,
    this.language,
    this.year,
    this.score,
    this.followedLinkId,
  });

  factory AddReleaseDto.fromJson(Map<String, dynamic> json) => _$AddReleaseDtoFromJson(json);

  static const toJsonFactory = _$AddReleaseDtoToJson;
  Map<String, dynamic> toJson() => _$AddReleaseDtoToJson(this);

  @JsonKey(name: 'releaseRef', includeIfNull: false)
  final String? releaseRef;
  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'providerId', includeIfNull: false)
  final String? providerId;
  @JsonKey(name: 'providerName', includeIfNull: false)
  final String? providerName;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'url', includeIfNull: false)
  final String? url;
  @JsonKey(name: 'thumbnailUrl', includeIfNull: false)
  final String? thumbnailUrl;
  @JsonKey(name: 'quality', includeIfNull: false)
  final String? quality;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'year', includeIfNull: false)
  final int? year;
  @JsonKey(name: 'score', includeIfNull: false)
  final double? score;
  @JsonKey(name: 'followedLinkId', includeIfNull: false)
  final String? followedLinkId;
  static const fromJsonFactory = _$AddReleaseDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddReleaseDto &&
            (identical(other.releaseRef, releaseRef) ||
                const DeepCollectionEquality().equals(other.releaseRef, releaseRef)) &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.providerId, providerId) ||
                const DeepCollectionEquality().equals(other.providerId, providerId)) &&
            (identical(other.providerName, providerName) ||
                const DeepCollectionEquality().equals(other.providerName, providerName)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.url, url) || const DeepCollectionEquality().equals(other.url, url)) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                const DeepCollectionEquality().equals(other.thumbnailUrl, thumbnailUrl)) &&
            (identical(other.quality, quality) || const DeepCollectionEquality().equals(other.quality, quality)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.year, year) || const DeepCollectionEquality().equals(other.year, year)) &&
            (identical(other.score, score) || const DeepCollectionEquality().equals(other.score, score)) &&
            (identical(other.followedLinkId, followedLinkId) ||
                const DeepCollectionEquality().equals(other.followedLinkId, followedLinkId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(releaseRef) ^
      const DeepCollectionEquality().hash(season) ^
      const DeepCollectionEquality().hash(providerId) ^
      const DeepCollectionEquality().hash(providerName) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(url) ^
      const DeepCollectionEquality().hash(thumbnailUrl) ^
      const DeepCollectionEquality().hash(quality) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(year) ^
      const DeepCollectionEquality().hash(score) ^
      const DeepCollectionEquality().hash(followedLinkId) ^
      runtimeType.hashCode;
}

extension $AddReleaseDtoExtension on AddReleaseDto {
  AddReleaseDto copyWith({
    String? releaseRef,
    int? season,
    String? providerId,
    String? providerName,
    String? title,
    String? url,
    String? thumbnailUrl,
    String? quality,
    String? language,
    int? year,
    double? score,
    String? followedLinkId,
  }) {
    return AddReleaseDto(
      releaseRef: releaseRef ?? this.releaseRef,
      season: season ?? this.season,
      providerId: providerId ?? this.providerId,
      providerName: providerName ?? this.providerName,
      title: title ?? this.title,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      quality: quality ?? this.quality,
      language: language ?? this.language,
      year: year ?? this.year,
      score: score ?? this.score,
      followedLinkId: followedLinkId ?? this.followedLinkId,
    );
  }

  AddReleaseDto copyWithWrapped({
    Wrapped<String?>? releaseRef,
    Wrapped<int?>? season,
    Wrapped<String?>? providerId,
    Wrapped<String?>? providerName,
    Wrapped<String?>? title,
    Wrapped<String?>? url,
    Wrapped<String?>? thumbnailUrl,
    Wrapped<String?>? quality,
    Wrapped<String?>? language,
    Wrapped<int?>? year,
    Wrapped<double?>? score,
    Wrapped<String?>? followedLinkId,
  }) {
    return AddReleaseDto(
      releaseRef: (releaseRef != null ? releaseRef.value : this.releaseRef),
      season: (season != null ? season.value : this.season),
      providerId: (providerId != null ? providerId.value : this.providerId),
      providerName: (providerName != null ? providerName.value : this.providerName),
      title: (title != null ? title.value : this.title),
      url: (url != null ? url.value : this.url),
      thumbnailUrl: (thumbnailUrl != null ? thumbnailUrl.value : this.thumbnailUrl),
      quality: (quality != null ? quality.value : this.quality),
      language: (language != null ? language.value : this.language),
      year: (year != null ? year.value : this.year),
      score: (score != null ? score.value : this.score),
      followedLinkId: (followedLinkId != null ? followedLinkId.value : this.followedLinkId),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddBookDto {
  const AddBookDto({
    this.novel,
    this.language,
    this.tomes,
    this.firstTome,
    this.lastTome,
    this.chapters,
    this.firstChapter,
    this.lastChapter,
    this.fromPacks,
    this.unknownContent,
    this.atLeast,
    this.tomesOnServer,
    this.chaptersOnServer,
    this.followed,
    this.releaseRefs,
  });

  factory AddBookDto.fromJson(Map<String, dynamic> json) => _$AddBookDtoFromJson(json);

  static const toJsonFactory = _$AddBookDtoToJson;
  Map<String, dynamic> toJson() => _$AddBookDtoToJson(this);

  @JsonKey(name: 'novel', includeIfNull: false)
  final bool? novel;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'tomes', includeIfNull: false)
  final int? tomes;
  @JsonKey(name: 'firstTome', includeIfNull: false)
  final int? firstTome;
  @JsonKey(name: 'lastTome', includeIfNull: false)
  final int? lastTome;
  @JsonKey(name: 'chapters', includeIfNull: false)
  final int? chapters;
  @JsonKey(name: 'firstChapter', includeIfNull: false)
  final double? firstChapter;
  @JsonKey(name: 'lastChapter', includeIfNull: false)
  final double? lastChapter;
  @JsonKey(name: 'fromPacks', includeIfNull: false)
  final bool? fromPacks;
  @JsonKey(name: 'unknownContent', includeIfNull: false)
  final bool? unknownContent;
  @JsonKey(name: 'atLeast', includeIfNull: false)
  final bool? atLeast;
  @JsonKey(name: 'tomesOnServer', includeIfNull: false)
  final int? tomesOnServer;
  @JsonKey(name: 'chaptersOnServer', includeIfNull: false)
  final int? chaptersOnServer;
  @JsonKey(name: 'followed', includeIfNull: false)
  final bool? followed;
  @JsonKey(name: 'releaseRefs', includeIfNull: false, defaultValue: <String>[])
  final List<String>? releaseRefs;
  static const fromJsonFactory = _$AddBookDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddBookDto &&
            (identical(other.novel, novel) || const DeepCollectionEquality().equals(other.novel, novel)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.tomes, tomes) || const DeepCollectionEquality().equals(other.tomes, tomes)) &&
            (identical(other.firstTome, firstTome) ||
                const DeepCollectionEquality().equals(other.firstTome, firstTome)) &&
            (identical(other.lastTome, lastTome) || const DeepCollectionEquality().equals(other.lastTome, lastTome)) &&
            (identical(other.chapters, chapters) || const DeepCollectionEquality().equals(other.chapters, chapters)) &&
            (identical(other.firstChapter, firstChapter) ||
                const DeepCollectionEquality().equals(other.firstChapter, firstChapter)) &&
            (identical(other.lastChapter, lastChapter) ||
                const DeepCollectionEquality().equals(other.lastChapter, lastChapter)) &&
            (identical(other.fromPacks, fromPacks) ||
                const DeepCollectionEquality().equals(other.fromPacks, fromPacks)) &&
            (identical(other.unknownContent, unknownContent) ||
                const DeepCollectionEquality().equals(other.unknownContent, unknownContent)) &&
            (identical(other.atLeast, atLeast) || const DeepCollectionEquality().equals(other.atLeast, atLeast)) &&
            (identical(other.tomesOnServer, tomesOnServer) ||
                const DeepCollectionEquality().equals(other.tomesOnServer, tomesOnServer)) &&
            (identical(other.chaptersOnServer, chaptersOnServer) ||
                const DeepCollectionEquality().equals(other.chaptersOnServer, chaptersOnServer)) &&
            (identical(other.followed, followed) || const DeepCollectionEquality().equals(other.followed, followed)) &&
            (identical(other.releaseRefs, releaseRefs) ||
                const DeepCollectionEquality().equals(other.releaseRefs, releaseRefs)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(novel) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(tomes) ^
      const DeepCollectionEquality().hash(firstTome) ^
      const DeepCollectionEquality().hash(lastTome) ^
      const DeepCollectionEquality().hash(chapters) ^
      const DeepCollectionEquality().hash(firstChapter) ^
      const DeepCollectionEquality().hash(lastChapter) ^
      const DeepCollectionEquality().hash(fromPacks) ^
      const DeepCollectionEquality().hash(unknownContent) ^
      const DeepCollectionEquality().hash(atLeast) ^
      const DeepCollectionEquality().hash(tomesOnServer) ^
      const DeepCollectionEquality().hash(chaptersOnServer) ^
      const DeepCollectionEquality().hash(followed) ^
      const DeepCollectionEquality().hash(releaseRefs) ^
      runtimeType.hashCode;
}

extension $AddBookDtoExtension on AddBookDto {
  AddBookDto copyWith({
    bool? novel,
    String? language,
    int? tomes,
    int? firstTome,
    int? lastTome,
    int? chapters,
    double? firstChapter,
    double? lastChapter,
    bool? fromPacks,
    bool? unknownContent,
    bool? atLeast,
    int? tomesOnServer,
    int? chaptersOnServer,
    bool? followed,
    List<String>? releaseRefs,
  }) {
    return AddBookDto(
      novel: novel ?? this.novel,
      language: language ?? this.language,
      tomes: tomes ?? this.tomes,
      firstTome: firstTome ?? this.firstTome,
      lastTome: lastTome ?? this.lastTome,
      chapters: chapters ?? this.chapters,
      firstChapter: firstChapter ?? this.firstChapter,
      lastChapter: lastChapter ?? this.lastChapter,
      fromPacks: fromPacks ?? this.fromPacks,
      unknownContent: unknownContent ?? this.unknownContent,
      atLeast: atLeast ?? this.atLeast,
      tomesOnServer: tomesOnServer ?? this.tomesOnServer,
      chaptersOnServer: chaptersOnServer ?? this.chaptersOnServer,
      followed: followed ?? this.followed,
      releaseRefs: releaseRefs ?? this.releaseRefs,
    );
  }

  AddBookDto copyWithWrapped({
    Wrapped<bool?>? novel,
    Wrapped<String?>? language,
    Wrapped<int?>? tomes,
    Wrapped<int?>? firstTome,
    Wrapped<int?>? lastTome,
    Wrapped<int?>? chapters,
    Wrapped<double?>? firstChapter,
    Wrapped<double?>? lastChapter,
    Wrapped<bool?>? fromPacks,
    Wrapped<bool?>? unknownContent,
    Wrapped<bool?>? atLeast,
    Wrapped<int?>? tomesOnServer,
    Wrapped<int?>? chaptersOnServer,
    Wrapped<bool?>? followed,
    Wrapped<List<String>?>? releaseRefs,
  }) {
    return AddBookDto(
      novel: (novel != null ? novel.value : this.novel),
      language: (language != null ? language.value : this.language),
      tomes: (tomes != null ? tomes.value : this.tomes),
      firstTome: (firstTome != null ? firstTome.value : this.firstTome),
      lastTome: (lastTome != null ? lastTome.value : this.lastTome),
      chapters: (chapters != null ? chapters.value : this.chapters),
      firstChapter: (firstChapter != null ? firstChapter.value : this.firstChapter),
      lastChapter: (lastChapter != null ? lastChapter.value : this.lastChapter),
      fromPacks: (fromPacks != null ? fromPacks.value : this.fromPacks),
      unknownContent: (unknownContent != null ? unknownContent.value : this.unknownContent),
      atLeast: (atLeast != null ? atLeast.value : this.atLeast),
      tomesOnServer: (tomesOnServer != null ? tomesOnServer.value : this.tomesOnServer),
      chaptersOnServer: (chaptersOnServer != null ? chaptersOnServer.value : this.chaptersOnServer),
      followed: (followed != null ? followed.value : this.followed),
      releaseRefs: (releaseRefs != null ? releaseRefs.value : this.releaseRefs),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddBookRequest {
  const AddBookRequest({this.releaseRefs, this.title, this.language, this.posterUrl});

  factory AddBookRequest.fromJson(Map<String, dynamic> json) => _$AddBookRequestFromJson(json);

  static const toJsonFactory = _$AddBookRequestToJson;
  Map<String, dynamic> toJson() => _$AddBookRequestToJson(this);

  @JsonKey(name: 'releaseRefs', includeIfNull: false, defaultValue: <String>[])
  final List<String>? releaseRefs;
  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'posterUrl', includeIfNull: false)
  final String? posterUrl;
  static const fromJsonFactory = _$AddBookRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddBookRequest &&
            (identical(other.releaseRefs, releaseRefs) ||
                const DeepCollectionEquality().equals(other.releaseRefs, releaseRefs)) &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.posterUrl, posterUrl) ||
                const DeepCollectionEquality().equals(other.posterUrl, posterUrl)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(releaseRefs) ^
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(posterUrl) ^
      runtimeType.hashCode;
}

extension $AddBookRequestExtension on AddBookRequest {
  AddBookRequest copyWith({List<String>? releaseRefs, String? title, String? language, String? posterUrl}) {
    return AddBookRequest(
      releaseRefs: releaseRefs ?? this.releaseRefs,
      title: title ?? this.title,
      language: language ?? this.language,
      posterUrl: posterUrl ?? this.posterUrl,
    );
  }

  AddBookRequest copyWithWrapped({
    Wrapped<List<String>?>? releaseRefs,
    Wrapped<String?>? title,
    Wrapped<String?>? language,
    Wrapped<String?>? posterUrl,
  }) {
    return AddBookRequest(
      releaseRefs: (releaseRefs != null ? releaseRefs.value : this.releaseRefs),
      title: (title != null ? title.value : this.title),
      language: (language != null ? language.value : this.language),
      posterUrl: (posterUrl != null ? posterUrl.value : this.posterUrl),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddBookResultDto {
  const AddBookResultDto({this.title, this.language, this.added, this.alreadyFollowed, this.failed, this.sites});

  factory AddBookResultDto.fromJson(Map<String, dynamic> json) => _$AddBookResultDtoFromJson(json);

  static const toJsonFactory = _$AddBookResultDtoToJson;
  Map<String, dynamic> toJson() => _$AddBookResultDtoToJson(this);

  @JsonKey(name: 'title', includeIfNull: false)
  final String? title;
  @JsonKey(name: 'language', includeIfNull: false)
  final String? language;
  @JsonKey(name: 'added', includeIfNull: false)
  final int? added;
  @JsonKey(name: 'alreadyFollowed', includeIfNull: false)
  final int? alreadyFollowed;
  @JsonKey(name: 'failed', includeIfNull: false)
  final int? failed;
  @JsonKey(name: 'sites', includeIfNull: false, defaultValue: <AddBookSiteDto>[])
  final List<AddBookSiteDto>? sites;
  static const fromJsonFactory = _$AddBookResultDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddBookResultDto &&
            (identical(other.title, title) || const DeepCollectionEquality().equals(other.title, title)) &&
            (identical(other.language, language) || const DeepCollectionEquality().equals(other.language, language)) &&
            (identical(other.added, added) || const DeepCollectionEquality().equals(other.added, added)) &&
            (identical(other.alreadyFollowed, alreadyFollowed) ||
                const DeepCollectionEquality().equals(other.alreadyFollowed, alreadyFollowed)) &&
            (identical(other.failed, failed) || const DeepCollectionEquality().equals(other.failed, failed)) &&
            (identical(other.sites, sites) || const DeepCollectionEquality().equals(other.sites, sites)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(title) ^
      const DeepCollectionEquality().hash(language) ^
      const DeepCollectionEquality().hash(added) ^
      const DeepCollectionEquality().hash(alreadyFollowed) ^
      const DeepCollectionEquality().hash(failed) ^
      const DeepCollectionEquality().hash(sites) ^
      runtimeType.hashCode;
}

extension $AddBookResultDtoExtension on AddBookResultDto {
  AddBookResultDto copyWith({
    String? title,
    String? language,
    int? added,
    int? alreadyFollowed,
    int? failed,
    List<AddBookSiteDto>? sites,
  }) {
    return AddBookResultDto(
      title: title ?? this.title,
      language: language ?? this.language,
      added: added ?? this.added,
      alreadyFollowed: alreadyFollowed ?? this.alreadyFollowed,
      failed: failed ?? this.failed,
      sites: sites ?? this.sites,
    );
  }

  AddBookResultDto copyWithWrapped({
    Wrapped<String?>? title,
    Wrapped<String?>? language,
    Wrapped<int?>? added,
    Wrapped<int?>? alreadyFollowed,
    Wrapped<int?>? failed,
    Wrapped<List<AddBookSiteDto>?>? sites,
  }) {
    return AddBookResultDto(
      title: (title != null ? title.value : this.title),
      language: (language != null ? language.value : this.language),
      added: (added != null ? added.value : this.added),
      alreadyFollowed: (alreadyFollowed != null ? alreadyFollowed.value : this.alreadyFollowed),
      failed: (failed != null ? failed.value : this.failed),
      sites: (sites != null ? sites.value : this.sites),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddBookSiteDto {
  const AddBookSiteDto({this.releaseRef, this.providerName, this.outcome, this.crawlLinkId, this.error});

  factory AddBookSiteDto.fromJson(Map<String, dynamic> json) => _$AddBookSiteDtoFromJson(json);

  static const toJsonFactory = _$AddBookSiteDtoToJson;
  Map<String, dynamic> toJson() => _$AddBookSiteDtoToJson(this);

  @JsonKey(name: 'releaseRef', includeIfNull: false)
  final String? releaseRef;
  @JsonKey(name: 'providerName', includeIfNull: false)
  final String? providerName;
  @JsonKey(
    name: 'outcome',
    includeIfNull: false,
    toJson: addBookOutcomeNullableToJson,
    fromJson: addBookOutcomeNullableFromJson,
  )
  final enums.AddBookOutcome? outcome;
  @JsonKey(name: 'crawlLinkId', includeIfNull: false)
  final String? crawlLinkId;
  @JsonKey(name: 'error', includeIfNull: false)
  final String? error;
  static const fromJsonFactory = _$AddBookSiteDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddBookSiteDto &&
            (identical(other.releaseRef, releaseRef) ||
                const DeepCollectionEquality().equals(other.releaseRef, releaseRef)) &&
            (identical(other.providerName, providerName) ||
                const DeepCollectionEquality().equals(other.providerName, providerName)) &&
            (identical(other.outcome, outcome) || const DeepCollectionEquality().equals(other.outcome, outcome)) &&
            (identical(other.crawlLinkId, crawlLinkId) ||
                const DeepCollectionEquality().equals(other.crawlLinkId, crawlLinkId)) &&
            (identical(other.error, error) || const DeepCollectionEquality().equals(other.error, error)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(releaseRef) ^
      const DeepCollectionEquality().hash(providerName) ^
      const DeepCollectionEquality().hash(outcome) ^
      const DeepCollectionEquality().hash(crawlLinkId) ^
      const DeepCollectionEquality().hash(error) ^
      runtimeType.hashCode;
}

extension $AddBookSiteDtoExtension on AddBookSiteDto {
  AddBookSiteDto copyWith({
    String? releaseRef,
    String? providerName,
    enums.AddBookOutcome? outcome,
    String? crawlLinkId,
    String? error,
  }) {
    return AddBookSiteDto(
      releaseRef: releaseRef ?? this.releaseRef,
      providerName: providerName ?? this.providerName,
      outcome: outcome ?? this.outcome,
      crawlLinkId: crawlLinkId ?? this.crawlLinkId,
      error: error ?? this.error,
    );
  }

  AddBookSiteDto copyWithWrapped({
    Wrapped<String?>? releaseRef,
    Wrapped<String?>? providerName,
    Wrapped<enums.AddBookOutcome?>? outcome,
    Wrapped<String?>? crawlLinkId,
    Wrapped<String?>? error,
  }) {
    return AddBookSiteDto(
      releaseRef: (releaseRef != null ? releaseRef.value : this.releaseRef),
      providerName: (providerName != null ? providerName.value : this.providerName),
      outcome: (outcome != null ? outcome.value : this.outcome),
      crawlLinkId: (crawlLinkId != null ? crawlLinkId.value : this.crawlLinkId),
      error: (error != null ? error.value : this.error),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddSeasonDto {
  const AddSeasonDto({this.season, this.best});

  factory AddSeasonDto.fromJson(Map<String, dynamic> json) => _$AddSeasonDtoFromJson(json);

  static const toJsonFactory = _$AddSeasonDtoToJson;
  Map<String, dynamic> toJson() => _$AddSeasonDtoToJson(this);

  @JsonKey(name: 'season', includeIfNull: false)
  final int? season;
  @JsonKey(name: 'best', includeIfNull: false)
  final AddReleaseDto? best;
  static const fromJsonFactory = _$AddSeasonDtoFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddSeasonDto &&
            (identical(other.season, season) || const DeepCollectionEquality().equals(other.season, season)) &&
            (identical(other.best, best) || const DeepCollectionEquality().equals(other.best, best)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(season) ^ const DeepCollectionEquality().hash(best) ^ runtimeType.hashCode;
}

extension $AddSeasonDtoExtension on AddSeasonDto {
  AddSeasonDto copyWith({int? season, AddReleaseDto? best}) {
    return AddSeasonDto(season: season ?? this.season, best: best ?? this.best);
  }

  AddSeasonDto copyWithWrapped({Wrapped<int?>? season, Wrapped<AddReleaseDto?>? best}) {
    return AddSeasonDto(
      season: (season != null ? season.value : this.season),
      best: (best != null ? best.value : this.best),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class AddSearchRequest {
  const AddSearchRequest({this.query, this.category, this.includeBooks, this.bookLanguages, this.partial});

  factory AddSearchRequest.fromJson(Map<String, dynamic> json) => _$AddSearchRequestFromJson(json);

  static const toJsonFactory = _$AddSearchRequestToJson;
  Map<String, dynamic> toJson() => _$AddSearchRequestToJson(this);

  @JsonKey(name: 'query', includeIfNull: false)
  final String? query;
  @JsonKey(name: 'category', includeIfNull: false)
  final dynamic category;
  @JsonKey(name: 'includeBooks', includeIfNull: false)
  final bool? includeBooks;
  @JsonKey(name: 'bookLanguages', includeIfNull: false, defaultValue: <String>[])
  final List<String>? bookLanguages;
  @JsonKey(name: 'partial', includeIfNull: false)
  final bool? partial;
  static const fromJsonFactory = _$AddSearchRequestFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AddSearchRequest &&
            (identical(other.query, query) || const DeepCollectionEquality().equals(other.query, query)) &&
            (identical(other.category, category) || const DeepCollectionEquality().equals(other.category, category)) &&
            (identical(other.includeBooks, includeBooks) ||
                const DeepCollectionEquality().equals(other.includeBooks, includeBooks)) &&
            (identical(other.bookLanguages, bookLanguages) ||
                const DeepCollectionEquality().equals(other.bookLanguages, bookLanguages)) &&
            (identical(other.partial, partial) || const DeepCollectionEquality().equals(other.partial, partial)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(query) ^
      const DeepCollectionEquality().hash(category) ^
      const DeepCollectionEquality().hash(includeBooks) ^
      const DeepCollectionEquality().hash(bookLanguages) ^
      const DeepCollectionEquality().hash(partial) ^
      runtimeType.hashCode;
}

extension $AddSearchRequestExtension on AddSearchRequest {
  AddSearchRequest copyWith({
    String? query,
    dynamic category,
    bool? includeBooks,
    List<String>? bookLanguages,
    bool? partial,
  }) {
    return AddSearchRequest(
      query: query ?? this.query,
      category: category ?? this.category,
      includeBooks: includeBooks ?? this.includeBooks,
      bookLanguages: bookLanguages ?? this.bookLanguages,
      partial: partial ?? this.partial,
    );
  }

  AddSearchRequest copyWithWrapped({
    Wrapped<String?>? query,
    Wrapped<dynamic>? category,
    Wrapped<bool?>? includeBooks,
    Wrapped<List<String>?>? bookLanguages,
    Wrapped<bool?>? partial,
  }) {
    return AddSearchRequest(
      query: (query != null ? query.value : this.query),
      category: (category != null ? category.value : this.category),
      includeBooks: (includeBooks != null ? includeBooks.value : this.includeBooks),
      bookLanguages: (bookLanguages != null ? bookLanguages.value : this.bookLanguages),
      partial: (partial != null ? partial.value : this.partial),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ProviderContent {
  const ProviderContent({this.categories, this.bookTypes, this.bookListings, this.bookLanguages});

  factory ProviderContent.fromJson(Map<String, dynamic> json) => _$ProviderContentFromJson(json);

  static const toJsonFactory = _$ProviderContentToJson;
  Map<String, dynamic> toJson() => _$ProviderContentToJson(this);

  @JsonKey(
    name: 'categories',
    includeIfNull: false,
    toJson: mediaCategoryListToJson,
    fromJson: mediaCategoryListFromJson,
  )
  final List<enums.MediaCategory>? categories;
  @JsonKey(name: 'bookTypes', includeIfNull: false, defaultValue: <String>[])
  final List<String>? bookTypes;
  @JsonKey(name: 'bookListings', includeIfNull: false, toJson: bookListingListToJson, fromJson: bookListingListFromJson)
  final List<enums.BookListing>? bookListings;
  @JsonKey(name: 'bookLanguages', includeIfNull: false, defaultValue: <String>[])
  final List<String>? bookLanguages;
  static const fromJsonFactory = _$ProviderContentFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ProviderContent &&
            (identical(other.categories, categories) ||
                const DeepCollectionEquality().equals(other.categories, categories)) &&
            (identical(other.bookTypes, bookTypes) ||
                const DeepCollectionEquality().equals(other.bookTypes, bookTypes)) &&
            (identical(other.bookListings, bookListings) ||
                const DeepCollectionEquality().equals(other.bookListings, bookListings)) &&
            (identical(other.bookLanguages, bookLanguages) ||
                const DeepCollectionEquality().equals(other.bookLanguages, bookLanguages)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(categories) ^
      const DeepCollectionEquality().hash(bookTypes) ^
      const DeepCollectionEquality().hash(bookListings) ^
      const DeepCollectionEquality().hash(bookLanguages) ^
      runtimeType.hashCode;
}

extension $ProviderContentExtension on ProviderContent {
  ProviderContent copyWith({
    List<enums.MediaCategory>? categories,
    List<String>? bookTypes,
    List<enums.BookListing>? bookListings,
    List<String>? bookLanguages,
  }) {
    return ProviderContent(
      categories: categories ?? this.categories,
      bookTypes: bookTypes ?? this.bookTypes,
      bookListings: bookListings ?? this.bookListings,
      bookLanguages: bookLanguages ?? this.bookLanguages,
    );
  }

  ProviderContent copyWithWrapped({
    Wrapped<List<enums.MediaCategory>?>? categories,
    Wrapped<List<String>?>? bookTypes,
    Wrapped<List<enums.BookListing>?>? bookListings,
    Wrapped<List<String>?>? bookLanguages,
  }) {
    return ProviderContent(
      categories: (categories != null ? categories.value : this.categories),
      bookTypes: (bookTypes != null ? bookTypes.value : this.bookTypes),
      bookListings: (bookListings != null ? bookListings.value : this.bookListings),
      bookLanguages: (bookLanguages != null ? bookLanguages.value : this.bookLanguages),
    );
  }
}

@JsonSerializable(explicitToJson: true)
class ApiTorrentsUploadPost$RequestBody {
  const ApiTorrentsUploadPost$RequestBody({this.file, this.mediaName, this.mediaCategory, this.authorId});

  factory ApiTorrentsUploadPost$RequestBody.fromJson(Map<String, dynamic> json) =>
      _$ApiTorrentsUploadPost$RequestBodyFromJson(json);

  static const toJsonFactory = _$ApiTorrentsUploadPost$RequestBodyToJson;
  Map<String, dynamic> toJson() => _$ApiTorrentsUploadPost$RequestBodyToJson(this);

  @JsonKey(name: 'file', includeIfNull: false)
  final String? file;
  @JsonKey(name: 'mediaName', includeIfNull: false)
  final String? mediaName;
  @JsonKey(
    name: 'mediaCategory',
    includeIfNull: false,
    toJson: mediaCategoryNullableToJson,
    fromJson: mediaCategoryNullableFromJson,
  )
  final enums.MediaCategory? mediaCategory;
  @JsonKey(name: 'authorId', includeIfNull: false)
  final String? authorId;
  static const fromJsonFactory = _$ApiTorrentsUploadPost$RequestBodyFromJson;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ApiTorrentsUploadPost$RequestBody &&
            (identical(other.file, file) || const DeepCollectionEquality().equals(other.file, file)) &&
            (identical(other.mediaName, mediaName) ||
                const DeepCollectionEquality().equals(other.mediaName, mediaName)) &&
            (identical(other.mediaCategory, mediaCategory) ||
                const DeepCollectionEquality().equals(other.mediaCategory, mediaCategory)) &&
            (identical(other.authorId, authorId) || const DeepCollectionEquality().equals(other.authorId, authorId)));
  }

  @override
  String toString() => jsonEncode(this);

  @override
  int get hashCode =>
      const DeepCollectionEquality().hash(file) ^
      const DeepCollectionEquality().hash(mediaName) ^
      const DeepCollectionEquality().hash(mediaCategory) ^
      const DeepCollectionEquality().hash(authorId) ^
      runtimeType.hashCode;
}

extension $ApiTorrentsUploadPost$RequestBodyExtension on ApiTorrentsUploadPost$RequestBody {
  ApiTorrentsUploadPost$RequestBody copyWith({
    String? file,
    String? mediaName,
    enums.MediaCategory? mediaCategory,
    String? authorId,
  }) {
    return ApiTorrentsUploadPost$RequestBody(
      file: file ?? this.file,
      mediaName: mediaName ?? this.mediaName,
      mediaCategory: mediaCategory ?? this.mediaCategory,
      authorId: authorId ?? this.authorId,
    );
  }

  ApiTorrentsUploadPost$RequestBody copyWithWrapped({
    Wrapped<String?>? file,
    Wrapped<String?>? mediaName,
    Wrapped<enums.MediaCategory?>? mediaCategory,
    Wrapped<String?>? authorId,
  }) {
    return ApiTorrentsUploadPost$RequestBody(
      file: (file != null ? file.value : this.file),
      mediaName: (mediaName != null ? mediaName.value : this.mediaName),
      mediaCategory: (mediaCategory != null ? mediaCategory.value : this.mediaCategory),
      authorId: (authorId != null ? authorId.value : this.authorId),
    );
  }
}

int? mediaCategoryNullableToJson(enums.MediaCategory? mediaCategory) {
  return mediaCategory?.value;
}

int? mediaCategoryToJson(enums.MediaCategory mediaCategory) {
  return mediaCategory.value;
}

enums.MediaCategory mediaCategoryFromJson(Object? mediaCategory, [enums.MediaCategory? defaultValue]) {
  return enums.MediaCategory.values.firstWhereOrNull((e) => e.value == mediaCategory) ??
      defaultValue ??
      enums.MediaCategory.swaggerGeneratedUnknown;
}

enums.MediaCategory? mediaCategoryNullableFromJson(Object? mediaCategory, [enums.MediaCategory? defaultValue]) {
  if (mediaCategory == null) {
    return null;
  }
  return enums.MediaCategory.values.firstWhereOrNull((e) => e.value == mediaCategory) ?? defaultValue;
}

String mediaCategoryExplodedListToJson(List<enums.MediaCategory>? mediaCategory) {
  return mediaCategory?.map((e) => e.value!).join(',') ?? '';
}

List<int> mediaCategoryListToJson(List<enums.MediaCategory>? mediaCategory) {
  if (mediaCategory == null) {
    return [];
  }

  return mediaCategory.map((e) => e.value!).toList();
}

List<enums.MediaCategory> mediaCategoryListFromJson(List? mediaCategory, [List<enums.MediaCategory>? defaultValue]) {
  if (mediaCategory == null) {
    return defaultValue ?? [];
  }

  return mediaCategory.map((e) => mediaCategoryFromJson(e)).toList();
}

List<enums.MediaCategory>? mediaCategoryNullableListFromJson(
  List? mediaCategory, [
  List<enums.MediaCategory>? defaultValue,
]) {
  if (mediaCategory == null) {
    return defaultValue;
  }

  return mediaCategory.map((e) => mediaCategoryFromJson(e)).toList();
}

int? creationOriginNullableToJson(enums.CreationOrigin? creationOrigin) {
  return creationOrigin?.value;
}

int? creationOriginToJson(enums.CreationOrigin creationOrigin) {
  return creationOrigin.value;
}

enums.CreationOrigin creationOriginFromJson(Object? creationOrigin, [enums.CreationOrigin? defaultValue]) {
  return enums.CreationOrigin.values.firstWhereOrNull((e) => e.value == creationOrigin) ??
      defaultValue ??
      enums.CreationOrigin.swaggerGeneratedUnknown;
}

enums.CreationOrigin? creationOriginNullableFromJson(Object? creationOrigin, [enums.CreationOrigin? defaultValue]) {
  if (creationOrigin == null) {
    return null;
  }
  return enums.CreationOrigin.values.firstWhereOrNull((e) => e.value == creationOrigin) ?? defaultValue;
}

String creationOriginExplodedListToJson(List<enums.CreationOrigin>? creationOrigin) {
  return creationOrigin?.map((e) => e.value!).join(',') ?? '';
}

List<int> creationOriginListToJson(List<enums.CreationOrigin>? creationOrigin) {
  if (creationOrigin == null) {
    return [];
  }

  return creationOrigin.map((e) => e.value!).toList();
}

List<enums.CreationOrigin> creationOriginListFromJson(
  List? creationOrigin, [
  List<enums.CreationOrigin>? defaultValue,
]) {
  if (creationOrigin == null) {
    return defaultValue ?? [];
  }

  return creationOrigin.map((e) => creationOriginFromJson(e)).toList();
}

List<enums.CreationOrigin>? creationOriginNullableListFromJson(
  List? creationOrigin, [
  List<enums.CreationOrigin>? defaultValue,
]) {
  if (creationOrigin == null) {
    return defaultValue;
  }

  return creationOrigin.map((e) => creationOriginFromJson(e)).toList();
}

int? mediaServerTypeNullableToJson(enums.MediaServerType? mediaServerType) {
  return mediaServerType?.value;
}

int? mediaServerTypeToJson(enums.MediaServerType mediaServerType) {
  return mediaServerType.value;
}

enums.MediaServerType mediaServerTypeFromJson(Object? mediaServerType, [enums.MediaServerType? defaultValue]) {
  return enums.MediaServerType.values.firstWhereOrNull((e) => e.value == mediaServerType) ??
      defaultValue ??
      enums.MediaServerType.swaggerGeneratedUnknown;
}

enums.MediaServerType? mediaServerTypeNullableFromJson(Object? mediaServerType, [enums.MediaServerType? defaultValue]) {
  if (mediaServerType == null) {
    return null;
  }
  return enums.MediaServerType.values.firstWhereOrNull((e) => e.value == mediaServerType) ?? defaultValue;
}

String mediaServerTypeExplodedListToJson(List<enums.MediaServerType>? mediaServerType) {
  return mediaServerType?.map((e) => e.value!).join(',') ?? '';
}

List<int> mediaServerTypeListToJson(List<enums.MediaServerType>? mediaServerType) {
  if (mediaServerType == null) {
    return [];
  }

  return mediaServerType.map((e) => e.value!).toList();
}

List<enums.MediaServerType> mediaServerTypeListFromJson(
  List? mediaServerType, [
  List<enums.MediaServerType>? defaultValue,
]) {
  if (mediaServerType == null) {
    return defaultValue ?? [];
  }

  return mediaServerType.map((e) => mediaServerTypeFromJson(e)).toList();
}

List<enums.MediaServerType>? mediaServerTypeNullableListFromJson(
  List? mediaServerType, [
  List<enums.MediaServerType>? defaultValue,
]) {
  if (mediaServerType == null) {
    return defaultValue;
  }

  return mediaServerType.map((e) => mediaServerTypeFromJson(e)).toList();
}

int? liveTvChannelCategoryNullableToJson(enums.LiveTvChannelCategory? liveTvChannelCategory) {
  return liveTvChannelCategory?.value;
}

int? liveTvChannelCategoryToJson(enums.LiveTvChannelCategory liveTvChannelCategory) {
  return liveTvChannelCategory.value;
}

enums.LiveTvChannelCategory liveTvChannelCategoryFromJson(
  Object? liveTvChannelCategory, [
  enums.LiveTvChannelCategory? defaultValue,
]) {
  return enums.LiveTvChannelCategory.values.firstWhereOrNull((e) => e.value == liveTvChannelCategory) ??
      defaultValue ??
      enums.LiveTvChannelCategory.swaggerGeneratedUnknown;
}

enums.LiveTvChannelCategory? liveTvChannelCategoryNullableFromJson(
  Object? liveTvChannelCategory, [
  enums.LiveTvChannelCategory? defaultValue,
]) {
  if (liveTvChannelCategory == null) {
    return null;
  }
  return enums.LiveTvChannelCategory.values.firstWhereOrNull((e) => e.value == liveTvChannelCategory) ?? defaultValue;
}

String liveTvChannelCategoryExplodedListToJson(List<enums.LiveTvChannelCategory>? liveTvChannelCategory) {
  return liveTvChannelCategory?.map((e) => e.value!).join(',') ?? '';
}

List<int> liveTvChannelCategoryListToJson(List<enums.LiveTvChannelCategory>? liveTvChannelCategory) {
  if (liveTvChannelCategory == null) {
    return [];
  }

  return liveTvChannelCategory.map((e) => e.value!).toList();
}

List<enums.LiveTvChannelCategory> liveTvChannelCategoryListFromJson(
  List? liveTvChannelCategory, [
  List<enums.LiveTvChannelCategory>? defaultValue,
]) {
  if (liveTvChannelCategory == null) {
    return defaultValue ?? [];
  }

  return liveTvChannelCategory.map((e) => liveTvChannelCategoryFromJson(e)).toList();
}

List<enums.LiveTvChannelCategory>? liveTvChannelCategoryNullableListFromJson(
  List? liveTvChannelCategory, [
  List<enums.LiveTvChannelCategory>? defaultValue,
]) {
  if (liveTvChannelCategory == null) {
    return defaultValue;
  }

  return liveTvChannelCategory.map((e) => liveTvChannelCategoryFromJson(e)).toList();
}

int? mediaQualityNullableToJson(enums.MediaQuality? mediaQuality) {
  return mediaQuality?.value;
}

int? mediaQualityToJson(enums.MediaQuality mediaQuality) {
  return mediaQuality.value;
}

enums.MediaQuality mediaQualityFromJson(Object? mediaQuality, [enums.MediaQuality? defaultValue]) {
  return enums.MediaQuality.values.firstWhereOrNull((e) => e.value == mediaQuality) ??
      defaultValue ??
      enums.MediaQuality.swaggerGeneratedUnknown;
}

enums.MediaQuality? mediaQualityNullableFromJson(Object? mediaQuality, [enums.MediaQuality? defaultValue]) {
  if (mediaQuality == null) {
    return null;
  }
  return enums.MediaQuality.values.firstWhereOrNull((e) => e.value == mediaQuality) ?? defaultValue;
}

String mediaQualityExplodedListToJson(List<enums.MediaQuality>? mediaQuality) {
  return mediaQuality?.map((e) => e.value!).join(',') ?? '';
}

List<int> mediaQualityListToJson(List<enums.MediaQuality>? mediaQuality) {
  if (mediaQuality == null) {
    return [];
  }

  return mediaQuality.map((e) => e.value!).toList();
}

List<enums.MediaQuality> mediaQualityListFromJson(List? mediaQuality, [List<enums.MediaQuality>? defaultValue]) {
  if (mediaQuality == null) {
    return defaultValue ?? [];
  }

  return mediaQuality.map((e) => mediaQualityFromJson(e)).toList();
}

List<enums.MediaQuality>? mediaQualityNullableListFromJson(
  List? mediaQuality, [
  List<enums.MediaQuality>? defaultValue,
]) {
  if (mediaQuality == null) {
    return defaultValue;
  }

  return mediaQuality.map((e) => mediaQualityFromJson(e)).toList();
}

int? crawlStatusNullableToJson(enums.CrawlStatus? crawlStatus) {
  return crawlStatus?.value;
}

int? crawlStatusToJson(enums.CrawlStatus crawlStatus) {
  return crawlStatus.value;
}

enums.CrawlStatus crawlStatusFromJson(Object? crawlStatus, [enums.CrawlStatus? defaultValue]) {
  return enums.CrawlStatus.values.firstWhereOrNull((e) => e.value == crawlStatus) ??
      defaultValue ??
      enums.CrawlStatus.swaggerGeneratedUnknown;
}

enums.CrawlStatus? crawlStatusNullableFromJson(Object? crawlStatus, [enums.CrawlStatus? defaultValue]) {
  if (crawlStatus == null) {
    return null;
  }
  return enums.CrawlStatus.values.firstWhereOrNull((e) => e.value == crawlStatus) ?? defaultValue;
}

String crawlStatusExplodedListToJson(List<enums.CrawlStatus>? crawlStatus) {
  return crawlStatus?.map((e) => e.value!).join(',') ?? '';
}

List<int> crawlStatusListToJson(List<enums.CrawlStatus>? crawlStatus) {
  if (crawlStatus == null) {
    return [];
  }

  return crawlStatus.map((e) => e.value!).toList();
}

List<enums.CrawlStatus> crawlStatusListFromJson(List? crawlStatus, [List<enums.CrawlStatus>? defaultValue]) {
  if (crawlStatus == null) {
    return defaultValue ?? [];
  }

  return crawlStatus.map((e) => crawlStatusFromJson(e)).toList();
}

List<enums.CrawlStatus>? crawlStatusNullableListFromJson(List? crawlStatus, [List<enums.CrawlStatus>? defaultValue]) {
  if (crawlStatus == null) {
    return defaultValue;
  }

  return crawlStatus.map((e) => crawlStatusFromJson(e)).toList();
}

String? readyNotificationKindNullableToJson(enums.ReadyNotificationKind? readyNotificationKind) {
  return readyNotificationKind?.value;
}

String? readyNotificationKindToJson(enums.ReadyNotificationKind readyNotificationKind) {
  return readyNotificationKind.value;
}

enums.ReadyNotificationKind readyNotificationKindFromJson(
  Object? readyNotificationKind, [
  enums.ReadyNotificationKind? defaultValue,
]) {
  return enums.ReadyNotificationKind.values.firstWhereOrNull((e) => e.value == readyNotificationKind) ??
      defaultValue ??
      enums.ReadyNotificationKind.swaggerGeneratedUnknown;
}

enums.ReadyNotificationKind? readyNotificationKindNullableFromJson(
  Object? readyNotificationKind, [
  enums.ReadyNotificationKind? defaultValue,
]) {
  if (readyNotificationKind == null) {
    return null;
  }
  return enums.ReadyNotificationKind.values.firstWhereOrNull((e) => e.value == readyNotificationKind) ?? defaultValue;
}

String readyNotificationKindExplodedListToJson(List<enums.ReadyNotificationKind>? readyNotificationKind) {
  return readyNotificationKind?.map((e) => e.value!).join(',') ?? '';
}

List<String> readyNotificationKindListToJson(List<enums.ReadyNotificationKind>? readyNotificationKind) {
  if (readyNotificationKind == null) {
    return [];
  }

  return readyNotificationKind.map((e) => e.value!).toList();
}

List<enums.ReadyNotificationKind> readyNotificationKindListFromJson(
  List? readyNotificationKind, [
  List<enums.ReadyNotificationKind>? defaultValue,
]) {
  if (readyNotificationKind == null) {
    return defaultValue ?? [];
  }

  return readyNotificationKind.map((e) => readyNotificationKindFromJson(e.toString())).toList();
}

List<enums.ReadyNotificationKind>? readyNotificationKindNullableListFromJson(
  List? readyNotificationKind, [
  List<enums.ReadyNotificationKind>? defaultValue,
]) {
  if (readyNotificationKind == null) {
    return defaultValue;
  }

  return readyNotificationKind.map((e) => readyNotificationKindFromJson(e.toString())).toList();
}

String? crawlErrorReason2NullableToJson(enums.CrawlErrorReason2? crawlErrorReason2) {
  return crawlErrorReason2?.value;
}

String? crawlErrorReason2ToJson(enums.CrawlErrorReason2 crawlErrorReason2) {
  return crawlErrorReason2.value;
}

enums.CrawlErrorReason2 crawlErrorReason2FromJson(Object? crawlErrorReason2, [enums.CrawlErrorReason2? defaultValue]) {
  return enums.CrawlErrorReason2.values.firstWhereOrNull((e) => e.value == crawlErrorReason2) ??
      defaultValue ??
      enums.CrawlErrorReason2.swaggerGeneratedUnknown;
}

enums.CrawlErrorReason2? crawlErrorReason2NullableFromJson(
  Object? crawlErrorReason2, [
  enums.CrawlErrorReason2? defaultValue,
]) {
  if (crawlErrorReason2 == null) {
    return null;
  }
  return enums.CrawlErrorReason2.values.firstWhereOrNull((e) => e.value == crawlErrorReason2) ?? defaultValue;
}

String crawlErrorReason2ExplodedListToJson(List<enums.CrawlErrorReason2>? crawlErrorReason2) {
  return crawlErrorReason2?.map((e) => e.value!).join(',') ?? '';
}

List<String> crawlErrorReason2ListToJson(List<enums.CrawlErrorReason2>? crawlErrorReason2) {
  if (crawlErrorReason2 == null) {
    return [];
  }

  return crawlErrorReason2.map((e) => e.value!).toList();
}

List<enums.CrawlErrorReason2> crawlErrorReason2ListFromJson(
  List? crawlErrorReason2, [
  List<enums.CrawlErrorReason2>? defaultValue,
]) {
  if (crawlErrorReason2 == null) {
    return defaultValue ?? [];
  }

  return crawlErrorReason2.map((e) => crawlErrorReason2FromJson(e.toString())).toList();
}

List<enums.CrawlErrorReason2>? crawlErrorReason2NullableListFromJson(
  List? crawlErrorReason2, [
  List<enums.CrawlErrorReason2>? defaultValue,
]) {
  if (crawlErrorReason2 == null) {
    return defaultValue;
  }

  return crawlErrorReason2.map((e) => crawlErrorReason2FromJson(e.toString())).toList();
}

String? additionStateNullableToJson(enums.AdditionState? additionState) {
  return additionState?.value;
}

String? additionStateToJson(enums.AdditionState additionState) {
  return additionState.value;
}

enums.AdditionState additionStateFromJson(Object? additionState, [enums.AdditionState? defaultValue]) {
  return enums.AdditionState.values.firstWhereOrNull((e) => e.value == additionState) ??
      defaultValue ??
      enums.AdditionState.swaggerGeneratedUnknown;
}

enums.AdditionState? additionStateNullableFromJson(Object? additionState, [enums.AdditionState? defaultValue]) {
  if (additionState == null) {
    return null;
  }
  return enums.AdditionState.values.firstWhereOrNull((e) => e.value == additionState) ?? defaultValue;
}

String additionStateExplodedListToJson(List<enums.AdditionState>? additionState) {
  return additionState?.map((e) => e.value!).join(',') ?? '';
}

List<String> additionStateListToJson(List<enums.AdditionState>? additionState) {
  if (additionState == null) {
    return [];
  }

  return additionState.map((e) => e.value!).toList();
}

List<enums.AdditionState> additionStateListFromJson(List? additionState, [List<enums.AdditionState>? defaultValue]) {
  if (additionState == null) {
    return defaultValue ?? [];
  }

  return additionState.map((e) => additionStateFromJson(e.toString())).toList();
}

List<enums.AdditionState>? additionStateNullableListFromJson(
  List? additionState, [
  List<enums.AdditionState>? defaultValue,
]) {
  if (additionState == null) {
    return defaultValue;
  }

  return additionState.map((e) => additionStateFromJson(e.toString())).toList();
}

String? addTitleTypeNullableToJson(enums.AddTitleType? addTitleType) {
  return addTitleType?.value;
}

String? addTitleTypeToJson(enums.AddTitleType addTitleType) {
  return addTitleType.value;
}

enums.AddTitleType addTitleTypeFromJson(Object? addTitleType, [enums.AddTitleType? defaultValue]) {
  return enums.AddTitleType.values.firstWhereOrNull((e) => e.value == addTitleType) ??
      defaultValue ??
      enums.AddTitleType.swaggerGeneratedUnknown;
}

enums.AddTitleType? addTitleTypeNullableFromJson(Object? addTitleType, [enums.AddTitleType? defaultValue]) {
  if (addTitleType == null) {
    return null;
  }
  return enums.AddTitleType.values.firstWhereOrNull((e) => e.value == addTitleType) ?? defaultValue;
}

String addTitleTypeExplodedListToJson(List<enums.AddTitleType>? addTitleType) {
  return addTitleType?.map((e) => e.value!).join(',') ?? '';
}

List<String> addTitleTypeListToJson(List<enums.AddTitleType>? addTitleType) {
  if (addTitleType == null) {
    return [];
  }

  return addTitleType.map((e) => e.value!).toList();
}

List<enums.AddTitleType> addTitleTypeListFromJson(List? addTitleType, [List<enums.AddTitleType>? defaultValue]) {
  if (addTitleType == null) {
    return defaultValue ?? [];
  }

  return addTitleType.map((e) => addTitleTypeFromJson(e.toString())).toList();
}

List<enums.AddTitleType>? addTitleTypeNullableListFromJson(
  List? addTitleType, [
  List<enums.AddTitleType>? defaultValue,
]) {
  if (addTitleType == null) {
    return defaultValue;
  }

  return addTitleType.map((e) => addTitleTypeFromJson(e.toString())).toList();
}

String? addBookOutcomeNullableToJson(enums.AddBookOutcome? addBookOutcome) {
  return addBookOutcome?.value;
}

String? addBookOutcomeToJson(enums.AddBookOutcome addBookOutcome) {
  return addBookOutcome.value;
}

enums.AddBookOutcome addBookOutcomeFromJson(Object? addBookOutcome, [enums.AddBookOutcome? defaultValue]) {
  return enums.AddBookOutcome.values.firstWhereOrNull((e) => e.value == addBookOutcome) ??
      defaultValue ??
      enums.AddBookOutcome.swaggerGeneratedUnknown;
}

enums.AddBookOutcome? addBookOutcomeNullableFromJson(Object? addBookOutcome, [enums.AddBookOutcome? defaultValue]) {
  if (addBookOutcome == null) {
    return null;
  }
  return enums.AddBookOutcome.values.firstWhereOrNull((e) => e.value == addBookOutcome) ?? defaultValue;
}

String addBookOutcomeExplodedListToJson(List<enums.AddBookOutcome>? addBookOutcome) {
  return addBookOutcome?.map((e) => e.value!).join(',') ?? '';
}

List<String> addBookOutcomeListToJson(List<enums.AddBookOutcome>? addBookOutcome) {
  if (addBookOutcome == null) {
    return [];
  }

  return addBookOutcome.map((e) => e.value!).toList();
}

List<enums.AddBookOutcome> addBookOutcomeListFromJson(
  List? addBookOutcome, [
  List<enums.AddBookOutcome>? defaultValue,
]) {
  if (addBookOutcome == null) {
    return defaultValue ?? [];
  }

  return addBookOutcome.map((e) => addBookOutcomeFromJson(e.toString())).toList();
}

List<enums.AddBookOutcome>? addBookOutcomeNullableListFromJson(
  List? addBookOutcome, [
  List<enums.AddBookOutcome>? defaultValue,
]) {
  if (addBookOutcome == null) {
    return defaultValue;
  }

  return addBookOutcome.map((e) => addBookOutcomeFromJson(e.toString())).toList();
}

int? bookListingNullableToJson(enums.BookListing? bookListing) {
  return bookListing?.value;
}

int? bookListingToJson(enums.BookListing bookListing) {
  return bookListing.value;
}

enums.BookListing bookListingFromJson(Object? bookListing, [enums.BookListing? defaultValue]) {
  return enums.BookListing.values.firstWhereOrNull((e) => e.value == bookListing) ??
      defaultValue ??
      enums.BookListing.swaggerGeneratedUnknown;
}

enums.BookListing? bookListingNullableFromJson(Object? bookListing, [enums.BookListing? defaultValue]) {
  if (bookListing == null) {
    return null;
  }
  return enums.BookListing.values.firstWhereOrNull((e) => e.value == bookListing) ?? defaultValue;
}

String bookListingExplodedListToJson(List<enums.BookListing>? bookListing) {
  return bookListing?.map((e) => e.value!).join(',') ?? '';
}

List<int> bookListingListToJson(List<enums.BookListing>? bookListing) {
  if (bookListing == null) {
    return [];
  }

  return bookListing.map((e) => e.value!).toList();
}

List<enums.BookListing> bookListingListFromJson(List? bookListing, [List<enums.BookListing>? defaultValue]) {
  if (bookListing == null) {
    return defaultValue ?? [];
  }

  return bookListing.map((e) => bookListingFromJson(e)).toList();
}

List<enums.BookListing>? bookListingNullableListFromJson(List? bookListing, [List<enums.BookListing>? defaultValue]) {
  if (bookListing == null) {
    return defaultValue;
  }

  return bookListing.map((e) => bookListingFromJson(e)).toList();
}

typedef $JsonFactory<T> = T Function(Map<String, dynamic> json);

class $CustomJsonDecoder {
  $CustomJsonDecoder(this.factories);

  final Map<Type, $JsonFactory> factories;

  dynamic decode<T>(dynamic entity) {
    if (entity is Iterable) {
      return _decodeList<T>(entity);
    }

    if (entity is T) {
      return entity;
    }

    if (isTypeOf<T, Map>()) {
      return entity;
    }

    if (isTypeOf<T, Iterable>()) {
      return entity;
    }

    if (entity is Map<String, dynamic>) {
      return _decodeMap<T>(entity);
    }

    return entity;
  }

  T _decodeMap<T>(Map<String, dynamic> values) {
    final jsonFactory = factories[T];
    if (jsonFactory == null || jsonFactory is! $JsonFactory<T>) {
      return throw "Could not find factory for type $T. Is '$T: $T.fromJsonFactory' included in the CustomJsonDecoder instance creation in bootstrapper.dart?";
    }

    return jsonFactory(values);
  }

  List<T> _decodeList<T>(Iterable values) => values.where((v) => v != null).map<T>((v) => decode<T>(v) as T).toList();
}

class $JsonSerializableConverter extends chopper.JsonConverter {
  @override
  FutureOr<chopper.Response<ResultType>> convertResponse<ResultType, Item>(chopper.Response response) async {
    if (response.bodyString.isEmpty) {
      // In rare cases, when let's say 204 (no content) is returned -
      // we cannot decode the missing json with the result type specified
      return chopper.Response(response.base, null, error: response.error);
    }

    if (ResultType == String) {
      return response.copyWith();
    }

    if (ResultType == DateTime) {
      return response.copyWith(body: DateTime.parse((response.body as String).replaceAll('"', '')) as ResultType);
    }

    final jsonRes = await super.convertResponse(response);
    return jsonRes.copyWith<ResultType>(body: $jsonDecoder.decode<Item>(jsonRes.body) as ResultType);
  }
}

final $jsonDecoder = $CustomJsonDecoder(generatedMapping);

// ignore: unused_element
String? _dateToJson(DateTime? date) {
  if (date == null) {
    return null;
  }

  final year = date.year.toString();
  final month = date.month < 10 ? '0${date.month}' : date.month.toString();
  final day = date.day < 10 ? '0${date.day}' : date.day.toString();

  return '$year-$month-$day';
}

class Wrapped<T> {
  final T value;
  const Wrapped.value(this.value);
}
