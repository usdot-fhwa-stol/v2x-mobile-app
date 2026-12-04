class CredentialsResponse {
  final String username;
  final String password;
  final Map<String, dynamic> additionalProperties;

  CredentialsResponse({
    required this.username,
    required this.password,
    required this.additionalProperties,
  });

  factory CredentialsResponse.fromJson(Map<String, dynamic> json) {
    final username = json['username'] as String?;
    final password = json['password'] as String?;
    
    if (username == null || password == null) {
      throw Exception('Missing required credential fields: username and/or password');
    }

    final Map<String, dynamic> additionalProperties = {};
    json.forEach((key, value) {
      if (key != 'username' && key != 'password') {
        additionalProperties[key] = value;
      }
    });

    return CredentialsResponse(
      username: username,
      password: password,
      additionalProperties: additionalProperties,
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = {
      'username': username,
      'password': password,
    };
    json.addAll(additionalProperties);
    return json;
  }
}
