import 'dart:convert';

import 'package:cv_mec/controllers/settings_controller.dart';
import 'package:cv_mec/models/api_responses/v3/credentials.dart';
import 'package:cv_mec/models/api_responses/v3/message_topics.dart';
import 'package:cv_mec/models/api_responses/v3/message_topic.dart';
import 'package:cv_mec/models/api_responses/v3/payload_encoding.dart';
import 'package:cv_mec/models/api_responses/v3/payload_format.dart';
import 'package:cv_mec/models/api_responses/v3/provider_info.dart';
import 'package:cv_mec/models/api_responses/v3/acl_rule.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_auth_type.dart';
import 'package:cv_mec/models/api_responses/v3/connection_source.dart';
import 'package:cv_mec/models/etx/full_registration.dart';
import 'package:cv_mec/models/etx/registration.dart';
import 'package:cv_mec/models/etx/registration_retrieval_exception.dart';
import 'package:cv_mec/models/mqtt/certificate_connection_credentials.dart';
import 'package:cv_mec/models/mqtt/connection_credentials.dart';
import 'package:cv_mec/models/mqtt/mqtt_agent.dart';
import 'package:cv_mec/models/mqtt/username_connection_credentials.dart';
import 'package:cv_mec/models/msg_types.dart';
import 'package:cv_mec/services/api_service.dart';
import 'package:cv_mec/services/asn_service.dart';
import 'package:cv_mec/services/file_service.dart';
import 'package:cv_mec/services/param_controller.dart';
import 'package:dart_geohash/dart_geohash.dart';
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cv_mec/models/protobuf_models/geo_routed_msg.pb.dart' as protobuf;
import 'package:cv_mec/models/utils.dart';
import 'package:typed_data/typed_data.dart';

class ApiProviderAgent extends MqttAgent {
  final ProviderInfo providerInfo;
  AclRule? aclRules;
  Credentials? credentials;
  FullRegistration? fullRegistration;
  
  ApiService apiService = Get.find<ApiService>();
  ASNService asnService = Get.find<ASNService>();
  late final FileService fileService = Get.find<FileService>();
  late final ParamController paramController = Get.find<ParamController>();
  late final SettingsController settingsController = Get.find<SettingsController>();
  GeoHasher geohasher = GeoHasher();

  String currentGeohash = "";
  String previousGeohash = "";
  
  // Master List from API of what topics to subscribe to.
  MessageTopics? messageTopics;
  
  // Helper structures for keeping track of subscription topics
  Map<String, List<MessageTopic>> geohashTopicMap = {};
  List<MessageTopic> nonGeohashTopics = [];
  List<MessageTopic> subscribeTemplateTopics = [];
  List<MessageTopic> publishTemplateTopics = [];


  ApiProviderAgent(
    this.providerInfo,
    Function(String?, String, List<int>, DateTime, DateTime?, String) processingFunction,
  ) : super(providerInfo.key, processingFunction) {}

  @override
  Future<int> connect() async {

    messageTopics = await apiService.getMessageTopicsByPath(providerInfo.messageTopicsPath);
    if(messageTopics == null){
      loggingService.logWarning("Failed to fetch message topics for provider: ${providerInfo.key}");
      return 1;
    }

    List<AclRule>? rules = await apiService.getProviderAclRulesByPath(providerInfo.aclRulesPath);
    if(rules != null && rules.isNotEmpty){
      aclRules = rules.first;
    }else{
      loggingService.logWarning("No ACL rules found for provider: ${providerInfo.key} aborting connection");
      return 2;
    }

    ConnectionCredentials? connectionCredentials;

    switch(providerInfo.mqtt.authType){
      case MQTTAuthType.NONE:
        connectionCredentials = null;
        break;
      case MQTTAuthType.USERNAME_PASSWORD:
        String? path = providerInfo.credentialsPath;
        if(path != null){
          Credentials? downloadedCredentials = await apiService.getProviderCredentialsByPath(path);
          if(downloadedCredentials != null){
            connectionCredentials = UsernameConnectionCredentials(downloadedCredentials.mqtt.username, downloadedCredentials.mqtt.password);
          }else{
            loggingService.logError("Failed to download credentials for provider: ${providerInfo.key}");
            return 3;
          }
        }else{
          loggingService.logError("No credentials path provided for provider: ${providerInfo.key}");
          return 3;
        }
        
        break;
      case MQTTAuthType.CLIENT_CERT:
        final String? regPath = providerInfo.registrationPath;
        if (regPath == null || regPath.isEmpty) {
          loggingService.logError("No registration path provided for provider: ${providerInfo.key}");
          return 3;
        }
        final FullRegistration? reg = await _acquireClientCertRegistration(regPath);
        if (reg == null) {
          loggingService.logError("Failed to acquire client certificate registration for provider: ${providerInfo.key}");
          return 3;
        }
        fullRegistration = reg;
        connectionCredentials = CertificateConnectionCredentials.withDeviceId(
          reg.deviceID,
          reg.certificates.cert,
          reg.certificates.key,
          reg.certificates.ca,
        );
        break;
    }

    loggingService.logInfo("Subscriber Topics for provider ${providerInfo.key}: ${messageTopics!.subscribe.map((e) => e.topic).toList()}");
    subscribeTemplateTopics = getTemplateMessageTopics(messageTopics!.subscribe);
    publishTemplateTopics = getTemplateMessageTopics(messageTopics!.publish);
    nonGeohashTopics = getNonGeohashTopics(subscribeTemplateTopics);


    switch (providerInfo.mqtt.connectionSource){
      case ConnectionSource.STATIC:
        if (providerInfo.mqtt.protocol.toLowerCase() == 'wss') {
          // MqttService only opens raw TCP or TLS sockets, so fail instead of connecting without encryption
          loggingService.logError("Secure websocket (wss) connections are not supported. Provider: ${providerInfo.key}");
          return 4;
        }
        final protocol = providerInfo.mqtt.protocol.isNotEmpty
            ? providerInfo.mqtt.protocol
            : (providerInfo.mqtt.requiresTls ? 'ssl' : 'tcp');
        connectionUrl = "$protocol://${providerInfo.mqtt.host}:${providerInfo.mqtt.port}";
        break;

      case ConnectionSource.ETX_CONNECTION:
        final String? connPath = providerInfo.connectionPath;
        if (connPath == null || connPath.isEmpty) {
          loggingService.logError("No connection path provided for provider: ${providerInfo.key}");
          return 4;
        }
        final String? deviceId = fullRegistration?.deviceID ?? connectionCredentials?.deviceId;
        if (deviceId == null || deviceId.isEmpty) {
          loggingService.logError("No registered device ID available for ETX connection on provider: ${providerInfo.key}");
          return 4;
        }

        final String networkType = settingsController.vzMode.value ? "VZ" : "non-VZ";
        final double lat = (paramController.manualRegistrationMode.value || currentPosition == null)
            ? paramController.registrationLatitude.value
            : currentPosition!.latitude;
        final double lon = (paramController.manualRegistrationMode.value || currentPosition == null)
            ? paramController.registrationLongitude.value
            : currentPosition!.longitude;

        loggingService.logInfo(
          "Requesting ETX connection URL for provider ${providerInfo.key} (Device ID: $deviceId, network: $networkType)",
        );
        connectionUrl = await apiService.getConnection(
          deviceId,
          lat,
          lon,
          networkType,
          path: connPath,
        );
        if (connectionUrl == null || connectionUrl!.isEmpty) {
          loggingService.logError("Failed to acquire ETX connection URL for provider: ${providerInfo.key}");
          return 5;
        }
        loggingService.logInfo("Acquired ETX connection URL for provider ${providerInfo.key}: $connectionUrl");
        break;
    }


    if(connectionUrl != null && connectionUrl!.isNotEmpty){
      return mqttService.connect(
        connectionUrl!,
        connectionCredentials,
        useTls: providerInfo.mqtt.requiresTls,
        version: providerInfo.mqtt.version,
      );
    }else{
      loggingService.logError("Connection URL is not available for provider: ${providerInfo.key}");
    }
    
    return 5;
  }

  /// Loads a cached registration for this provider or registers a new device against [registrationPath],
  /// validates it via the registration endpoint, and persists the registration locally.
  Future<FullRegistration?> _acquireClientCertRegistration(String registrationPath) async {
    Registration? registration;
    FullRegistration? resolvedFullRegistration;

    if (await fileService.checkIfRegistrationExists(providerKey: providerInfo.key)) {
      loggingService.logInfo("Loading cached registration for provider: ${providerInfo.key}");
      try {
        registration = await fileService.getRegistration(providerKey: providerInfo.key);
      } catch (e) {
        loggingService.logWarning("Failed to read cached registration for provider ${providerInfo.key}: $e");
        registration = null;
      }

      if (registration != null) {
        try {
          resolvedFullRegistration = await apiService.checkRegistration(
            registration.deviceID,
            path: registrationPath,
          );
        } on RegistrationRetrievalException catch (e) {
          loggingService.logError("Error retrieving cached registration for provider ${providerInfo.key}: $e");
          // Preserve cached registration and let reconnect retry when connectivity recovers.
          return null;
        }
      }
    }

    if (registration == null || resolvedFullRegistration == null) {
      loggingService.logInfo(
        "Requesting new registration for provider ${providerInfo.key} from $registrationPath",
      );
      registration = await apiService.getRegistration(
        paramController.clientType.value,
        paramController.clientSubtype.value,
        path: registrationPath,
      );
      if (registration == null) {
        loggingService.logWarning("Unable to retrieve registration from partner API for provider: ${providerInfo.key}");
        return null;
      }

      loggingService.logInfo(
        "Retrieved registration for provider ${providerInfo.key}, Device ID: ${registration.deviceID}",
      );
      try {
        resolvedFullRegistration = await apiService.checkRegistration(
          registration.deviceID,
          path: registrationPath,
        );
      } on RegistrationRetrievalException catch (e) {
        loggingService.logError("Error verifying new registration for provider ${providerInfo.key}: $e");
        return null;
      }
    }

    if (resolvedFullRegistration != null) {
      loggingService.logInfo(
        "Saving registration locally for provider ${providerInfo.key}, Device ID: ${resolvedFullRegistration.deviceID}",
      );
      await fileService.saveRegistration(registration, providerKey: providerInfo.key);
      return resolvedFullRegistration;
    }

    loggingService.logWarning("Full registration unavailable for provider: ${providerInfo.key}");
    return null;
  }

  /// Sets up MQTT subscriptions based on ACL rules for this provider.
  /// Subscribes to all allowed topics defined in aclRules.
  @override
  Future<int> setupSubscribers() async {
    try {
      loggingService.addToAppLog("Setting up subscribers for provider: $agentName");

      if (!isConnected()) {
        loggingService.showWarning("Cannot setup subscribers for $agentName: not connected");
        return 1;
      }

      geohashTopicMap.clear();
      nonGeohashTopics.forEach((topic) {
        subscribeToTopic(topic);
      });

      updateSubscribers();
      return 0;
    } catch (e) {
      loggingService.showError("Error setting up subscribers for provider $agentName: $e");
      return 1;
    }
  }

  String get _geohashSymbol {
    final symbol = aclRules?.geohash.symbol;
    if (symbol == null || symbol.isEmpty) {
      return '';
    }
    return symbol;
  }

  @override
  Future<int> updateSubscribers() async{
    
    if(isConnected()){
      AclRule? rule = aclRules;
      if (rule == null || _geohashSymbol.isEmpty || rule.geohash.subscribePrecision <= 0) {
        return 0;
      }
      String currentPositionGeohash = getGeohashForCurrentPosition();
      if(currentPositionGeohash.isNotEmpty && previousGeohash != currentPositionGeohash){ // Update subscriptions if geohash has changed

        int neighborDistance = rule.geohash.subscribeGridRadius;
        Set<String> newSurroundingGeohashes = getGeohashAndNeighbors(currentPositionGeohash, neighborDistance: neighborDistance);

        for(String geohash in geohashTopicMap.keys.toList()){
          if(!newSurroundingGeohashes.contains(geohash)) {
            for (MessageTopic topic in geohashTopicMap[geohash] ?? []) {
              mqttService.unsubscribe(topic.topic);
            }
            geohashTopicMap.remove(geohash);
          }
        }

        for(String geohash in newSurroundingGeohashes){
          if(!geohashTopicMap.containsKey(geohash)){
            List<MessageTopic> topics = getTopicsForGeohash(geohash, subscribeTemplateTopics);
            for(MessageTopic topic in topics){
              subscribeToTopic(topic);
            }
            geohashTopicMap[geohash] = topics;
          }
        }
      }
      previousGeohash = currentPositionGeohash;
    }
    return 0;
  }

  /// Sends a message to this provider using its publish topics.
  @override
  String sendMessage(List<int> message, MsgType messageType, DateTime sendTime) {
    if (!isConnected()) {
      loggingService.showError("Cannot send message on provider $agentName: not connected");
      return "";
    }

    if(messageTopics == null){
      loggingService.showError("Cannot send message on provider $agentName: no message topics available");
      return "";
    }

    String publishedTopic = "";
    for (MessageTopic topic in publishTemplateTopics) {
      String topicName = topic.topic;
      if (_geohashSymbol.isNotEmpty) {
        String geohashSubstitution = getGeohashInTopicFormat(currentGeohash);
        topicName = topicName.replaceAll(_geohashSymbol, geohashSubstitution);
      }
      
      if(messageType == topic.messageType){
        Uint8Buffer? content = encodeMessage(message, topic, sendTime);
        if(content != null){
          mqttService.publishBytes(
            content,
            topicName,
            qos: topic.qos,
            retain: topic.retain,
            messageExpirySeconds: topic.messageExpirySeconds,
          );
          publishedTopic = topicName;
        }
      }
    }

    return publishedTopic.isNotEmpty
        ? publishedTopic
        : (publishTemplateTopics.isNotEmpty ? publishTemplateTopics.first.topic : "");
  }

  String _substituteClientTypePlaceholders(String topic) {
    if (!topic.contains('clientType') && !topic.contains('clientSubtype')) {
      return topic;
    }
    String clientType = paramController.clientType.value;
    String clientSubtype = paramController.clientSubtype.value;
    if (fullRegistration != null) {
      clientType = fullRegistration!.clientType;
      clientSubtype = fullRegistration!.clientSubtype;
    }
    return topic
        .replaceAll(r'${clientType}', clientType)
        .replaceAll('{clientType}', clientType)
        .replaceAll(r'${clientSubtype}', clientSubtype)
        .replaceAll('{clientSubtype}', clientSubtype);
  }

  String getGeohashInTopicFormat(String geohash){
    return geohash.split('').join('/');
  }

  List<MessageTopic> getTopicsForGeohash(String geohash, List<MessageTopic> templateTopics){
    List<MessageTopic> topics = [];
    if (_geohashSymbol.isEmpty) {
      return topics;
    }
    String geohashSubstitution = getGeohashInTopicFormat(geohash);

    for(MessageTopic topic in templateTopics){
      if(topic.topic.contains(_geohashSymbol)){
        topics.add(MessageTopic(
          messageType: topic.messageType,
          messageId: topic.messageId,
          topic: topic.topic.replaceAll(_geohashSymbol, geohashSubstitution),
          payloadFormat: topic.payloadFormat,
          payloadEncoding: topic.payloadEncoding,
          qos: topic.qos,
          retain: topic.retain,
          messageExpirySeconds: topic.messageExpirySeconds,
        ));
      }
    }
    return topics;
  }

  List<MessageTopic> getNonGeohashTopics(List<MessageTopic> templateTopics){
    if (_geohashSymbol.isEmpty) {
      return List<MessageTopic>.from(templateTopics);
    }
    List<MessageTopic> topics = [];

    for(MessageTopic topic in templateTopics){
      if(!topic.topic.contains(_geohashSymbol)){
        topics.add(topic);
      }
    }
    return topics;
  }

  List<MessageTopic> getTemplateMessageTopics(List<MessageTopic> templateTopics){
    List<MessageTopic> topics = [];
    for(MessageTopic topic in templateTopics){
      final String resolvedTopic = _substituteClientTypePlaceholders(topic.topic);
      List<String> expandedTopics = extractTopicList(resolvedTopic);
      for(String t in expandedTopics){
        topics.add(MessageTopic(
          messageType: topic.messageType,
          messageId: topic.messageId,
          topic: t,
          payloadFormat: topic.payloadFormat,
          payloadEncoding: topic.payloadEncoding,
          qos: topic.qos,
          retain: topic.retain,
          messageExpirySeconds: topic.messageExpirySeconds,
        ));
      }
    }
    return topics;
  }

  List<String> extractTopicList(String topicString){
    Set<String> subscribeTopics = {};
    List<String> components = topicString.split('/');
    List<String> topics = extractSubscriptions(components);
    subscribeTopics.addAll(topics);
    
    return subscribeTopics.toList(); 
  }

  List<String> extractSubscriptions(List<String> components){
    if(components.isEmpty){
      return [""];
    }
    if(components[0] == '*'){
      List<String> results = extractSubscriptions(components.sublist(1));

      for(int i =0; i< results.length; i++){
        if(results[i] == ""){
          results[i] = "+";
        }else{
          results[i] = "+/${results[i]}";
        }
        
      }
      return results;
    }
    else if(components[0].contains('|')){
      List<String> parts = components[0].split('|');
      List<String> results = [];
      for(int i =0; i< parts.length; i++){
        List<String> part_results = extractSubscriptions(components.sublist(1));
        for(int j =0; j< part_results.length; j++){
          if(part_results[j] == ""){
            results.add(parts[i]);
          }else{
            results.add("${parts[i]}/${part_results[j]}");
          }
        } 
      }
      
      return results;
    }else{
      List<String> results = extractSubscriptions(components.sublist(1));
      for(int i =0; i< results.length; i++){
        if(results[i] == ""){
          results[i] = components[0];
        }else{
          results[i] = "${components[0]}/${results[i]}";
        }
        
      }
      return results;
    }
  }

  /// Calculates a set of neighboring geohashes for a given center hash.
  /// 
  /// Returns all geohashes within the specified neighbor distance from the center.
  /// For example:
  /// - neighborDistance of 1 returns 9 geohashes (3x3 grid)
  /// - neighborDistance of 2 returns 25 geohashes (5x5 grid)
  /// - neighborDistance of n returns (2n+1)^2 geohashes
  /// 
  /// Uses a breadth-first search approach to expand outward from the center.
  Set<String> getGeohashAndNeighbors(String centerHash, {int neighborDistance = 1}) {
    if (neighborDistance <= 0) {
      return {centerHash};
    }

    Set<String> result = {};
    Map<String, int> distanceMap = {centerHash: 0};
    List<String> currentLevel = [centerHash];

    for (int distance = 0; distance < neighborDistance; distance++) {
      List<String> nextLevel = [];

      for (String hash in currentLevel) {
        result.add(hash);
        
        // Get all 8 neighbors of the current hash
        Map<String, String> neighbors = geohasher.neighbors(hash);
        
        for (String neighbor in neighbors.values) {
          if (!distanceMap.containsKey(neighbor)) {
            distanceMap[neighbor] = distance + 1;
            nextLevel.add(neighbor);
          }
        }
      }

      currentLevel = nextLevel;
    }

    // Add all hashes from the final level
    result.addAll(currentLevel);

    return result;
  }

  String geohashInBaseThirtyTwo(double latitude, double longitude, int precision) {
    String hash = geohasher.encode(longitude, latitude, precision: precision);
    return hash;
  }

  @override
  void setPosition(Position? position){
    currentPosition = position;
    AclRule? rules = aclRules;
    if (position != null && rules != null && rules.geohash.subscribePrecision > 0) {
      currentGeohash = geohashInBaseThirtyTwo(position.latitude, position.longitude, rules.geohash.subscribePrecision);
    }
  }

  String getGeohashForCurrentPosition() {
    AclRule? rules = aclRules;
    if(currentPosition == null || rules == null || rules.geohash.subscribePrecision <= 0){
      return "";
    }
    return geohashInBaseThirtyTwo(currentPosition!.latitude, currentPosition!.longitude, rules.geohash.subscribePrecision);
  }


  // This function takes in the binary message and applies any transforms required to make it match the specified payload format and encoding.
  // The assumed message input format should be a binary message with a 1609.2 signature.
  Uint8Buffer? encodeMessage(List<int> message, MessageTopic messageTopic, DateTime sendTime) {

    switch(messageTopic.payloadFormat) {
      case PayloadFormat.GEO_ROUTED_PROTO_UNSIGNED_UPER:
        if (currentPosition == null) {
          return null;
        }
        final List<int> payloadBytes =
            asnService.extractMessageFrame(message, messageTopic.messageType) ?? message;
        final protobuf.GeoRoutedMsg msg = protobuf.GeoRoutedMsg()
          ..position = (protobuf.Position()
            ..latitude = currentPosition!.latitude
            ..longitude = currentPosition!.longitude)
          ..msgBytes = payloadBytes
          ..time = Utils.dateTimeToTimestamp(sendTime);
        message = msg.writeToBuffer();
        break;
      case PayloadFormat.IEEE1609_2_SIGNED_UPER:
        // No further action required because message should already be signed
        break;
      case PayloadFormat.UNSIGNED_UPER:
        // Remove the 1609.2 headers from the message
        String? trimmedMessage;
        if(messageTopic.messageType == MsgType.BSM){
          trimmedMessage = asnService.trimMessageHeaders(ASNService.bytesToHex(message), asnService.BSM_START_FLAG);
        }else if(messageTopic.messageType == MsgType.PSM){
          trimmedMessage = asnService.trimMessageHeaders(ASNService.bytesToHex(message), asnService.PSM_START_FLAG);
        }
        
        if(trimmedMessage != null){
          message = ASNService.hexToBytes(trimmedMessage);
        }else{
          return null;
        }
        break;
    }

    switch(messageTopic.payloadEncoding) {
      case PayloadEncoding.BINARY:
        // No action is required for Binary Encoding. The message will be sent as Binary by default.
        break;
      case PayloadEncoding.HEX:
        // Convert the bytes in the message into a hexadecimal string then reencode the ascii characters of the string to binary
        message = ascii.encode(ASNService.bytesToHex(message));
        break;
    }
    
    Uint8Buffer buffer = Uint8Buffer();
    buffer.addAll(message);

    return buffer;
  }


  void subscribeToTopic(MessageTopic topic){
    switch(topic.payloadFormat){
      case PayloadFormat.GEO_ROUTED_PROTO_UNSIGNED_UPER:
        mqttService.subscribe(topic.topic, onGeoRelevanceMessage, qos: topic.qos);
        break;
      case PayloadFormat.IEEE1609_2_SIGNED_UPER:
        mqttService.subscribe(topic.topic, onUperAsnMessage, qos: topic.qos);
        break;
      case PayloadFormat.UNSIGNED_UPER:
        mqttService.subscribe(topic.topic, onUperAsnMessage, qos: topic.qos);
        break;
    }

  }

  void onGeoRelevanceMessage(String topic, Uint8Buffer payload, DateTime recTime) async {
    try{
      protobuf.GeoRoutedMsg decodedMessage = protobuf.GeoRoutedMsg.fromBuffer(payload);
      DateTime msgTime = Utils.timeStampToDateTime(decodedMessage.time);
      processingFunction(connectionUrl, topic, decodedMessage.msgBytes, recTime, msgTime, agentName);
    }catch(e){
      loggingService.showError("Failed to decode GeoRelevance Message: $e ${ASNService.bytesToHex(payload)}");
    }
    
  }

  void onStringAsnMessage(String topic, Uint8Buffer payload, DateTime recTime) async {
    //Convert the Hexadecimal contents of the message into bytes
    List<int> payloadBytes = ASNService.hexToBytes(payload.toString());
    processingFunction(connectionUrl, topic, payloadBytes, recTime, null, agentName);
    
  }

  void onUperAsnMessage(String topic, Uint8Buffer payload, DateTime recTime) async {
    processingFunction(connectionUrl, topic, payload, recTime, null, agentName);
  }
}
