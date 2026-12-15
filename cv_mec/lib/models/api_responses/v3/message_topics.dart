import 'package:cv_mec/models/api_responses/v3/message_topic.dart';

class MessageTopics {
  final String provider;
  final List<MessageTopic> publish;
  final List<MessageTopic> subscribe;

  MessageTopics({
    required this.provider,
    required this.publish,
    required this.subscribe,
  });

  factory MessageTopics.fromJson(Map<String, dynamic> json) {
    final provider = json['provider'] as String?;
    
    if (provider == null) {
      throw Exception('Missing required field: provider');
    }

    final publishList = (json['publish'] as List<dynamic>?)?.map((item) {
      return MessageTopic.fromJson(item as Map<String, dynamic>);
    }).toList() ?? [];

    final subscribeList = (json['subscribe'] as List<dynamic>?)?.map((item) {
      return MessageTopic.fromJson(item as Map<String, dynamic>);
    }).toList() ?? [];

    return MessageTopics(
      provider: provider,
      publish: publishList,
      subscribe: subscribeList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'provider': provider,
      'publish': publish.map((item) => item.toJson()).toList(),
      'subscribe': subscribe.map((item) => item.toJson()).toList(),
    };
  }
}

