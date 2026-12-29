import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cv_mec/models/mqtt_decode_settings.dart';
import 'package:cv_mec/models/msg_types.dart';
import 'package:cv_mec/services/asn_service.dart';
import 'package:flutter/services.dart';
import 'package:iss_scms/iss_scms_platform_interface.dart';
import 'package:iss_scms/models/scms_timing_result.dart';
import 'package:iss_scms/models/validate_status.dart';


class MqttDecodeIsolate {
  Isolate? _isolate;
  ReceivePort? _receivePort;
  ReceivePort? _errorPort;
  ReceivePort? _exitPort;
  SendPort? _workerSendPort;

  int _requestId = 0;
  final Map<int, void Function(Map<String, dynamic>)> _pending = {};

  Future<void> start({
    required MqttDecodeSettings decodeSettings,
    RootIsolateToken? rootIsolateToken,
    bool enableScmsValidation = false,
    bool enableSignatureTimingLogging = false,
    String? scmsToken,
    String scmsDeviceId = 'obu',
  }) async {
    if (_isolate != null) {
      return;
    }

    _receivePort = ReceivePort();
    _errorPort = ReceivePort();
    _exitPort = ReceivePort();

    final completer = Completer<void>();

    _errorPort!.listen((dynamic errorData) {
      final error = StateError('MQTT decode isolate error: $errorData');
      if (!completer.isCompleted) {
        completer.completeError(error);
      }
      stop();
    });

    _exitPort!.listen((_) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('MQTT decode isolate exited before becoming ready'));
      }
      stop();
    });

    _receivePort!.listen((dynamic message) {
      if (message is SendPort) {
        _workerSendPort = message;
        if (!completer.isCompleted) {
          completer.complete();
        }
        return;
      }

      if (message is Map<String, dynamic>) {
        final id = message['id'];
        if (id is int) {
          final callback = _pending.remove(id);
          if (callback != null) {
            callback(message);
          }
        }
      }
    });

    try {
      _isolate = await Isolate.spawn(
        _mqttDecodeWorkerEntrypoint,
        {
          'mainSendPort': _receivePort!.sendPort,
          'decodeSettings': decodeSettings.toMap(),
          'rootIsolateToken': rootIsolateToken,
          'enableScmsValidation': enableScmsValidation,
          'enableSignatureTimingLogging': enableSignatureTimingLogging,
          'scmsToken': scmsToken,
          'scmsDeviceId': scmsDeviceId,
        },
        onError: _errorPort!.sendPort,
        onExit: _exitPort!.sendPort,
      );
    } catch (e) {
      stop();
      rethrow;
    }

    await completer.future;
  }

  void stop() {
    final sendPort = _workerSendPort;
    final isolate = _isolate;
    _isolate = null;
    _workerSendPort = null;
    _receivePort?.close();
    _receivePort = null;
    _errorPort?.close();
    _errorPort = null;
    _exitPort?.close();
    _exitPort = null;
    _pending.clear();

    // Ask the worker isolate to close its ReceivePort and exit gracefully instead of
    // force-killing it mid-flight (which can abort pending native/FFI/platform calls).
    if (sendPort != null) {
      sendPort.send(const {'type': 'shutdown'});
    } else {
      isolate?.kill(priority: Isolate.beforeNextEvent);
    }
  }

  Future<void> dispose() async {
    stop();
  }

  bool get isReady => _workerSendPort != null;

  void decodeMessage({
    required String? broker,
    required String topic,
    required List<int> bytes,
    required DateTime recTime,
    required DateTime? sendTime,
    required String source,
    required void Function(Map<String, dynamic>) onResult,
  }) {
    final sendPort = _workerSendPort;
    if (sendPort == null) {
      return;
    }

    final id = _requestId++;
    _pending[id] = onResult;

    final Uint8List payloadBytes = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);

    sendPort.send({
      'id': id,
      'broker': broker,
      'topic': topic,
      'bytes': payloadBytes,
      'recTimeMs': recTime.millisecondsSinceEpoch,
      'sendTimeMs': sendTime?.millisecondsSinceEpoch,
      'source': source,
    });
  }
}

void _mqttDecodeWorkerEntrypoint(Map<String, dynamic> initialData) async {
  final SendPort mainSendPort = initialData['mainSendPort'] as SendPort;
  final RootIsolateToken? rootIsolateToken = initialData['rootIsolateToken'] as RootIsolateToken?;
  final bool enableScmsValidation = initialData['enableScmsValidation'] as bool? ?? false;
  final bool enableSignatureTimingLogging =
      initialData['enableSignatureTimingLogging'] as bool? ?? false;
  final Map<String, dynamic> decodeSettingsMap =
      ((initialData['decodeSettings'] as Map?) ?? const <String, dynamic>{})
          .cast<String, dynamic>();
  final MqttDecodeSettings decodeSettings = MqttDecodeSettings.fromMap(decodeSettingsMap);

  final bool isMobile = Platform.isAndroid || Platform.isIOS;
  bool scmsReady = false;
  if (enableScmsValidation && isMobile && rootIsolateToken != null) {
    try {
      BackgroundIsolateBinaryMessenger.ensureInitialized(rootIsolateToken);
      scmsReady = true;
    } catch (_) {
      scmsReady = false;
    }
  }

  final asnService = ASNService();
  final receivePort = ReceivePort();

  // Only report ready once ASNService and platform channel binding are initialized.
  mainSendPort.send(receivePort.sendPort);

  await for (final dynamic message in receivePort) {
    if (message is! Map<String, dynamic>) {
      continue;
    }

    if (message['type'] == 'shutdown') {
      receivePort.close();
      break;
    }

    await _handleDecodeMessage(
      message: message,
      mainSendPort: mainSendPort,
      asnService: asnService,
      decodeSettings: decodeSettings,
      scmsReady: scmsReady,
      enableSignatureTimingLogging: enableSignatureTimingLogging,
    );
  }
}

Future<void> _handleDecodeMessage({
  required Map<String, dynamic> message,
  required SendPort mainSendPort,
  required ASNService asnService,
  required MqttDecodeSettings decodeSettings,
  required bool scmsReady,
  required bool enableSignatureTimingLogging,
}) async {
  final int id = message['id'] as int;
  final String? broker = message['broker'] as String?;
  final String topic = message['topic'] as String;
  final List<int> bytes = (message['bytes'] as List<dynamic>).cast<int>();
  final int recTimeMs = message['recTimeMs'] as int;
  final int? sendTimeMs = message['sendTimeMs'] as int?;
  final String source = message['source'] as String;
  ValidateStatus validity = ValidateStatus.NOT_CHECKED;
  String? validationError;
  int? verifyDurationUs;
  int? verifySdkDurationUs;

  final String hex = ASNService.bytesToHex(bytes);
  final MsgType msgType = asnService.determineHexMessageType(hex);

  if (scmsReady) {
    if (enableSignatureTimingLogging) {
      final Stopwatch stopwatch = Stopwatch()..start();
      try {
        final ValidateResult validateResult =
            await IssScmsPlatform.instance.validateWithTiming(bytes, true);
        validity = validateResult.status;
        verifySdkDurationUs = validateResult.sdkDurationUs;
      } catch (e) {
        validity = ValidateStatus.FAILURE;
        validationError = e.toString();
      } finally {
        stopwatch.stop();
        verifyDurationUs = stopwatch.elapsedMicroseconds;
      }
    } else {
      try {
        validity = await IssScmsPlatform.instance.validate(bytes, true);
      } catch (e) {
        validity = ValidateStatus.FAILURE;
        validationError = e.toString();
      }
    }
  }

  String? trimmedHex;
  dynamic decoded;

  try {
    switch (msgType) {
      case MsgType.BSM:
        if (decodeSettings.enableBSM) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.BSM_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodeBsm(trimmedHex);
          }
        }
        break;
      case MsgType.PSM:
        if (decodeSettings.enablePSM) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.PSM_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodePsm(trimmedHex);
          }
        }
        break;
      case MsgType.SPAT:
        if (decodeSettings.enableSPAT) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.SPAT_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodeSpat(trimmedHex);
          }
        }
        break;
      case MsgType.MAP:
        if (decodeSettings.enableMAP) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.MAP_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodeMap(trimmedHex);
          }
        }
        break;
      case MsgType.TIM:
        if (decodeSettings.enableTIM) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.TIM_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodeTim(trimmedHex);
          }
        }
        break;
      case MsgType.SDSM:
        if (decodeSettings.enableSDSM) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.SDSM_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodeSdsm(trimmedHex);
          }
        }
        break;
      case MsgType.TAM:
        if (decodeSettings.enableTAM) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.TAM_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodeTam(trimmedHex);
          }
        }
        break;
      case MsgType.TUMACK:
        if (decodeSettings.enableTUMACK) {
          trimmedHex = asnService.trimMessageHeaders(hex, asnService.TUMACK_START_FLAG);
          if (trimmedHex != null) {
            decoded = asnService.decodeTumAck(trimmedHex);
          }
        }
        break;
      default:
        mainSendPort.send({
          'id': id,
          'msgType': msgType,
          'broker': broker,
          'topic': topic,
          'source': source,
          'recTimeMs': recTimeMs,
          'sendTimeMs': sendTimeMs,
          'hex': hex,
          'validity': validity.name,
          'validationError': validationError,
          'verifyDurationUs': verifyDurationUs,
          'verifySdkDurationUs': verifySdkDurationUs,
          'payloadBytes': bytes.length,
          'decoded': null,
          'decodedType': null,
        });
        return;
    }
  } catch (e) {
    mainSendPort.send({
      'id': id,
      'error': e.toString(),
      'msgType': msgType,
      'broker': broker,
      'topic': topic,
      'hex': hex,
      'source': source,
      'recTimeMs': recTimeMs,
      'sendTimeMs': sendTimeMs,
      'validity': validity.name,
      'validationError': validationError,
      'verifyDurationUs': verifyDurationUs,
      'verifySdkDurationUs': verifySdkDurationUs,
      'payloadBytes': bytes.length,
    });
    return;
  }

  mainSendPort.send({
    'id': id,
    'msgType': msgType,
    'broker': broker,
    'topic': topic,
    'source': source,
    'recTimeMs': recTimeMs,
    'sendTimeMs': sendTimeMs,
    'hex': trimmedHex,
    'validity': validity.name,
    'validationError': validationError,
    'verifyDurationUs': verifyDurationUs,
    'verifySdkDurationUs': verifySdkDurationUs,
    'payloadBytes': bytes.length,
    'decoded': decoded,
  });
}
