class SensorPoint {
  const SensorPoint({required this.time, required this.value});

  final DateTime time;
  final double value;

  factory SensorPoint.fromJson(Map<String, dynamic> json) {
    return SensorPoint(
      time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
      value: (json['value'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'time': time.toIso8601String(),
    'value': value,
  };
}
