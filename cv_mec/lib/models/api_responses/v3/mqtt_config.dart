import 'mqtt_auth_type.dart';
import 'connection_source.dart';
import 'mqtt_version.dart';

class MqttConfig {
  final ConnectionSource connectionSource;
  final String host;
  final String protocol;
  final int port;
  final bool tls;
  final MQTTAuthType authType;
  final MqttVersion version;

  MqttConfig({
    required this.connectionSource,
    required this.host,
    required this.protocol,
    required this.port,
    required this.tls,
    required this.authType,
    this.version = MqttVersion.V3_1_1,
  });

  /// Whether the broker connection must be encrypted. Either setting is enough, so that a
  /// provider whose protocol and tls flag disagree is never connected in plaintext.
  bool get requiresTls => tls || protocol.toLowerCase() == 'ssl';

  factory MqttConfig.fromJson(Map<String, dynamic> json) {
    final authTypeString = json['authType'] as String? ?? 'NONE';
    final authType = MQTTAuthType.values.firstWhere(
      (e) => e.toString().split('.').last == authTypeString,
      orElse: () => MQTTAuthType.NONE,
    );

    final connectionSourceString = json['connectionSource'] as String? ?? 'STATIC';
    final connectionSource = ConnectionSource.values.firstWhere(
      (e) => e.toString().split('.').last == connectionSourceString,
      orElse: () => ConnectionSource.STATIC,
    );

    final versionString = json['version'] as String? ?? 'V3_1_1';
    final version = MqttVersion.values.firstWhere(
      (e) => e.toString().split('.').last == versionString,
      orElse: () => MqttVersion.V3_1_1,
    );

    final tls = json['tls'] as bool? ?? false;

    return MqttConfig(
      connectionSource: connectionSource,
      host: json['host'] as String? ?? '',
      protocol: json['protocol'] as String? ?? (tls ? 'ssl' : 'tcp'),
      port: json['port'] as int? ?? (tls ? 8883 : 1883),
      tls: tls,
      authType: authType,
      version: version,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'connectionSource': connectionSource.toString().split('.').last,
      'host': host,
      'protocol': protocol,
      'port': port,
      'tls': tls,
      'authType': authType.toString().split('.').last,
      'version': version.toString().split('.').last,
    };
  }
}
