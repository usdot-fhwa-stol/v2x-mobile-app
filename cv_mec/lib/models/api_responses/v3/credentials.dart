class MqttCredentials {
  final String username;
  final String password;

  MqttCredentials({
    required this.username,
    required this.password,
  });

  factory MqttCredentials.fromJson(Map<String, dynamic> json) {
    final username = json['username'] as String?;
    final password = json['password'] as String?;

    if (username == null || password == null) {
      throw Exception('Missing required MQTT credential fields: username and/or password');
    }

    return MqttCredentials(
      username: username,
      password: password,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'username': username,
      'password': password,
    };
  }
}

class Credentials {
  final String provider;
  final String credentialRole;
  final MqttCredentials mqtt;
  final Map<String, dynamic> additionalProperties;

  Credentials({
    required this.provider,
    required this.credentialRole,
    required this.mqtt,
    required this.additionalProperties,
  });

  factory Credentials.fromJson(Map<String, dynamic> json) {
    final provider = json['provider'] as String?;
    final credentialRole = json['credentialRole'] as String?;
    final mqttJson = json['mqtt'] as Map<String, dynamic>?;

    if (provider == null || credentialRole == null || mqttJson == null) {
      throw Exception(
        'Missing required credential fields: provider, credentialRole, and/or mqtt',
      );
    }

    final mqtt = MqttCredentials.fromJson(mqttJson);

    final Map<String, dynamic> additionalProperties = {};
    json.forEach((key, value) {
      if (key != 'provider' && key != 'credentialRole' && key != 'mqtt') {
        additionalProperties[key] = value;
      }
    });

    return Credentials(
      provider: provider,
      credentialRole: credentialRole,
      mqtt: mqtt,
      additionalProperties: additionalProperties,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = {
      'provider': provider,
      'credentialRole': credentialRole,
      'mqtt': mqtt.toJson(),
    };
    json.addAll(additionalProperties);
    return json;
  }
}
