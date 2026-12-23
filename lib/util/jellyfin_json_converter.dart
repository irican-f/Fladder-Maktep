import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter/foundation.dart';

import 'package:fladder/jellyfin/client_mapping.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;

/// Fused UTF-8 -> JSON decoder that parses response bytes directly without
/// allocating an intermediate UTF-16 [String] or decoding `bodyString` twice.
final _utf8JsonDecoder = utf8.decoder.fuse(json.decoder);

/// Minimum payload size (bytes) before offloading decode to a background isolate
/// via zero-copy [TransferableTypedData] + zero-copy [Isolate.run] (`Isolate.exit`).
const int _isolateThresholdBytes = 128 * 1024;

Object? _decodeInIsolate(
  TransferableTypedData payload,
  Object Function(Map<String, dynamic>) factory,
) {
  final bytes = payload.materialize().asUint8List();
  final decodedJson = _utf8JsonDecoder.convert(bytes);
  if (decodedJson is Map<String, dynamic>) {
    return factory(decodedJson);
  }
  if (decodedJson is List) {
    return [
      for (final entry in decodedJson)
        if (entry is Map<String, dynamic>) factory(entry),
    ];
  }
  return decodedJson;
}

/// Drop-in replacement for Swagger's `$JsonSerializableConverter` that:
/// 1. Checks `bodyBytes.isEmpty` instead of decoding `bodyString` twice.
/// 2. Uses fused UTF-8 -> JSON decoding (single pass, no intermediate UTF-16 String).
/// 3. Uses [TransferableTypedData] + [Isolate.run] (`Isolate.exit`) for large payloads on
///    native platforms: zero-copy bytes in, zero-copy typed DTO graph out, 0 ms UI stall.
class JellyfinFastJsonConverter extends chopper.JsonConverter {
  const JellyfinFastJsonConverter();

  @override
  FutureOr<chopper.Response<ResultType>> convertResponse<ResultType, Item>(
    chopper.Response response,
  ) async {
    final bytes = response.bodyBytes;
    if (bytes.isEmpty) {
      return chopper.Response<ResultType>(response.base, null, error: response.error);
    }

    if (ResultType == String) {
      return response.copyWith<ResultType>(body: response.bodyString as ResultType);
    }

    if (ResultType == DateTime) {
      final raw = response.body is String ? response.body as String : response.bodyString;
      return response.copyWith<ResultType>(
        body: DateTime.parse(raw.replaceAll('"', '')) as ResultType,
      );
    }

    final factory = generatedMapping[Item];

    // Offload large payloads using zero-copy TransferableTypedData in + zero-copy Isolate.exit out
    // (avoids SendPort deep-copying 25,000+ DTO objects back across the isolate boundary).
    if (!kIsWeb && bytes.length >= _isolateThresholdBytes && factory != null) {
      final transferable = TransferableTypedData.fromList([bytes]);
      final decoded = await Isolate.run(() => _decodeInIsolate(transferable, factory));
      if (decoded is List && ResultType != Item) {
        return response.copyWith<ResultType>(body: decoded.cast<Item>() as ResultType);
      }
      return response.copyWith<ResultType>(body: decoded as ResultType);
    }

    final decodedJson = _utf8JsonDecoder.convert(bytes);
    if (factory != null && decodedJson is Map<String, dynamic>) {
      return response.copyWith<ResultType>(body: factory(decodedJson) as ResultType);
    }

    final decoded = dto.$jsonDecoder.decode<Item>(decodedJson);
    return response.copyWith<ResultType>(body: decoded as ResultType);
  }
}
