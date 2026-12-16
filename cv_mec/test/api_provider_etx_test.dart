import 'package:cv_mec/controllers/settings_controller.dart';
import 'package:cv_mec/models/api_responses/v3/acl_rule.dart';
import 'package:cv_mec/models/api_responses/v3/connection_source.dart';
import 'package:cv_mec/models/api_responses/v3/message_topic.dart';
import 'package:cv_mec/models/api_responses/v3/message_topics.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_auth_type.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_config.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_version.dart';
import 'package:cv_mec/models/api_responses/v3/payload_encoding.dart';
import 'package:cv_mec/models/api_responses/v3/payload_format.dart';
import 'package:cv_mec/models/api_responses/v3/provider_info.dart';
import 'package:cv_mec/models/etx/full_registration.dart';
import 'package:cv_mec/models/etx/registration.dart';
import 'package:cv_mec/models/etx/registration_retrieval_exception.dart';
import 'package:cv_mec/models/mqtt/api_provider_agent.dart';
import 'package:cv_mec/models/mqtt/certificate_connection_credentials.dart';
import 'package:cv_mec/models/mqtt/connection_credentials.dart';
import 'package:cv_mec/models/msg_types.dart';
import 'package:cv_mec/services/api_service.dart';
import 'package:cv_mec/services/asn_service.dart';
import 'package:cv_mec/services/file_service.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:cv_mec/services/mqtt_service.dart';
import 'package:cv_mec/services/param_controller.dart';
import 'package:cv_mec/services/timing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:typed_data/typed_data.dart';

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
  void addToAppLog(String message) {}
  @override
  void showWarning(String message) {}
  @override
  void showError(String message) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSettingsController extends GetxController implements SettingsController {
  @override
  RxString deviceID = 'test-device'.obs;
  @override
  Rx<bool> vzMode = false.obs;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeParamController extends GetxController implements ParamController {
  @override
  RxString clientType = 'Vehicle'.obs;
  @override
  RxString clientSubtype = 'PassengerCar'.obs;
  @override
  Rx<bool> manualRegistrationMode = true.obs;
  @override
  RxDouble registrationLatitude = 42.3314.obs;
  @override
  RxDouble registrationLongitude = (-83.0458).obs;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeTiming extends GetxController implements Timing {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAsnService extends GetxController implements ASNService {
  @override
  List<int>? extractMessageFrame(List<int> bytes, MsgType messageType) => bytes;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class InMemoryFileService extends GetxService implements FileService {
  final Map<String, Registration> stored = {};
  int saveCount = 0;

  @override
  Future<bool> checkIfRegistrationExists({String? providerKey}) async {
    return stored.containsKey(providerKey ?? '');
  }

  @override
  Future<void> saveRegistration(Registration registration, {String? providerKey}) async {
    saveCount++;
    stored[providerKey ?? ''] = registration;
  }

  @override
  Future<Registration> getRegistration({String? providerKey}) async {
    return stored[providerKey ?? '']!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeEtxApiService extends GetxController implements ApiService {
  int getRegistrationCalls = 0;
  int checkRegistrationCalls = 0;
  int getConnectionCalls = 0;
  String? lastRegistrationPath;
  String? lastCheckPath;
  String? lastConnectionPath;
  String? lastNetworkType;
  bool throwOnCheckRegistration = false;

  final Certificates certs = Certificates(
    ca: '---CA---',
    cert: '---CERT---',
    key: '---KEY---',
  );

  @override
  Future<MessageTopics?> getMessageTopicsByPath(String path) async => MessageTopics(
        provider: 'etx',
        publish: [
          MessageTopic(
            messageType: MsgType.BSM,
            messageId: 20,
            topic: r'vzimp/1/GeoRelevance/${clientType}/${clientSubtype}/Public/j2735_gr/BSM',
            payloadFormat: PayloadFormat.GEO_ROUTED_PROTO_UNSIGNED_UPER,
            payloadEncoding: PayloadEncoding.BINARY,
          ),
          MessageTopic(
            messageType: MsgType.PSM,
            messageId: 32,
            topic: 'vzimp/1/GeoRelevance/{clientType}/{clientSubtype}/Public/j2735_gr/PSM',
            payloadFormat: PayloadFormat.GEO_ROUTED_PROTO_UNSIGNED_UPER,
            payloadEncoding: PayloadEncoding.BINARY,
          ),
        ],
        subscribe: [
          MessageTopic(
            messageType: MsgType.BSM,
            messageId: 20,
            topic: 'vzimp/1/GeoRelevance/+/+/Public/j2735_gr/BSM',
            payloadFormat: PayloadFormat.GEO_ROUTED_PROTO_UNSIGNED_UPER,
            payloadEncoding: PayloadEncoding.BINARY,
          ),
        ],
      );

  @override
  Future<List<AclRule>?> getProviderAclRulesByPath(String path) async => [
        // ETX v2 ACL rules omit the geohash object, leaving symbol == ''
        AclRule.fromJson({
          'publish': ['vzimp/1/GeoRelevance/Vehicle/PassengerCar/Public/j2735_gr/BSM'],
          'subscribe': ['vzimp/1/GeoRelevance/+/+/Public/j2735_gr/BSM'],
        }),
      ];

  @override
  Future<Registration?> getRegistration(
    String clientType,
    String clientSubtype, {
    String path = '/prd/v2/registration',
  }) async {
    getRegistrationCalls++;
    lastRegistrationPath = path;
    return Registration(deviceID: 'etx-device-123', certificates: certs);
  }

  @override
  Future<FullRegistration?> checkRegistration(
    String deviceID, {
    String path = '/prd/v2/registration',
  }) async {
    checkRegistrationCalls++;
    lastCheckPath = path;
    if (throwOnCheckRegistration) {
      throw RegistrationRetrievalException('temporary failure');
    }
    return FullRegistration(
      deviceID: deviceID,
      certificates: certs,
      clientType: 'Vehicle',
      clientSubtype: 'PassengerCar',
      vendorID: 'vendor-1',
    );
  }

  @override
  Future<String?> getConnection(
    String deviceID,
    double lat,
    double long,
    String networkType, {
    String path = '/prd/v2/connection',
  }) async {
    getConnectionCalls++;
    lastConnectionPath = path;
    lastNetworkType = networkType;
    return 'ssl://etx-broker.example.com:8883';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RecordingMqttService extends MqttService {
  String? connectedUrl;
  ConnectionCredentials? connectedCredentials;
  bool? connectedUseTls;
  MqttVersion? connectedVersion;
  bool connected = false;
  final List<String> publishedTopics = [];

  @override
  bool get isConnected => connected;

  @override
  Future<int> connect(
    String connectionURL,
    ConnectionCredentials? credentials, {
    bool useTls = false,
    MqttVersion version = MqttVersion.V3_1_1,
  }) async {
    connectedUrl = connectionURL;
    connectedCredentials = credentials;
    connectedUseTls = useTls;
    connectedVersion = version;
    connected = true;
    return 0;
  }

  @override
  int publishBytes(
    Uint8Buffer message,
    String topicName, {
    int qos = 0,
    bool retain = false,
    int? messageExpirySeconds,
  }) {
    publishedTopics.add(topicName);
    return 1;
  }
}

ProviderInfo etxProviderInfo() => ProviderInfo(
      key: 'etx',
      type: 'ETX',
      displayName: 'Verizon ETX',
      enabled: true,
      mqtt: MqttConfig(
        connectionSource: ConnectionSource.ETX_CONNECTION,
        host: '',
        protocol: 'ssl',
        port: 8883,
        tls: true,
        authType: MQTTAuthType.CLIENT_CERT,
      ),
      payloadFormat: 'GEO_ROUTED_PROTO_UNSIGNED_UPER',
      aclRulesPath: '/prd/v3/providers/etx/acl-rules',
      messageTopicsPath: '/prd/v3/providers/etx/message-topics',
      registrationPath: '/prd/v3/providers/etx/registration',
      connectionPath: '/prd/v3/providers/etx/connection',
    );

void main() {
  late FakeEtxApiService apiService;
  late InMemoryFileService fileService;
  late FakeSettingsController settingsController;

  setUp(() {
    apiService = FakeEtxApiService();
    fileService = InMemoryFileService();
    settingsController = FakeSettingsController();

    Get.put<LoggingService>(FakeLoggingService());
    Get.put<SettingsController>(settingsController);
    Get.put<ParamController>(FakeParamController());
    Get.put<Timing>(FakeTiming());
    Get.put<ApiService>(apiService);
    Get.put<ASNService>(FakeAsnService());
    Get.put<FileService>(fileService);
  });

  tearDown(() => Get.reset());

  test('downloads ETX credentials from registrationPath, saves them locally, and connects via connectionPath', () async {
    final agent = ApiProviderAgent(etxProviderInfo(), (_, __, ___, ____, _____, ______) {});
    final mqttService = RecordingMqttService();
    agent.mqttService = mqttService;

    final result = await agent.connect();

    expect(result, 0);
    expect(apiService.getRegistrationCalls, 1);
    expect(apiService.lastRegistrationPath, '/prd/v3/providers/etx/registration');
    expect(apiService.checkRegistrationCalls, 1);
    expect(apiService.lastCheckPath, '/prd/v3/providers/etx/registration');
    expect(apiService.getConnectionCalls, 1);
    expect(apiService.lastConnectionPath, '/prd/v3/providers/etx/connection');
    expect(apiService.lastNetworkType, 'non-VZ');

    // Stored locally under provider key 'etx'
    expect(await fileService.checkIfRegistrationExists(providerKey: 'etx'), isTrue);
    expect((await fileService.getRegistration(providerKey: 'etx')).deviceID, 'etx-device-123');

    // Connected with CertificateConnectionCredentials and dynamic ETX URL
    expect(mqttService.connectedUrl, 'ssl://etx-broker.example.com:8883');
    expect(mqttService.connectedCredentials, isA<CertificateConnectionCredentials>());
    final certCreds = mqttService.connectedCredentials as CertificateConnectionCredentials;
    expect(certCreds.deviceId, 'etx-device-123');
    expect(certCreds.certificate, '---CERT---');
    expect(certCreds.privateKey, '---KEY---');
    expect(certCreds.certificateAuthority, '---CA---');

    // Non-geohash topics are preserved even when ETX ACL rules omit geohash symbol
    expect(agent.nonGeohashTopics.length, 1);

    // Client type/subtype placeholders are substituted from fullRegistration
    expect(
      agent.publishTemplateTopics.map((t) => t.topic).toList(),
      [
        'vzimp/1/GeoRelevance/Vehicle/PassengerCar/Public/j2735_gr/BSM',
        'vzimp/1/GeoRelevance/Vehicle/PassengerCar/Public/j2735_gr/PSM',
      ],
    );

    agent.setPosition(Position(
      longitude: -83.0458,
      latitude: 42.3314,
      timestamp: DateTime.now().toUtc(),
      accuracy: 1.0,
      altitude: 0.0,
      altitudeAccuracy: 1.0,
      heading: 0.0,
      headingAccuracy: 1.0,
      speed: 0.0,
      speedAccuracy: 1.0,
    ));

    final sentBsmTopic = agent.sendMessage([0x00, 0x14, 0x01, 0x02], MsgType.BSM, DateTime.now().toUtc());
    final sentPsmTopic = agent.sendMessage([0x00, 0x20, 0x01, 0x02], MsgType.PSM, DateTime.now().toUtc());
    expect(sentBsmTopic, 'vzimp/1/GeoRelevance/Vehicle/PassengerCar/Public/j2735_gr/BSM');
    expect(sentPsmTopic, 'vzimp/1/GeoRelevance/Vehicle/PassengerCar/Public/j2735_gr/PSM');
    expect(mqttService.publishedTopics, [
      'vzimp/1/GeoRelevance/Vehicle/PassengerCar/Public/j2735_gr/BSM',
      'vzimp/1/GeoRelevance/Vehicle/PassengerCar/Public/j2735_gr/PSM',
    ]);
  });

  test('reuses locally cached ETX registration without re-registering', () async {
    await fileService.saveRegistration(
      Registration(deviceID: 'cached-etx-id', certificates: apiService.certs),
      providerKey: 'etx',
    );
    settingsController.vzMode.value = true;

    final agent = ApiProviderAgent(etxProviderInfo(), (_, __, ___, ____, _____, ______) {});
    final mqttService = RecordingMqttService();
    agent.mqttService = mqttService;

    final result = await agent.connect();

    expect(result, 0);
    expect(apiService.getRegistrationCalls, 0);
    expect(apiService.checkRegistrationCalls, 1);
    expect(apiService.lastNetworkType, 'VZ');
    expect((mqttService.connectedCredentials as CertificateConnectionCredentials).deviceId, 'cached-etx-id');
  });

  test('fails cleanly and preserves cached registration when checkRegistration throws', () async {
    await fileService.saveRegistration(
      Registration(deviceID: 'cached-etx-id', certificates: apiService.certs),
      providerKey: 'etx',
    );
    apiService.throwOnCheckRegistration = true;

    final agent = ApiProviderAgent(etxProviderInfo(), (_, __, ___, ____, _____, ______) {});
    final mqttService = RecordingMqttService();
    agent.mqttService = mqttService;

    final result = await agent.connect();

    expect(result, 3);
    expect(apiService.getRegistrationCalls, 0);
    expect(mqttService.connectedUrl, isNull);
    expect((await fileService.getRegistration(providerKey: 'etx')).deviceID, 'cached-etx-id');
  });
}
