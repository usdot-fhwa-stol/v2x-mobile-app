import 'dart:math';

import 'package:cv_mec/models/msg_types.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:cv_mec/services/mqtt_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:typed_data/typed_data.dart';

class MqttAgent{
  
  String agentName;
  MqttService mqttService = MqttService();
  LoggingService loggingService = Get.find<LoggingService>();
  Position? currentPosition;
  String? connectionUrl;
  Function(String?, String, List<int>, DateTime, DateTime?, String) processingFunction;
  int reconnectAttempts = 0;
  bool isReconnecting = false;
  bool _cancelReconnect = false;
  
  

  MqttAgent(this.agentName, this.processingFunction){}

  // Template function to connect this agent to the specified broker.
  Future<int> connect() async{
    throw UnimplementedError('connect method not implemented for mqtt agent $agentName');
  }

  // Template function for linking MQTT callback functions.
  Future<int> setupSubscribers(){
    throw UnimplementedError('setupSubscribers method not implemented for mqtt agent $agentName');
  }

  Future<int> updateSubscribers(){
    throw UnimplementedError('updateSubscribers method not implemented for mqtt agent $agentName');
  }

  String sendMessage(List<int> message, MsgType messageType, DateTime sendTime){
    throw UnimplementedError('sendMessage method not implemented for mqtt agent $agentName');
  }

  void stopReconnecting() {
    _cancelReconnect = true;
    isReconnecting = false;
  }

  Future<void> reconnect() async {
    if (!isReconnecting && !_cancelReconnect) {
      isReconnecting = true;
      loggingService.addToAppLog("MQTT Agent $agentName disconnected. Attempting to reconnect...");
      while (!isConnected() && !_cancelReconnect) {
        loggingService.addToAppLog("Attempting to Reconnect MQTT Agent $agentName. Attempt number ${reconnectAttempts + 1}");
        await connect();
        if (_cancelReconnect) {
          break;
        }
        reconnectAttempts++;

        if (!isConnected()) {
          int delayMilliseconds = 1000;
          loggingService.addToAppLog("Reconnection attempt $reconnectAttempts failed. Waiting ${delayMilliseconds}ms before retry...");
          await Future.delayed(Duration(milliseconds: delayMilliseconds));
        }
      }

      if (_cancelReconnect) {
        isReconnecting = false;
        return;
      }

      if (isConnected()) {
        loggingService.addToAppLog("Successfully reconnected MQTT Agent $agentName after $reconnectAttempts attempts");
        reconnectAttempts = 0;
        isReconnecting = false;
        setupSubscribers(); // Re-setup subscribers after successful reconnection
      } else {
        loggingService.showWarning("Failed to reconnect MQTT Agent $agentName");
        isReconnecting = false;
      }
    }
  }

  void callback(String topic, Uint8Buffer payload, DateTime recTime) {
    processingFunction(connectionUrl, topic, payload, recTime, null, agentName);
  }

  bool isConnected() {
    return mqttService.isConnected;
  }

  void setPosition(Position? position){
    currentPosition = position;
  }

  
}