import 'dart:async';
import 'dart:io';

import 'package:cv_mec/controllers/settings_controller.dart';
import 'package:cv_mec/models/api_responses/v3/acl_rule.dart';
import 'package:cv_mec/models/api_responses/v3/credentials.dart';
import 'package:cv_mec/models/api_responses/v3/message_topics.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_config.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_version.dart';
import 'package:cv_mec/models/api_responses/v3/provider_info.dart';
import 'package:cv_mec/models/mqtt/api_provider_agent.dart';
import 'package:cv_mec/models/mqtt/connection_credentials.dart';
import 'package:cv_mec/models/mqtt/username_connection_credentials.dart';
import 'package:cv_mec/services/api_service.dart';
import 'package:cv_mec/services/asn_service.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:cv_mec/services/mqtt_service.dart';
import 'package:cv_mec/services/timing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class FakeSettingsController extends GetxController implements SettingsController {
  @override
  RxString deviceID = 'test-device'.obs;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeLoggingService extends GetxService implements LoggingService {
  final List<String> warnings = [];

  @override
  void logInfo(String message) {}
  @override
  void logDebug(String message) {}
  @override
  void logWarning(String message) {
    warnings.add(message);
  }
  @override
  void logError(String message) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeTiming extends GetxController implements Timing {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAsnService extends GetxController implements ASNService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeApiService extends GetxController implements ApiService {
  @override
  Future<MessageTopics?> getMessageTopicsByPath(String path) async =>
      MessageTopics(provider: 'av', publish: [], subscribe: []);

  @override
  Future<List<AclRule>?> getProviderAclRulesByPath(String path) async => [AclRule.fromJson({})];

  @override
  Future<Credentials?> getProviderCredentialsByPath(String path) async => Credentials.fromJson({
        'provider': 'av',
        'credentialRole': 'user',
        'mqtt': {'username': 'user', 'password': 'pass'},
      });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RecordingMqttService extends MqttService {
  final List<({String url, bool useTls, MqttVersion version})> calls = [];

  @override
  Future<int> connect(
    String connectionURL,
    ConnectionCredentials? credentials, {
    bool useTls = false,
    MqttVersion version = MqttVersion.V3_1_1,
  }) async {
    calls.add((url: connectionURL, useTls: useTls, version: version));
    return 0;
  }
}

MqttConfig mqttConfig(String protocol, bool tls, {String version = 'V3_1_1'}) => MqttConfig.fromJson({
      'connectionSource': 'STATIC',
      'host': 'broker.example.com',
      'protocol': protocol,
      'port': 8883,
      'tls': tls,
      'authType': 'USERNAME_PASSWORD',
      'version': version,
    });

void main() {
  // First byte sent by a client: an MQTT CONNECT packet or a TLS handshake record
  const mqttConnect = 0x10;
  const tlsHandshake = 0x16;

  setUp(() {
    Get.put<LoggingService>(FakeLoggingService());
    Get.put<SettingsController>(FakeSettingsController());
    Get.put<Timing>(FakeTiming());
    Get.put<ApiService>(FakeApiService());
    Get.put<ASNService>(FakeAsnService());
  });

  tearDown(() => Get.reset());

  test('TLS is required when either the tls flag or the protocol asks for it', () {
    expect(mqttConfig('ssl', true).requiresTls, isTrue);
    expect(mqttConfig('ssl', false).requiresTls, isTrue);
    expect(mqttConfig('tcp', true).requiresTls, isTrue);
    expect(mqttConfig('tcp', false).requiresTls, isFalse);
  });

  group('MqttService.connect', () {
    late ServerSocket server;
    late Completer<List<int>> firstPacket;

    // Stands in for a plaintext broker: accepts any MQTT login and drops anything else.
    setUp(() async {
      firstPacket = Completer<List<int>>();
      server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((socket) {
        socket.listen((data) {
          if (firstPacket.isCompleted) return;
          firstPacket.complete(List<int>.from(data));
          if (data.first == mqttConnect) {
            final isV5 = data.length > 8 && data[8] == 0x05;
            socket.add(isV5 ? [0x20, 0x03, 0x00, 0x00, 0x00] : [0x20, 0x02, 0x00, 0x00]); // CONNACK
          } else {
            socket.destroy();
          }
        }, onError: (_) {});
      });
    });

    tearDown(() => server.close());

    for (final credentials in [UsernameConnectionCredentials('user', 'pass'), null]) {
      final login = credentials == null ? 'anonymous' : 'username/password';

      test('stays in plaintext without TLS ($login)', () async {
        final service = MqttService();
        final result = await service.connect('tcp://127.0.0.1:${server.port}', credentials);

        expect(result, 0);
        final packet = await firstPacket.future;
        expect(packet.first, mqttConnect);
        expect(packet[8], 0x04); // MQTT 3.1.1 protocol level
        service.disconnect();
      });

      test('connects using MQTT 5 when requested ($login)', () async {
        final service = MqttService();
        final result = await service.connect(
          'tcp://127.0.0.1:${server.port}',
          credentials,
          version: MqttVersion.V5,
        );

        expect(result, 0);
        final packet = await firstPacket.future;
        expect(packet.first, mqttConnect);
        expect(packet[8], 0x05); // MQTT 5 protocol level
        service.disconnect();
      });

      test('starts a TLS handshake and never falls back to plaintext ($login)', () async {
        final service = MqttService();
        final result = await service.connect('ssl://127.0.0.1:${server.port}', credentials, useTls: true);

        expect(result, 2);
        expect((await firstPacket.future).first, tlsHandshake);
        // The ETX client certificate is added to the default context, so it must not be used here
        expect(service.client!.securityContext, isNot(same(SecurityContext.defaultContext)));
        expect(service.client!.onBadCertificate, isNull);
      });

      test('starts a TLS handshake for MQTT 5 ($login)', () async {
        final service = MqttService();
        final result = await service.connect(
          'ssl://127.0.0.1:${server.port}',
          credentials,
          useTls: true,
          version: MqttVersion.V5,
        );

        expect(result, 2);
        expect((await firstPacket.future).first, tlsHandshake);
        expect(service.client5!.securityContext, isNot(same(SecurityContext.defaultContext)));
        expect(service.client5!.onBadCertificate, isNull);
      });
    }

    test('logs broker disconnect reason code and reason string for MQTT 5', () async {
      final disconnectServer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(disconnectServer.close);

      disconnectServer.listen((socket) {
        socket.listen((data) {
          if (data.first == mqttConnect) {
            socket.add([0x20, 0x03, 0x00, 0x00, 0x00]); // MQTT 5 CONNACK success
            // Send MQTT 5 DISCONNECT with reason code 0x8E (sessionTakenOver) + Reason String property (0x1F)
            const reasonText = 'duplicate client id';
            final reasonBytes = reasonText.codeUnits;
            final props = [0x1F, 0x00, reasonBytes.length, ...reasonBytes];
            final packet = [0xE0, 1 + 1 + props.length, 0x8E, props.length, ...props];
            Future<void>.delayed(const Duration(milliseconds: 50), () {
              socket.add(packet);
              socket.close();
            });
          }
        }, onError: (_) {});
      });

      final logger = Get.find<LoggingService>() as FakeLoggingService;
      final service = MqttService();
      final result = await service.connect(
        'tcp://127.0.0.1:${disconnectServer.port}',
        null,
        version: MqttVersion.V5,
      );
      expect(result, 0);

      // Wait briefly for the broker-initiated DISCONNECT packet to be processed
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while (service.isConnected && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      expect(service.isConnected, isFalse);
      expect(
        logger.warnings.any(
          (msg) =>
              msg.contains('Broker initiated disconnection') &&
              msg.contains('sessionTakenOver') &&
              msg.contains('duplicate client id'),
        ),
        isTrue,
        reason: 'Warnings logged: ${logger.warnings}',
      );
    });
  });

  group('ApiProviderAgent.connect', () {
    Future<(int, RecordingMqttService)> connectProvider(
      String protocol,
      bool tls, {
      String version = 'V3_1_1',
    }) async {
      final agent = ApiProviderAgent(
        ProviderInfo(
          key: 'av',
          type: 'AV',
          displayName: 'AV',
          enabled: true,
          mqtt: mqttConfig(protocol, tls, version: version),
          payloadFormat: 'UNSIGNED_UPER',
          aclRulesPath: '/acl-rules',
          messageTopicsPath: '/message-topics',
          credentialsPath: '/credentials',
        ),
        (_, __, ___, ____, _____, ______) {},
      );
      final mqttService = RecordingMqttService();
      agent.mqttService = mqttService;
      return (await agent.connect(), mqttService);
    }

    test('requests TLS for a TLS provider', () async {
      final (result, mqttService) = await connectProvider('ssl', true);
      expect(result, 0);
      expect(mqttService.calls, [(url: 'ssl://broker.example.com:8883', useTls: true, version: MqttVersion.V3_1_1)]);
    });

    test('requests MQTT 5 and TLS when provider specifies V5', () async {
      final (result, mqttService) = await connectProvider('ssl', true, version: 'V5');
      expect(result, 0);
      expect(mqttService.calls, [(url: 'ssl://broker.example.com:8883', useTls: true, version: MqttVersion.V5)]);
    });

    test('keeps a plaintext provider in plaintext', () async {
      final (result, mqttService) = await connectProvider('tcp', false);
      expect(result, 0);
      expect(mqttService.calls, [(url: 'tcp://broker.example.com:8883', useTls: false, version: MqttVersion.V3_1_1)]);
    });

    test('refuses wss instead of connecting in plaintext', () async {
      final (result, mqttService) = await connectProvider('wss', false);
      expect(result, isNot(0));
      expect(mqttService.calls, isEmpty);
    });
  });
}
