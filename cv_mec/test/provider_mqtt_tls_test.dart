import 'dart:async';
import 'dart:io';

import 'package:cv_mec/controllers/settings_controller.dart';
import 'package:cv_mec/models/api_responses/v3/acl_rule.dart';
import 'package:cv_mec/models/api_responses/v3/credentials.dart';
import 'package:cv_mec/models/api_responses/v3/message_topics.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_config.dart';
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
  @override
  void logInfo(String message) {}
  @override
  void logDebug(String message) {}
  @override
  void logWarning(String message) {}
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
  final List<({String url, bool useTls})> calls = [];

  @override
  Future<int> connect(String connectionURL, ConnectionCredentials? credentials, {bool useTls = false}) async {
    calls.add((url: connectionURL, useTls: useTls));
    return 0;
  }
}

MqttConfig mqttConfig(String protocol, bool tls) => MqttConfig.fromJson({
      'connectionSource': 'STATIC',
      'host': 'broker.example.com',
      'protocol': protocol,
      'port': 8883,
      'tls': tls,
      'authType': 'USERNAME_PASSWORD',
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
    late Completer<int> firstByte;

    // Stands in for a plaintext broker: accepts any MQTT login and drops anything else.
    setUp(() async {
      firstByte = Completer<int>();
      server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((socket) {
        socket.listen((data) {
          if (firstByte.isCompleted) return;
          firstByte.complete(data.first);
          if (data.first == mqttConnect) {
            socket.add([0x20, 0x02, 0x00, 0x00]); // CONNACK, connection accepted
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
        expect(await firstByte.future, mqttConnect);
        service.disconnect();
      });

      test('starts a TLS handshake and never falls back to plaintext ($login)', () async {
        final service = MqttService();
        final result = await service.connect('ssl://127.0.0.1:${server.port}', credentials, useTls: true);

        expect(result, 2);
        expect(await firstByte.future, tlsHandshake);
        // The ETX client certificate is added to the default context, so it must not be used here
        expect(service.client!.securityContext, isNot(same(SecurityContext.defaultContext)));
        expect(service.client!.onBadCertificate, isNull);
      });
    }
  });

  group('ApiProviderAgent.connect', () {
    Future<(int, RecordingMqttService)> connectProvider(String protocol, bool tls) async {
      final agent = ApiProviderAgent(
        ProviderInfo(
          key: 'av',
          type: 'AV',
          displayName: 'AV',
          enabled: true,
          mqtt: mqttConfig(protocol, tls),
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
      expect(mqttService.calls, [(url: 'ssl://broker.example.com:8883', useTls: true)]);
    });

    test('keeps a plaintext provider in plaintext', () async {
      final (result, mqttService) = await connectProvider('tcp', false);
      expect(result, 0);
      expect(mqttService.calls, [(url: 'tcp://broker.example.com:8883', useTls: false)]);
    });

    test('refuses wss instead of connecting in plaintext', () async {
      final (result, mqttService) = await connectProvider('wss', false);
      expect(result, isNot(0));
      expect(mqttService.calls, isEmpty);
    });
  });
}
