import 'mqtt_config.dart';
import 'mqtt_auth_type.dart';
import 'connection_source.dart';

class ProviderInfo {
  final String key;
  final String type;
  final String displayName;
  final bool enabled;
  final MqttConfig mqtt;
  final String payloadFormat;
  final String aclRulesPath;
  final String messageTopicsPath;
  final String? credentialsPath;
  final String? registrationPath;
  final String? connectionPath;

  ProviderInfo({
    required this.key,
    required this.type,
    required this.displayName,
    required this.enabled,
    required this.mqtt,
    required this.payloadFormat,
    required this.aclRulesPath,
    required this.messageTopicsPath,
    this.credentialsPath,
    this.registrationPath,
    this.connectionPath,
  });

  bool isMqttConfigValid(){
    if (credentialsPath == null && mqtt.authType == MQTTAuthType.USERNAME_PASSWORD){
      // Credentials are required for USERNAME_PASSWORD auth type
      return false;
    }

    if (registrationPath == null && mqtt.authType == MQTTAuthType.CLIENT_CERT){
      // Registration is required for CLIENT_CERT auth type
      return false;
    }

    return true;
  }


  factory ProviderInfo.fromJson(Map<String, dynamic> json) {
    return ProviderInfo(
      key: json['key'] as String? ?? '',
      type: json['type'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? false,
      mqtt: json['mqtt'] != null 
          ? MqttConfig.fromJson(json['mqtt'] as Map<String, dynamic>)
          : MqttConfig(
              connectionSource: ConnectionSource.STATIC,
              host: '',
              protocol: 'tcp',
              port: 1883,
              tls: false,
              authType: MQTTAuthType.USERNAME_PASSWORD,
            ),
      payloadFormat: json['payloadFormat'] as String? ?? '',
      aclRulesPath: json['aclRulesPath'] as String? ?? '',
      messageTopicsPath: json['messageTopicsPath'] as String? ?? '',
      credentialsPath: json['credentialsPath'] as String?,
      registrationPath: json['registrationPath'] as String?,
      connectionPath: json['connectionPath'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'key': key,
      'type': type,
      'displayName': displayName,
      'enabled': enabled,
      'mqtt': mqtt.toJson(),
      'payloadFormat': payloadFormat,
      'aclRulesPath': aclRulesPath,
      'messageTopicsPath': messageTopicsPath,
      if (credentialsPath != null) 'credentialsPath': credentialsPath,
      if (registrationPath != null) 'registrationPath': registrationPath,
      if (connectionPath != null) 'connectionPath': connectionPath,
    };
  }
}
