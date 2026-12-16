import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cv_mec/models/api_responses/v3/acl_rule.dart';
import 'package:cv_mec/models/api_responses/v3/credentials.dart';
import 'package:cv_mec/models/api_responses/v3/message_topics.dart';
import 'package:cv_mec/models/etx/registration_retrieval_exception.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:cv_mec/controllers/settings_controller.dart';
import 'package:cv_mec/models/api_responses/mqtt_permission.dart';
import 'package:cv_mec/models/api_responses/path_response/path_response.dart';
import 'package:cv_mec/models/api_responses/secrets/secret_response.dart';
import 'package:cv_mec/models/api_responses/v3/provider_info.dart';
import 'package:cv_mec/models/etx/full_registration.dart';
import 'package:cv_mec/models/etx/registration.dart';
import 'package:get/get.dart';
import 'package:http/io_client.dart';
import 'package:http/http.dart' as http;

class ApiService extends GetxController {
  SettingsController settingsController = Get.find<SettingsController>();
  LoggingService loggingService = Get.find<LoggingService>();
  String? token;

  late final http.Client _client = _buildClient();

  http.Client _buildClient(){
    final ioClient = HttpClient();

    ioClient.badCertificateCallback = (X509Certificate cer, String host, int port){
      // Only allow bad certificates if explicitly enabled via environment variable
      final allowInvalidApiCertificate = (dotenv.env['ALLOW_INVALID_API_CERTIFICATE'] ?? '').toLowerCase() == 'true';
      if (!allowInvalidApiCertificate) {
        return false;
      }

      // Even when enabled, only allow for the configured API host
      final configuredHost = Uri.tryParse(settingsController.baseUri.value)?.host;
      return configuredHost != null && configuredHost == host;
    };

    return IOClient(ioClient);
  }


  Future<bool> setupToken() async {
    for(int i =0; i<3; i++){
      token = await getToken();
      if(token != null) break;
      loggingService.addToAppLog("Retrying to get API Token - Attempt ${i+1}/3");
      await Future.delayed(Duration(seconds: 3));
    }

    return token != null;
  }

  Future<String?> getToken() async {
    try {
      loggingService.addToAppLog("generating token from api");

      String uri = "${settingsController.baseUri.value}/auth/token";
      final Map<String, String> headers = {"Content-Type": "application/json", "Accept": "application/json"};

      final Map<String, String> body = {
        "username": settingsController.username.value,
        "password": settingsController.password.value,
      };

      try {
        loggingService.addToAppLog("Sending Token Request to API $uri");
        var response = await _client.post(Uri.parse(uri), headers: headers, body: json.encode(body));
        loggingService.addToAppLog("Received Response");
        if (response.statusCode == 200) {
          Map<String, dynamic> responseObject = jsonDecode(response.body.toString());
          if (responseObject.containsKey("access_token")) {
            loggingService.addToAppLog("Token Generated Successfully");
            return responseObject["access_token"];
          }else{
            loggingService.addToAppLog("Token not found in response ${response.body.toString()}");
          }
        }else{
          loggingService.showError("Error Generating Token: ${response.statusCode} ${response.body.toString()}");
        }
      } catch (e) {
        loggingService.showError("Error Generating Token: $e");
        return null;
      }

      return null;
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to register app with API: $e");
      return null;
    }
  }

  // This function checks the registration for a given device ID and provides the full registration details if available.
  // If registration is not found, it returns null to indicate that a new registration is needed.
  // Throws RegistrationRetrievalException if there is an error while checking the registration.
  Future<FullRegistration?> checkRegistration(
    String deviceID, {
    String path = '/prd/v2/registration',
  }) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Checking Device Registration");
      final String uri = "${settingsController.baseUri.value}$path?DeviceID=$deviceID";
      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);
      
      if (response.statusCode == 200) {
        dynamic registrationDynamic = jsonDecode(response.body.toString());

        FullRegistration registration = FullRegistration.fromJson(registrationDynamic);

        return registration;
      } else if (response.statusCode == 403) {
        loggingService.showWarning("This device does not belong to this vendor. System will invalidate current registration and request a new one.");
        return null;
      } else if (response.statusCode == 404) {
        loggingService.showError("Registration not found for Device ID: $deviceID");
        return null; // Return null only if the registration is not available. This will indicate to caller that a new registration is needed.
      } else {
        loggingService.showError("Error Code ${response.statusCode} ${response.body.toString()}");
        throw Exception("Error checking registration for $deviceID: ${response.statusCode} ${response.body.toString()}");
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to register app with API: $e");
      throw RegistrationRetrievalException("Error checking registration: $e");
    } catch (e) {
      loggingService.showError("Unable to Register app for unknown reasons $e");
      throw RegistrationRetrievalException("Unable to Register app for unknown reasons $e");
    }
  }


  Future<Registration?> getRegistration(
    String clientType,
    String clientSubtype, {
    String path = '/prd/v2/registration',
  }) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Registering Device");
      final String uri = "${settingsController.baseUri.value}$path";
      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      final String body = jsonEncode({
        "ClientType": clientType,
        "ClientSubtype": clientSubtype,
      });

      var response = await _client.post(Uri.parse(uri), headers: headers, body: body);

      if (response.statusCode == 200) {
        dynamic registrationDynamic = jsonDecode(response.body.toString());

        Registration registration = Registration.fromJson(registrationDynamic);

        return registration;
      } else {
        loggingService.showError(response.body.toString());
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to register app with API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Unable to Register app for unknown reasons $e");
      return null;
    }
  }

  Future<Registration?> updateRegistration(
    String deviceID, {
    String path = '/prd/v2/registration',
  }) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Updating Device Registration");
      final String uri = "${settingsController.baseUri.value}$path";
      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      final String body = jsonEncode({
        "DeviceID": deviceID
      });

      var response = await _client.put(Uri.parse(uri), headers: headers, body: body);

      if (response.statusCode == 200) {
        dynamic registrationDynamic = jsonDecode(response.body.toString());

        Registration registration = Registration.fromJson(registrationDynamic);

        return registration;
      } else if (response.statusCode == 404){
        return null;
      }else {
        loggingService.showError("Error Retrieving Registration ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to update registration with API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Unable to update registration for unknown reasons $e");
      return null;
    }
  }

  Future<String?> getConnection(
    String deviceID,
    double lat,
    double long,
    String networkType, {
    String path = '/prd/v2/connection',
  }) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Requesting Connection URL");
      final String uri = "${settingsController.baseUri.value}$path";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      final String body = jsonEncode({"DeviceID": deviceID, "lat": lat, "long": long, "NetworkType": networkType});

      var response = await _client.post(Uri.parse(uri), headers: headers, body: body);

      if (response.statusCode != 200) {
        loggingService.showError("Error requesting ETX connection URL: ${response.statusCode} ${response.body}");
        return null;
      }

      Map<String, dynamic> json = jsonDecode(response.body.toString());
      loggingService.addToAppLog(response.body.toString());
      if (json.containsKey("MqttURL")) {
        return json["MqttURL"] as String?;
      }

      return "";
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to get connection URL from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Unable to get connection URL for unknown reasons: $e");
      return null;
    }
  }

  Future<MqttPermission?> getAclRules() async {
    if(token == null){
      await setupToken();
    }
    try {
      String uri = "${settingsController.baseUri.value}/prd/v2/acl-rules";
      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};
      try {
        var response = await _client.get(Uri.parse(uri), headers: headers);
        if (response.statusCode == 200) {
          List<dynamic> jsonList = jsonDecode(response.body.toString());
          if (jsonList.isNotEmpty) {
            return MqttPermission.fromJson(jsonList.first);
          }
          return null;
        }else{
          loggingService.showError("Error Downloading ACL Rules ${response.statusCode} ${response.body.toString()}");
        }
      } catch (e) {
        return null;
      }

      return null;
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to register app with API: $e");
      return null;
    }    
  }

  Future<String?> getTimConfiguration() async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Downloading TIM Manifest");

      String uri = "${settingsController.baseUri.value}/prd/v2/tim/configuration";
      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};
      try {
        var response = await _client.get(Uri.parse(uri), headers: headers);
        if (response.statusCode == 200) {
          return response.body.toString();
        }else{
          loggingService.showError("Error Downloading TIM Manifest: ${response.statusCode} ${response.body.toString()}");
        }
      } catch (e) {
        return null;
      }

      return null;
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to register app with API: $e");
      return null;
    }    
  }

  Future<Uint8List?> getTimIcons(String version) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Downloading TIM Icons");

      String uri = "${settingsController.baseUri.value}/prd/v2/tim/icons/$version";
      final Map<String, String> headers = {"Authorization": "Bearer $token", "Accept": "application/gzip"};

      try {
        var response = await _client.get(Uri.parse(uri), headers: headers);
        if (response.statusCode == 200) {
          return response.bodyBytes; 
        }else{
          loggingService.showError("Error Downloading TIM Icons: ${response.statusCode} ${response.body.toString()}");
        }
      } catch (e) {
        loggingService.showError("Error Downloading TIM Icons: $e");
        return null;
      }

      return null;
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to register app with API: $e");
      return null;
    }    
  }

  Future<PathResponse?> getPaths() async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Downloading Paths");
      final String uri = "${settingsController.baseUri.value}/prd/v2/paths";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);
      if (response.statusCode == 200) {
      return PathResponse.fromJson(jsonDecode(response.body.toString()));
      }else{
        loggingService.showError("Error Code ${response.statusCode} ${response.body.toString()}");
        return null;
      }
      
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to retrieve paths from API: $e");
      return null;
    }
  }

  Future<SecretResponse?> getSecrets() async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Downloading Secrets");
      final String uri = "${settingsController.baseUri.value}/prd/v2/secrets";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);
      

      if (response.statusCode == 200) {
      return SecretResponse.fromJson(jsonDecode(response.body.toString()));
      }else{
        loggingService.showError("Error Code ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to retrieve secrets from API: $e");
      return null;
    }
  }

  // V3 Provider API endpoints

  /// Fetches all enabled MQTT providers with their connection settings and payload format.
  /// Returns a list of ProviderInfo objects containing provider key, connection URL, payload format, etc.
  /// Returns null if the request fails or an error occurs.
  Future<List<ProviderInfo>?> getProviders() async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Fetching V3 Providers");
      final String uri = "${settingsController.baseUri.value}/prd/v3/providers";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);

      loggingService.addToAppLog("Providers ${response.statusCode} ${response.body.toString()}");

      if (response.statusCode == 200) {
        List<dynamic> jsonList = jsonDecode(response.body.toString());
        return jsonList
            .cast<Map<String, dynamic>>()
            .map((item) => ProviderInfo.fromJson(item))
            .toList();
      } else {
        loggingService.showError("Error fetching providers: ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to fetch providers from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Error fetching providers: $e");
      return null;
    }
  }

  /// Fetches ACL rules for a specific provider.
  /// [aclPath] - The partner API path where ACL rules should be retrieved from
  /// Returns AclRulesResponse with topic permissions and geohash settings.
  /// Returns null if the request fails or an error occurs.
  Future<List<AclRule>?> getProviderAclRulesByPath(String aclPath) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Fetching ACL rules for provider: $aclPath");
      final String uri = "${settingsController.baseUri.value}${aclPath}";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);

      if (response.statusCode == 200) {
        dynamic json = jsonDecode(response.body.toString());
        return (json as List).map((item) => AclRule.fromJson(item)).toList();
      } else if (response.statusCode == 404) {
        loggingService.addToAppLog("ACL rules not found for provider: $aclPath");
        return null;
      } else {
        loggingService.showError("Error fetching ACL rules: ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to fetch ACL rules from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Error fetching ACL rules: $e");
      return null;
    }
  }
  

  /// Fetches ACL rules for a specific provider.
  /// [providerKey] - The provider identifier (e.g., "etx", "nmi", "av")
  /// Returns AclRulesResponse with topic permissions and geohash settings.
  /// Returns null if the request fails or an error occurs.
  Future<List<AclRule>?> getProviderAclRules(String providerKey) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Fetching ACL rules for provider: $providerKey");
      final String uri = "${settingsController.baseUri.value}/prd/v3/providers/$providerKey/acl-rules";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);

      if (response.statusCode == 200) {
        dynamic json = jsonDecode(response.body.toString());
        return (json as List).map((item) => AclRule.fromJson(item)).toList();
      } else if (response.statusCode == 404) {
        loggingService.addToAppLog("ACL rules not found for provider: $providerKey");
        return null;
      } else {
        loggingService.showError("Error fetching ACL rules: ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to fetch ACL rules from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Error fetching ACL rules: $e");
      return null;
    }
  }

  /// Fetches message topics configuration for a specific provider.
  /// [providerKey] - The provider identifier (e.g., "av", "etx", "nmi")
  /// Returns MessageTopics containing publish and subscribe message topics.
  /// Returns null if the request fails or an error occurs.
  Future<MessageTopics?> getMessageTopics(String providerKey) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Fetching message topics for provider: $providerKey");
      final String uri = "${settingsController.baseUri.value}/prd/v3/providers/$providerKey/message-topics";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);

      if (response.statusCode == 200) {
        dynamic json = jsonDecode(response.body.toString());
        return MessageTopics.fromJson(json);
      } else if (response.statusCode == 404) {
        loggingService.addToAppLog("Message topics not found for provider: $providerKey");
        return null;
      } else {
        loggingService.showError("Error fetching message topics: ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to fetch message topics from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Error fetching message topics: $e");
      return null;
    }
  }

  /// Fetches message topics configuration for a specific provider by path.
  /// [path] - The API path to fetch message topics from
  /// Returns MessageTopics containing publish and subscribe message topics.
  /// Returns null if the request fails or an error occurs.
  Future<MessageTopics?> getMessageTopicsByPath(String path) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Fetching message topics for path: $path");
      final String uri = "${settingsController.baseUri.value}$path";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);

      if (response.statusCode == 200) {
        dynamic json = jsonDecode(response.body.toString());
        return MessageTopics.fromJson(json);
      } else if (response.statusCode == 404) {
        loggingService.addToAppLog("Message topics not found for path: $path");
        return null;
      } else {
        loggingService.showError("Error fetching message topics: ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to fetch message topics from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Error fetching message topics: $e");
      return null;
    }
  }

  /// Fetches MQTT credentials for a specific provider based on the caller's role.
  /// [aclPath] - The ACL path for the provider (e.g., "etx", "nmi", "av")
  /// Returns Credentials with username and password.
  /// Returns null if the request fails, the provider has no credentials (404), or an error occurs.
  /// Note: Credentials are sent with Cache-Control: no-store header for security.
  Future<Credentials?> getProviderCredentialsByPath(String aclPath) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Fetching credentials for provider: $aclPath");
      final String uri = "${settingsController.baseUri.value}$aclPath";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);

      if (response.statusCode == 200) {
        Map<String, dynamic> json = jsonDecode(response.body.toString());
        return Credentials.fromJson(json);
      } else if (response.statusCode == 404) {
        loggingService.addToAppLog("No credentials found for provider: $aclPath (provider may be anonymous)");
        return null;
      } else {
        loggingService.showError("Error fetching credentials: ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to fetch credentials from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Error fetching credentials: $e");
      return null;
    }
  }

  /// Fetches MQTT credentials for a specific provider based on the caller's role.
  /// [providerKey] - The provider identifier (e.g., "etx", "nmi", "av")
  /// Returns Credentials with username and password.
  /// Returns null if the request fails, the provider has no credentials (404), or an error occurs.
  /// Note: Credentials are sent with Cache-Control: no-store header for security.
  Future<Credentials?> getProviderCredentials(String providerKey) async {
    if(token == null){
      await setupToken();
    }
    try {
      loggingService.addToAppLog("Fetching credentials for provider: $providerKey");
      final String uri = "${settingsController.baseUri.value}/prd/v3/providers/$providerKey/credentials";

      final Map<String, String> headers = {"Content-Type": "application/json", "Authorization": "Bearer $token"};

      var response = await _client.get(Uri.parse(uri), headers: headers);
  

      if (response.statusCode == 200) {
        Map<String, dynamic> json = jsonDecode(response.body.toString());
        return Credentials.fromJson(json);
      } else if (response.statusCode == 404) {
        loggingService.addToAppLog("No credentials found for provider: $providerKey (provider may be anonymous)");
        return null;
      } else {
        loggingService.showError("Error fetching credentials: ${response.statusCode} ${response.body.toString()}");
        return null;
      }
    } on SocketException catch (e) {
      loggingService.showError("Caught exception when attempting to fetch credentials from API: $e");
      return null;
    } catch (e) {
      loggingService.showError("Error fetching credentials: $e");
      return null;
    }
  }
}


