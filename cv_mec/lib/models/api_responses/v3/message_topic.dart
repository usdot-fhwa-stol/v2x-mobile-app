import 'package:cv_mec/models/msg_types.dart';
import 'payload_format.dart';
import 'payload_encoding.dart';

class MessageTopic {
  final MsgType messageType;
  final int messageId;
  final String topic;
  final PayloadFormat payloadFormat;
  final PayloadEncoding payloadEncoding;

  MessageTopic({
    required this.messageType,
    required this.messageId,
    required this.topic,
    required this.payloadFormat,
    required this.payloadEncoding,
  });

  factory MessageTopic.fromJson(Map<String, dynamic> json) {
    final messageTypeString = json['messageType'] as String?;
    final messageId = json['messageId'] as int?;
    final topic = json['topic'] as String?;
    final payloadFormatString = json['payloadFormat'] as String?;
    final payloadEncodingString = json['payloadEncoding'] as String?;

    if (messageTypeString == null || messageId == null || topic == null || 
        payloadFormatString == null || payloadEncodingString == null) {
      throw Exception('Missing required fields in MessageTopic: '
          'messageType, messageId, topic, payloadFormat, or payloadEncoding');
    }

    final messageType = msgTypeFromName(messageTypeString) ?? MsgType.UNKNOWN;
    final payloadFormat = PayloadFormat.values.firstWhere(
      (e) => e.toString().split('.').last == payloadFormatString,
      orElse: () => PayloadFormat.UNSIGNED_UPER,
    );
    final payloadEncoding = PayloadEncoding.values.firstWhere(
      (e) => e.toString().split('.').last == payloadEncodingString,
      orElse: () => PayloadEncoding.BINARY,
    );

    return MessageTopic(
      messageType: messageType,
      messageId: messageId,
      topic: topic,
      payloadFormat: payloadFormat,
      payloadEncoding: payloadEncoding,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'messageType': messageType.name,
      'messageId': messageId,
      'topic': topic,
      'payloadFormat': payloadFormat.toString().split('.').last,
      'payloadEncoding': payloadEncoding.toString().split('.').last,
    };
  }
}