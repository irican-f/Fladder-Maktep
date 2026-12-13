import 'dart:io';

import 'package:chopper/chopper.dart';

import 'package:fladder/models/api_result.dart';

/// Why a Seerr call failed, in terms a user can act on.
enum SeerrFailure { notConfigured, unreachable, denied, notFound, server, unknown }

/// A Seerr response that was not successful, thrown where a call has no other way to report it.
class SeerrHttpError implements Exception {
  final int statusCode;
  const SeerrHttpError(this.statusCode);

  @override
  String toString() => 'SeerrHttpError($statusCode)';
}

/// Throws [SeerrHttpError] when [response] failed, so callers can tell "nothing" from "broken".
void throwIfSeerrFailed(Response<dynamic> response) {
  if (!response.isSuccessful) {
    throw SeerrHttpError(response.statusCode);
  }
}

SeerrFailure seerrFailureOf(Object? error) {
  final status = switch (error) {
    SeerrHttpError(:final statusCode) => statusCode,
    ApiError(:final statusCode) => statusCode,
    Response(:final statusCode) => statusCode,
    _ => null,
  };
  if (status != null) {
    return switch (status) {
      401 || 403 => SeerrFailure.denied,
      404 => SeerrFailure.notFound,
      >= 500 => SeerrFailure.server,
      _ => SeerrFailure.unknown,
    };
  }
  // The request interceptor (seerr_api_provider.dart) wraps these two cases in HttpException.
  if (error is HttpException) {
    if (error.message.startsWith('Seerr server not configured')) {
      return SeerrFailure.notConfigured;
    }
    if (error.message.startsWith('Seerr API request failed')) {
      return SeerrFailure.unreachable;
    }
  }
  if (error is SocketException) {
    return SeerrFailure.unreachable;
  }
  return SeerrFailure.unknown;
}
