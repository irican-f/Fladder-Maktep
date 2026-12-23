import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter/foundation.dart';

import 'package:fladder/jellyfin/client_mapping.dart';
import 'package:fladder/jellyfin/jellyfin_open_api.swagger.dart' as dto;

/// Fused UTF-8 -> JSON decoder that parses response bytes directly without
/// allocating an intermediate UTF-16 [String] or decoding `bodyString` twice.
final _utf8JsonDecoder = utf8.decoder.fuse(json.decoder);

/// Minimum payload size (bytes) before offloading decode to the persistent worker isolate
/// so the main UI isolate stays 100% jank-free during large library/series responses.
const int _isolateThresholdBytes = 128 * 1024;

typedef _DecodeJob = ({
  SendPort replyPort,
  TransferableTypedData? payload,
  String? bodyString,
  Object Function(Map<String, dynamic>)? factory,
  bool isList,
});

/// Persistent single-hop worker isolate: receives zero-copy [TransferableTypedData] bytes,
/// runs fused UTF-8 -> JSON -> DTO decoding completely off the UI thread, and returns
/// only the typed Dart DTO (no intermediate `Map<String, dynamic>` copying or per-call
/// isolate spawn overhead).
class _JsonWorkerPool {
  SendPort? _workerPort;
  Completer<SendPort>? _starting;

  Future<SendPort> _ensureWorker() {
    final existing = _workerPort;
    if (existing != null) return Future<SendPort>.value(existing);
    final starting = _starting;
    if (starting != null) return starting.future;

    final completer = Completer<SendPort>();
    _starting = completer;

    final handshakePort = ReceivePort();
    handshakePort.listen((message) {
      if (message is SendPort) {
        _workerPort = message;
        handshakePort.close();
        if (!completer.isCompleted) completer.complete(message);
      }
    });

    Isolate.spawn(_workerMain, handshakePort.sendPort, debugName: 'fladder_json_worker').catchError((Object e, StackTrace st) {
      handshakePort.close();
      _starting = null;
      if (!completer.isCompleted) completer.completeError(e, st);
      throw e;
    });

    return completer.future;
  }

  Future<Object?> decode({
    Uint8List? bytes,
    String? bodyString,
    required Object Function(Map<String, dynamic>)? factory,
    required bool isList,
  }) async {
    final workerPort = await _ensureWorker();
    final replyPort = ReceivePort();
    final completer = Completer<Object?>();

    replyPort.listen((message) {
      replyPort.close();
      if (message is _WorkerError) {
        completer.completeError(message.error);
      } else {
        completer.complete(message);
      }
    });

    workerPort.send((
      replyPort: replyPort.sendPort,
      payload: bytes != null ? TransferableTypedData.fromList([bytes]) : null,
      bodyString: bodyString,
      factory: factory,
      isList: isList,
    ));

    return completer.future;
  }

  static void _workerMain(SendPort mainPort) {
    final inbox = ReceivePort();
    mainPort.send(inbox.sendPort);

    inbox.listen((message) {
      final job = message as _DecodeJob;
      try {
        final Object? decodedJson;
        if (job.bodyString != null) {
          decodedJson = jsonDecode(job.bodyString!);
        } else {
          final bytes = job.payload!.materialize().asUint8List();
          decodedJson = _utf8JsonDecoder.convert(bytes);
        }
        final factory = job.factory;
        Object? result;
        if (factory != null) {
          if (decodedJson is Map<String, dynamic>) {
            result = factory(decodedJson);
          } else if (decodedJson is List) {
            result = [
              for (final entry in decodedJson)
                if (entry is Map<String, dynamic>) factory(entry),
            ];
          } else {
            result = decodedJson;
          }
        } else {
          result = decodedJson;
        }
        job.replyPort.send(result);
      } catch (e) {
        job.replyPort.send(_WorkerError(e.toString()));
      }
    });
  }
}

class _WorkerError {
  const _WorkerError(this.error);
  final String error;
}

final _JsonWorkerPool _workerPool = _JsonWorkerPool();

/// Drop-in replacement for Swagger's `$JsonSerializableConverter` that:
/// 1. Checks `bodyBytes.isEmpty` instead of decoding `bodyString` twice.
/// 2. Uses fused UTF-8 -> JSON decoding (single pass, no intermediate UTF-16 String).
/// 3. Uses a persistent zero-copy worker isolate for large payloads on native platforms
///    so main-thread UI rendering never stalls on 1-5 MB library responses.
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

    // Offload large payloads to the persistent worker isolate on native platforms
    // using zero-copy TransferableTypedData + fused UTF-8->JSON decoding.
    if (!kIsWeb && bytes.length >= _isolateThresholdBytes && factory != null) {
      final decoded = await _workerPool.decode(
        bytes: bytes,
        factory: factory,
        isList: ResultType != Item,
      );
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
