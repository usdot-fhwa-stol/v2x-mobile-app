class GeohashConfig {
  final String symbol;
  final int levels;
  final int publishPrecision;
  final int subscribePrecision;
  final int subscribeGridRadius;

  GeohashConfig({
    required this.symbol,
    required this.levels,
    required this.publishPrecision,
    required this.subscribePrecision,
    required this.subscribeGridRadius,
  });

  factory GeohashConfig.fromJson(Map<String, dynamic> json) {
    return GeohashConfig(
      symbol: json['symbol'] as String? ?? '',
      levels: json['levels'] as int? ?? 0,
      publishPrecision: json['publishPrecision'] as int? ?? 0,
      subscribePrecision: json['subscribePrecision'] as int? ?? 0,
      subscribeGridRadius: json['subscribeGridRadius'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'symbol': symbol,
      'levels': levels,
      'publishPrecision': publishPrecision,
      'subscribePrecision': subscribePrecision,
      'subscribeGridRadius': subscribeGridRadius,
    };
  }
}
