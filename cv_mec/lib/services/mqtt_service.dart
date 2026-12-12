import 'dart:async';
import 'dart:io';
import 'package:cv_mec/controllers/settings_controller.dart';
import 'dart:typed_data';
import 'package:cv_mec/models/mqtt/certificate_connection_credentials.dart';
import 'package:cv_mec/models/mqtt/connection_credentials.dart';
import 'package:cv_mec/models/mqtt/username_connection_credentials.dart';
import 'package:cv_mec/services/logging_service.dart';
import 'package:cv_mec/services/timing.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:get/get.dart';
import 'dart:convert';
import 'package:typed_data/typed_data.dart';
import 'package:uuid/uuid.dart';

class MqttService extends GetxService {
  MqttServerClient? client;
  SettingsController settingsController = Get.find<SettingsController>();
  Map<String, Function(MqttReceivedMessage<MqttMessage?>, DateTime)> subscriberList = {};
  var pongCount = 0; // Pong counter
  Timing timingService = Get.find<Timing>();
  LoggingService loggingService = Get.find<LoggingService>();


  static const String etxTag = "ETX";
  static const String pc5Tag = "PC5";

  String deviceId = '';
  String clientId = '';
  String sessionId = '';

  /// Connects to the specified MQTT broker using the provided connection URL and optional registration information.
  ///
  /// Parameters:
  /// - `connectionURL`: The URL of the MQTT broker to connect to.
  /// - `registration`: Optional registration information containing device ID and certificates.
  /// - `useTls`: Encrypts the connection and verifies the broker against the system trust store. Certificate credentials always use TLS, with their own certificate authority.
  ///
  /// Returns:
  /// - `0`: Connected successfully.
  /// - `1`: Failed to configure the connection to the MQTT broker. This is likely do to invalid certificates, or bad connection parameters
  /// - `2`: Failed to connect to the MQTT broker after configuration. This means the connection parameters are valid, but the broker could not be reached or refused the connection.
  Future<int> connect(String connectionURL, ConnectionCredentials? credentials, {bool useTls = false}) async {
    // A new connection has a clean session, so start with no handlers: setupSubscribers() adds the
    // current topics after connecting, and patterns kept from an earlier connection would otherwise
    // match the same messages a second time (e.g. ETX's default topics after a failed ACL request).
    subscriberList.clear();
    deviceId = settingsController.deviceID.value;
    clientId = 'v2x-mobile-app-$deviceId';
    sessionId = 'v2x-mobile-app-session-${const Uuid().v4().substring(0, 16)}';
    loggingService.logInfo("MQTT Service::Connecting to: $connectionURL, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId");
    pongCount=0;
    try {
      
      if (credentials != null && credentials.deviceId != null) {
        clientId = credentials.deviceId!;
      }
      final uri = Uri.tryParse(connectionURL);
      if (uri == null) {
        throw FormatException('Invalid MQTT URL: $uri');
      }
      final host = uri.host;
      final port = uri.hasPort ? uri.port : 1883; // Default MQTT port

      // Create New Client
      client = MqttServerClient.withPort(host, clientId, port);

      // Configure Client
      client!.secure = false;
      client!.logging(on: false);
      client!.setProtocolV311(); // Will print out version 4
      client!.keepAlivePeriod = 20;
      client!.connectTimeoutPeriod = 5000; // milliseconds
      client!.onDisconnected = onDisconnected;
      client!.onConnected = onConnected;
      client!.onSubscribed = onSubscribed;
      client!.disconnectOnNoResponsePeriod = 5;
      client!.autoReconnect = false;

      if (credentials != null && credentials is CertificateConnectionCredentials) {
          final certCredentials = credentials as CertificateConnectionCredentials;
          final context = SecurityContext.defaultContext;
          context.setClientAuthoritiesBytes(Uint8List.fromList(utf8.encode(certCredentials.certificateAuthority ?? '')));
          context.setTrustedCertificatesBytes(Uint8List.fromList(utf8.encode(certCredentials.certificateAuthority ?? '')));
          context.useCertificateChainBytes(Uint8List.fromList(utf8.encode(certCredentials.certificate)));
          context.usePrivateKeyBytes(Uint8List.fromList(utf8.encode(certCredentials.privateKey)));
          client!.secure = true;
          client!.securityContext = context;
          loggingService.logDebug("MQTT Service::Configured certificate-based authentication for client: $clientId");
      } else if (useTls) {
          client!.secure = true;
          // Not SecurityContext.defaultContext: the branch above adds the ETX CA and client certificate to it
          client!.securityContext = SecurityContext(withTrustedRoots: true);
          loggingService.logDebug("MQTT Service::Configured TLS for client: $clientId");
      }

      final connMess = MqttConnectMessage();

      if(credentials != null && credentials is UsernameConnectionCredentials){
        final userCredentials = credentials as UsernameConnectionCredentials;
        connMess.withClientIdentifier(clientId).authenticateAs(userCredentials.username, userCredentials.password).startClean();
      }else{
        connMess.withClientIdentifier(clientId).startClean();
      }
      client!.connectionMessage = connMess;

      client!.pongCallback = pong;
    } catch (e) {
      loggingService.logError('MQTT Service::Failed to Configure MQTT Connection. Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId with error: $e');
      return 1;
    }

    try {
      loggingService.logDebug("MQTT Service::Attempting to connect to $connectionURL, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId");
      MqttClientConnectionStatus? status = await client!.connect();
      loggingService.logDebug("MQTT Service::Connection attempt complete with status: $status, Client ID: $clientId, Session ID: $sessionId");
    } on NoConnectionException catch (e) {
      // Raised by the client when connection fails.
      loggingService.logError('MQTT Service::Failed to connect client exception - $e, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
    } on SocketException catch (e) {
      // Raised by the socket layer
      loggingService.logError('MQTT Service::Connection failed with socket exception - $e, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
    } on TlsException catch (e) {
      // Raised when the TLS handshake fails, e.g. the broker's certificate is expired, untrusted or for another host
      loggingService.logError('MQTT Service::Connection failed with TLS exception - $e, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
    }

    /// Check we are connected
    if ((client!.connectionStatus?.state ?? MqttConnectionState.disconnected) == MqttConnectionState.connected) {
      loggingService.logDebug('MQTT Service::Mosquitto client connected, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
    } else {
      /// Use status here rather than state if you also want the broker return code.
      loggingService.logError('MQTT Service::ERROR Mosquitto client connection failed - disconnecting, status is ${client!.connectionStatus}, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
      client!.disconnect();
      return 2;
    }

    if(client!.updates != null){
       // Setup Universal Subscriber. This will get parsed to individual subscribers as they are registered
      client!.updates!.listen((List<MqttReceivedMessage<MqttMessage?>>? receivedMessages) {
        DateTime recTime = timingService.getTime();
        if(receivedMessages != null){
            for (MqttReceivedMessage<MqttMessage?> message in receivedMessages) {
              // Call each handler once per message, even when several subscribed patterns match its topic
              final handlers = subscriberList.entries
                  .where((entry) => matchTopic(message.topic, entry.key))
                  .map((entry) => entry.value)
                  .toSet();
              for (final handler in handlers) {
                handler(message, recTime);
              }
            }
        }else{
          loggingService.logWarning("MQTT Service::Received Null Message List from Broker at $recTime, Client ID: $clientId, Session ID: $sessionId");
        }
      });
    }else{
      loggingService.logWarning("MQTT Service::Client Updates Stream is Null. No Messages will be received, Client ID: $clientId, Session ID: $sessionId");
    }

   

    loggingService.logInfo("Completed MQTT Connection to $connectionURL, Client ID: $clientId, Session ID: $sessionId");

    return 0;
  }

  bool matchTopic(String topic, String matchTopic) {
    List<String> topicParts = topic.split('/');
    List<String> matchTopicParts = matchTopic.split('/');

    for (int i = 0; i < topicParts.length; i++) {
      if(matchTopicParts[i] == '#'){
        return true;
      }

      if (topicParts[i] != matchTopicParts[i] && matchTopicParts[i] != '+') {
        return false;
      }
    }

    return true;
  }

  void onSubscribed(String topic) {
  }

  void onDisconnected() {

    final status = client?.connectionStatus;
    final origin = status?.disconnectionOrigin;

    loggingService.logWarning(
      'MQTT Service::Disconnected. '
      'Origin: $origin, '
      'State: ${status?.state}'
    );

    switch (origin) {
      case MqttDisconnectionOrigin.solicited:
        loggingService.logInfo(
          'MQTT Service::Client initiated the disconnection - This is normal if the app was closed, or the user switched away from the map page in the app. Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId'
        );
        break;

      case MqttDisconnectionOrigin.unsolicited:
        loggingService.logWarning(
          'MQTT Service::Unexpected disconnection. - This may indicate a network issue or broker problem. Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId'
        );
        break;

      case MqttDisconnectionOrigin.none:
        loggingService.logWarning(
          'MQTT Service::Disconnection origin is None. - This should not happen, and may indicate that the client was never connected properly to the broker. Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId'
        );
        break;
      case null:
        loggingService.logWarning(
          'MQTT Service::Disconnection origin is Null. Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId'
        );
        break;
    }

    if (pongCount == 3) {
      loggingService.logInfo(
        'MQTT Service::Pong count is correct, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId'
      );
    } else {
      loggingService.logWarning(
        'MQTT Service::Pong count is $pongCount, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId'
      );
    }
   
  }

  void onConnected() {
    loggingService.logInfo('MQTT Service::OnConnected client callback - Client connection was successful for Client ID: $clientId, Session ID: $sessionId');
  }

  void pong() {
    pongCount++;
    loggingService.logInfo('MQTT Service::Ping response client callback invoked Keep Alive Count: $pongCount ${timingService.getTime()} Current number of Subscriptions: ${subscriberList.keys.length}, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
  }

  void subscribe(String topicName, Function(MqttReceivedMessage<MqttMessage?>, DateTime) callback) async {
    loggingService.logInfo("MQTT Service::Subscribing to Topic: $topicName, Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId");
    int retryCount = 0;

    if (client != null) {
      while (client!.connectionStatus!.state != MqttConnectionState.connected) {
        await MqttUtilities.asyncSleep(1);
        retryCount += 1;
        if (retryCount > 3) {
          loggingService.logError('MQTT Service::Unable to Subscribe to Topic. Client is not Connected to Broker');
          return;
        }
      }

      client!.subscribe(topicName, MqttQos.atMostOnce);
      subscriberList[topicName] = callback;
    } else {
      loggingService.logWarning("Unable to subscribe to $topicName. Client is null");
    }
  }

  void unsubscribe(String topicName) {
    if (client != null && subscriberList.containsKey(topicName)) {
      loggingService.logInfo("MQTT Service::Unsubscribing from Topic: $topicName");
      client!.unsubscribe(topicName);
      subscriberList.remove(topicName);
    } else {
      loggingService.logWarning('MQTT Service::Tried to unsubscribe from $topicName, but no active subscription exists.');
    }
  }

  int publish(String message, String topicName) {
    final builder = MqttClientPayloadBuilder();
    builder.addString(message);
    if (client != null && client!.connectionStatus!.state == MqttConnectionState.connected) {
      return client!.publishMessage(topicName, MqttQos.atMostOnce, builder.payload!);
    } else {
      loggingService.logError('MQTT Service::Unable to Send Message. Client is not connected. Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
      return -1;
    }
  }

  int publishBytes(Uint8Buffer message, String topicName) {
    final builder = MqttClientPayloadBuilder();
    builder.addBuffer(message);
    if (client != null && client!.connectionStatus!.state == MqttConnectionState.connected) {
      return client!.publishMessage(topicName, MqttQos.atMostOnce, builder.payload!);
    } else {
      loggingService.logError('MQTT Service::Unable to Send Message. Client is not connected. Device ID: $deviceId, Client ID: $clientId, Session ID: $sessionId');
      return -1;
    }
  }

  void disconnect() {
    loggingService.logInfo("Attempting to Disconnect MQTT Client");
    if (client != null && client!.connectionStatus!.state == MqttConnectionState.connected) {
      loggingService.logInfo('MQTT Service::Disconnecting from MQTT Broker');
      client!.disconnect();
      subscriberList.clear();
      loggingService.logInfo('MQTT Service::Disconnection Complete');
    } else {
      loggingService.logWarning('MQTT Service::Cannot Disconnect. MQTT Client Already Disconnected');
    }
  }
}
