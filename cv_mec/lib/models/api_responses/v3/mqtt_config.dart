import 'mqtt_auth_type.dart';
import 'connection_source.dart';

class MqttConfig {
  final ConnectionSource connectionSource;
  final String host;
  final String protocol;
  final int port;
  final bool tls;
  final MQTTAuthType authType;

  MqttConfig({
    required this.connectionSource,
    required this.host,
    required this.protocol,
    required this.port,
    required this.tls,
    required this.authType,
  });

  factory MqttConfig.fromJson(Map<String, dynamic> json) {
    final authTypeString = json['authType'] as String? ?? 'USERNAME_PASSWORD';
    final authType = MQTTAuthType.values.firstWhere(
      (e) => e.toString().split('.').last == authTypeString,
      orElse: () => MQTTAuthType.USERNAME_PASSWORD,
    );

    final connectionSourceString = json['connectionSource'] as String? ?? 'STATIC';
    final connectionSource = ConnectionSource.values.firstWhere(
      (e) => e.toString().split('.').last == connectionSourceString,
      orElse: () => ConnectionSource.STATIC,
    );

    return MqttConfig(
      connectionSource: connectionSource,
      host: json['host'] as String? ?? '',
      protocol: json['protocol'] as String? ?? 'tcp',
      port: json['port'] as int? ?? 1883,
      tls: json['tls'] as bool? ?? false,
      authType: authType,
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
    };
  }
}
