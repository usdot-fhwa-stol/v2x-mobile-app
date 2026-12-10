import 'dart:convert';

import 'package:cv_mec/models/api_responses/v3/credentials.dart';
import 'package:cv_mec/models/api_responses/v3/message_topics.dart';
import 'package:cv_mec/models/api_responses/v3/message_topic.dart';
import 'package:cv_mec/models/api_responses/v3/payload_encoding.dart';
import 'package:cv_mec/models/api_responses/v3/payload_format.dart';
import 'package:cv_mec/models/api_responses/v3/provider_info.dart';
import 'package:cv_mec/models/api_responses/v3/acl_rule.dart';
import 'package:cv_mec/models/api_responses/v3/mqtt_auth_type.dart';
import 'package:cv_mec/models/api_responses/v3/connection_source.dart';
import 'package:cv_mec/models/mqtt/connection_credentials.dart';
import 'package:cv_mec/models/mqtt/mqtt_agent.dart';
import 'package:cv_mec/models/mqtt/username_connection_credentials.dart';
import 'package:cv_mec/models/msg_types.dart';
import 'package:cv_mec/services/api_service.dart';
import 'package:cv_mec/services/asn_service.dart';
import 'package:dart_geohash/dart_geohash.dart';
import 'package:get/get.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cv_mec/models/protobuf_models/geo_routed_msg.pb.dart' as protobuf;
import 'package:cv_mec/models/utils.dart';
import 'package:typed_data/typed_data.dart';

class ApiProviderAgent extends MqttAgent {
  final ProviderInfo providerInfo;
  AclRule? aclRules;
  Credentials? credentials;
  
  ApiService apiService = Get.find<ApiService>();
  ASNService asnService = Get.find<ASNService>();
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
      loggingService.logInfo("Subscriber Topics for provider ${providerInfo.key}: ${messageTopics!.subscribe.map((e) => e.topic).toList()}");
      subscribeTemplateTopics = getTemplateMessageTopics(messageTopics!.subscribe);
      publishTemplateTopics = getTemplateMessageTopics(messageTopics!.publish);
      nonGeohashTopics = getNonGeohashTopics(subscribeTemplateTopics);
    }else{
      loggingService.logWarning("No ACL rules found for provider: ${providerInfo.key} aborting connection");
      return 2;
    }

    

    ConnectionCredentials? connectionCredentials;

    switch(providerInfo.mqtt.authType){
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
        loggingService.logWarning("CLIENT_CERT authentication is not yet supported");
        return 4;
    }


    switch (providerInfo.mqtt.connectionSource){
      case ConnectionSource.STATIC:
        connectionUrl = "${providerInfo.mqtt.protocol}://${providerInfo.mqtt.host}:${providerInfo.mqtt.port}";
        break;

      case ConnectionSource.ETX_CONNECTION:
        loggingService.logWarning("ETX_CONNECTION is not yet supported");
        return 4;
    }


    if(connectionUrl != null){
      return mqttService.connect(connectionUrl!, connectionCredentials);
    }else{
      loggingService.logError("Connection URL is not available for provider: ${providerInfo.key}");
    }
    
    return 5;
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

  @override
  Future<int> updateSubscribers() async{
    
    if(isConnected()){
      String currentPositionGeohash = getGeohashForCurrentPosition();
      AclRule? rule = aclRules;
      if(previousGeohash != currentPositionGeohash && rule != null){ // Update subscriptions if geohash has changed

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


    for (MessageTopic topic in publishTemplateTopics) {
      String geohashSymbol = aclRules?.geohash.symbol ?? '@';
      String geohashSubstitution = getGeohashInTopicFormat(currentGeohash);
      String topicName = topic.topic.replaceAll(geohashSymbol, geohashSubstitution);

      Uint8Buffer? content = encodeMessage(message, topic, sendTime);
      if(content != null){
        mqttService.publishBytes(content, topicName);
      }


    }

    return publishTemplateTopics.isNotEmpty ? publishTemplateTopics.first.topic : "";
  }

  String getGeohashInTopicFormat(String geohash){
    return geohash.split('').join('/');
  }

  List<MessageTopic> getTopicsForGeohash(String geohash, List<MessageTopic> templateTopics){
    List<MessageTopic> topics = [];
    String geohashSubstitution = getGeohashInTopicFormat(geohash);

    String geohashSymbol = aclRules?.geohash.symbol ?? '@';

    for(MessageTopic topic in templateTopics){
      if(topic.topic.contains(geohashSymbol)){
        topics.add(MessageTopic(
          messageType: topic.messageType,
          messageId: topic.messageId,
          topic: topic.topic.replaceAll(geohashSymbol, geohashSubstitution),
          payloadFormat: topic.payloadFormat,
          payloadEncoding: topic.payloadEncoding,
        ));
      }
    }
    return topics;
  }

  List<MessageTopic> getNonGeohashTopics(List<MessageTopic> templateTopics){
    List<MessageTopic> topics = [];
    String geohashSymbol = aclRules?.geohash.symbol ?? '@';

    for(MessageTopic topic in templateTopics){
      if(!topic.topic.contains(geohashSymbol)){
        topics.add(topic);
      }
    }
    return topics;
  }

  List<MessageTopic> getTemplateMessageTopics(List<MessageTopic> templateTopics){
    List<MessageTopic> topics = [];
    for(MessageTopic topic in templateTopics){
      List<String> expandedTopics = extractTopicList(topic.topic);
      for(String t in expandedTopics){
        topics.add(MessageTopic(
          messageType: topic.messageType,
          messageId: topic.messageId,
          topic: t,
          payloadFormat: topic.payloadFormat,
          payloadEncoding: topic.payloadEncoding,
        ));
      }
    }
    return topics;
  }

  // List<MessageTopic> getSubscribeTemplateTopics(){
  //   List<MessageTopic> topics = [];

  //   MessageTopics? mt = this.messageTopics;
  //   if(mt != null){
  //     for(MessageTopic topic in mt.subscribe){
  //       List<String> expandedTopics = extractTopicList(topic.topic);
  //       for(String t in expandedTopics){
  //         topics.add(MessageTopic(
  //           messageType: topic.messageType,
  //           messageId: topic.messageId,
  //           topic: t,
  //           payloadFormat: topic.payloadFormat,
  //           payloadEncoding: topic.payloadEncoding,
  //         ));
  //       }
  //     }
  //   }

  //   return topics;
  // }

  // List<String> getPublishTemplateTopics(){
  //   List<MessageTopic> topics = [];

  //   MessageTopics? mt = this.messageTopics;
  //   if(mt != null){
  //     for(MessageTopic topic in mt.publish){
  //       List<String> expandedTopics = extractTopicList(topic.topic);
  //       for(String t in expandedTopics){
  //         topics.add(MessageTopic(
  //           messageType: topic.messageType,
  //           messageId: topic.messageId,
  //           topic: t,
  //           payloadFormat: topic.payloadFormat,
  //           payloadEncoding: topic.payloadEncoding,
  //         ));
  //       }
  //     }
  //   }

  //   return topics;
  // }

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
    if (position != null && rules != null) {
      currentGeohash = geohashInBaseThirtyTwo(position.latitude, position.longitude, rules.geohash.subscribePrecision);
    }
  }

  String getGeohashForCurrentPosition() {
    AclRule? rules = aclRules;
    if(currentPosition == null || rules == null){
      return "";
    }
    return geohashInBaseThirtyTwo(currentPosition!.latitude, currentPosition!.longitude, rules.geohash.subscribePrecision);
  }


  // This function takes in the binary message and applies any transforms required to make it match the specified payload format and encoding.
  // The assumed message input format should be a binary message with a 1609.2 signature.
  Uint8Buffer? encodeMessage(List<int> message, MessageTopic messageTopic, DateTime sendTime) {

    switch(messageTopic.payloadFormat) {
      case PayloadFormat.GEO_ROUTED_PROTO_UNSIGNED_UPER:
        loggingService.logWarning("Payload Format: GEO_ROUTED_PROTO_UNSIGNED_UPER is not yet supported for message sending");
        return null;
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
        mqttService.subscribe(topic.topic, onGeoRelevanceMessage);
        break;
      case PayloadFormat.IEEE1609_2_SIGNED_UPER:
        mqttService.subscribe(topic.topic, onUperAsnMessage);
        break;
      case PayloadFormat.UNSIGNED_UPER:
        mqttService.subscribe(topic.topic, onUperAsnMessage);
        break;
    }

  }

  void onGeoRelevanceMessage(MqttReceivedMessage<MqttMessage?> message, DateTime recTime) async {
    final recMess = message.payload as MqttPublishMessage;
    try{
      protobuf.GeoRoutedMsg decodedMessage = protobuf.GeoRoutedMsg.fromBuffer(recMess.payload.message);
      DateTime msgTime = Utils.timeStampToDateTime(decodedMessage.time);
      processingFunction(connectionUrl, message.topic, decodedMessage.msgBytes, recTime, msgTime, agentName);
    }catch(e){
      loggingService.showError("Failed to decode GeoRelevance Message: $e ${ASNService.bytesToHex(recMess.payload.message)}");
    }
    
  }

  void onStringAsnMessage(MqttReceivedMessage<MqttMessage?> message, DateTime recTime) async {
    final recMessage = message.payload as MqttPublishMessage;
    
    //Convert the Hexadecimal contents of the message into bytes
    List<int> payloadBytes = ASNService.hexToBytes(recMessage.payload.message.toString());
    processingFunction(connectionUrl, message.topic, payloadBytes, recTime, null, agentName);
    
  }

  void onUperAsnMessage(MqttReceivedMessage<MqttMessage?> message, DateTime recTime) async {
    final recMess = message.payload as MqttPublishMessage;
    processingFunction(connectionUrl, message.topic, recMess.payload.message, recTime, null, agentName);
  }
}
