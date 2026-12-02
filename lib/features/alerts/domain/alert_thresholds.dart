class AlertThresholds {
  const AlertThresholds({
    this.tempHighC = 35,
    this.windHighMs = 10,
    this.rainAlertEnabled = true,
    this.pressureDropHpa = 3,
  });

  final double tempHighC;
  final double windHighMs;
  final bool rainAlertEnabled;
  final double pressureDropHpa;

  factory AlertThresholds.fromJson(Map<String, dynamic> json) {
    return AlertThresholds(
      tempHighC: (json['temp_high_c'] as num?)?.toDouble() ?? 35,
      windHighMs: (json['wind_high_ms'] as num?)?.toDouble() ?? 10,
      rainAlertEnabled: json['rain_alert_enabled'] as bool? ?? true,
      pressureDropHpa: (json['pressure_drop_hpa'] as num?)?.toDouble() ?? 3,
    );
  }

  Map<String, dynamic> toJson() => {
    'temp_high_c': tempHighC,
    'wind_high_ms': windHighMs,
    'rain_alert_enabled': rainAlertEnabled,
    'pressure_drop_hpa': pressureDropHpa,
  };

  AlertThresholds copyWith({
    double? tempHighC,
    double? windHighMs,
    bool? rainAlertEnabled,
    double? pressureDropHpa,
  }) {
    return AlertThresholds(
      tempHighC: tempHighC ?? this.tempHighC,
      windHighMs: windHighMs ?? this.windHighMs,
      rainAlertEnabled: rainAlertEnabled ?? this.rainAlertEnabled,
      pressureDropHpa: pressureDropHpa ?? this.pressureDropHpa,
    );
  }
}
