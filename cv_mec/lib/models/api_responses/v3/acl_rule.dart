import 'geohash_config.dart';

class AclRule {
  final String name;
  final int subscribeLimit;
  final int publishRateLimit;
  final GeohashConfig geohash;
  final List<String> publish;
  final List<String> subscribe;

  AclRule({
    required this.name,
    required this.subscribeLimit,
    required this.publishRateLimit,
    required this.geohash,
    required this.publish,
    required this.subscribe,
  });

  factory AclRule.fromJson(Map<String, dynamic> json) {
    return AclRule(
      name: json['name'] as String? ?? '',
      subscribeLimit: json['subscribeLimit'] as int? ?? 0,
      publishRateLimit: json['publishRateLimit'] as int? ?? 0,
      geohash: json['geohash'] != null
          ? GeohashConfig.fromJson(json['geohash'] as Map<String, dynamic>)
          : GeohashConfig(
              symbol: '',
              levels: 0,
              publishPrecision: 0,
              subscribePrecision: 0,
              subscribeGridRadius: 0,
            ),
      publish: List<String>.from(json['publish'] as List? ?? []),
      subscribe: List<String>.from(json['subscribe'] as List? ?? []),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'subscribeLimit': subscribeLimit,
      'publishRateLimit': publishRateLimit,
      'geohash': geohash.toJson(),
      'publish': publish,
      'subscribe': subscribe,
    };
  }
}
