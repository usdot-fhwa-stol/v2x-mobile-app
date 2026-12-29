import 'package:cv_mec/controllers/settings_controller.dart';
import 'package:cv_mec/models/message_managers/signature_timing_logger.dart';
import 'package:cv_mec/models/msg_types.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:iss_scms/iss_scms_method_channel.dart';
import 'package:iss_scms/models/validate_status.dart';

class _FakeLoggingService extends GetxService implements LoggingService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SignatureTimingLogger', () {
    test('generates timestamped CSV file name and header', () {
      final logTime = DateTime.fromMillisecondsSinceEpoch(1790615251442, isUtc: true);
      expect(
        SignatureTimingLogger.fileNameForTime(logTime),
        equals('SIGNATURE_TIMING_LOG_1790615251442.csv'),
      );
      expect(
        SignatureTimingLogger.csvHeader,
        equals(
          'operation,message_type,status,timestamp_ms,total_duration_ms,sdk_duration_ms,app_overhead_ms,payload_bytes\n',
        ),
      );
    });

    test('returns null when disabled', () {
      const logger = SignatureTimingLogger(enabled: false);
      final record = logger.formatRecord(
        operation: SignatureTimingOperation.sign,
        messageType: MsgType.BSM,
        status: 'SUCCESS',
        timestamp: DateTime.fromMillisecondsSinceEpoch(1790615251442, isUtc: true),
        totalDurationUs: 4120,
        sdkDurationUs: 3412,
        payloadBytes: 48,
      );
      expect(record, isNull);
    });

    test('formats SIGN record with total, SDK, and app overhead durations', () {
      const logger = SignatureTimingLogger(enabled: true);
      final record = logger.formatRecord(
        operation: SignatureTimingOperation.sign,
        messageType: MsgType.BSM,
        status: 'SUCCESS',
        timestamp: DateTime.fromMillisecondsSinceEpoch(1790615251442, isUtc: true),
        totalDurationUs: 4120,
        sdkDurationUs: 3412,
        payloadBytes: 48,
      );
      expect(
        record,
        equals('SIGN,BSM,SUCCESS,1790615251442,4.120,3.412,0.708,48\n'),
      );
    });

    test('formats VERIFY record with sub-millisecond durations', () {
      const logger = SignatureTimingLogger(enabled: true);
      final record = logger.formatRecord(
        operation: SignatureTimingOperation.verify,
        messageType: MsgType.SPAT,
        status: 'VALID',
        timestamp: DateTime.fromMillisecondsSinceEpoch(1790615251500, isUtc: true),
        totalDurationUs: 842,
        sdkDurationUs: 600,
        payloadBytes: 210,
      );
      expect(
        record,
        equals('VERIFY,SPAT,VALID,1790615251500,0.842,0.600,0.242,210\n'),
      );
    });

    test('leaves SDK and overhead columns blank when sdkDurationUs is null', () {
      const logger = SignatureTimingLogger(enabled: true);
      final record = logger.formatRecord(
        operation: SignatureTimingOperation.verify,
        messageType: MsgType.BSM,
        status: 'VALID',
        timestamp: DateTime.fromMillisecondsSinceEpoch(1790615251500, isUtc: true),
        totalDurationUs: 1200,
        sdkDurationUs: null,
        payloadBytes: 128,
      );
      expect(
        record,
        equals('VERIFY,BSM,VALID,1790615251500,1.200,,,128\n'),
      );
    });

    test('clamps app overhead to zero if SDK duration exceeds total due to clock rounding', () {
      const logger = SignatureTimingLogger(enabled: true);
      final record = logger.formatRecord(
        operation: SignatureTimingOperation.sign,
        messageType: MsgType.BSM,
        status: 'SUCCESS',
        timestamp: DateTime.fromMillisecondsSinceEpoch(1790615251442, isUtc: true),
        totalDurationUs: 500,
        sdkDurationUs: 501,
        payloadBytes: 48,
      );
      expect(
        record,
        equals('SIGN,BSM,SUCCESS,1790615251442,0.500,0.501,0.000,48\n'),
      );
    });
  });

  group('MethodChannelIssScms timing methods', () {
    late MethodChannelIssScms platform;

    setUp(() {
      platform = MethodChannelIssScms();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(platform.methodChannel, null);
    });

    test('signWithTiming parses signedBytes and sdkDurationUs', () async {
      Map<dynamic, dynamic>? receivedArgs;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(platform.methodChannel, (MethodCall call) async {
        receivedArgs = call.arguments as Map<dynamic, dynamic>;
        return {
          'signedBytes': Uint8List.fromList([0x03, 0x81, 0x00]),
          'sdkDurationUs': 2345,
        };
      });

      final result = await platform.signWithTiming(32, [0x00, 0x14], null, null);
      expect(receivedArgs?['includeTiming'], isTrue);
      expect(result.signedBytes, equals([0x03, 0x81, 0x00]));
      expect(result.sdkDurationUs, equals(2345));
    });

    test('validateWithTiming parses status and sdkDurationUs', () async {
      Map<dynamic, dynamic>? receivedArgs;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(platform.methodChannel, (MethodCall call) async {
        receivedArgs = call.arguments as Map<dynamic, dynamic>;
        return {
          'status': 'VALID',
          'sdkDurationUs': 4567,
        };
      });

      final result = await platform.validateWithTiming([0x03, 0x81, 0x00], true);
      expect(receivedArgs?['includeTiming'], isTrue);
      expect(result.status, equals(ValidateStatus.VALID));
      expect(result.sdkDurationUs, equals(4567));
    });
  });

  group('SettingsController ENABLE_SIGNATURE_TIMING_LOGGING', () {
    setUp(() {
      Get.testMode = true;
      Get.put<LoggingService>(_FakeLoggingService());
    });

    tearDown(() {
      Get.reset();
    });

    test('defaults to false when unset', () {
      dotenv.testLoad(
        fileInput: '''
USERNAME=test
PASSWORD=test
API_ENDPOINT=https://example.com
''',
      );
      final controller = SettingsController();
      expect(controller.signatureTimingLoggingEnabled, isFalse);
    });

    test('is false when explicitly set to false', () {
      dotenv.testLoad(
        fileInput: '''
USERNAME=test
PASSWORD=test
API_ENDPOINT=https://example.com
ENABLE_SIGNATURE_TIMING_LOGGING=false
''',
      );
      final controller = SettingsController();
      expect(controller.signatureTimingLoggingEnabled, isFalse);
    });

    test('is true when set to true (case-insensitive and trimmed)', () {
      dotenv.testLoad(
        fileInput: '''
USERNAME=test
PASSWORD=test
API_ENDPOINT=https://example.com
ENABLE_SIGNATURE_TIMING_LOGGING= TRUE 
''',
      );
      final controller = SettingsController();
      expect(controller.signatureTimingLoggingEnabled, isTrue);
    });
  });
}
