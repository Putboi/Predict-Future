import '../../shared/models/enums.dart';

const List<String> _dayNames = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

const List<String> _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String dayName(DateTime date) => _dayNames[date.weekday - 1];

String shortDate(DateTime date) => '${date.day} ${_monthNames[date.month - 1]}';

String fullDate(DateTime date) =>
    '${dayName(date)}, ${date.day} ${_monthNames[date.month - 1]} ${date.year}';

String formatTime(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

String formatHourLabel(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}.00';

String relativeTime(DateTime time, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(time);
  if (diff.isNegative) return 'Baru saja';
  if (diff.inSeconds < 60) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  return '${diff.inDays} hari lalu';
}

double convertTemperature(double celsius, TemperatureUnit unit) {
  if (unit == TemperatureUnit.celsius) return celsius;
  return celsius * 9 / 5 + 32;
}

String formatTemperature(
  double celsius,
  TemperatureUnit unit, {
  int decimals = 0,
}) {
  final value = convertTemperature(celsius, unit);
  return '${value.toStringAsFixed(decimals)}°';
}

String temperatureWithUnit(double celsius, TemperatureUnit unit) {
  return '${formatTemperature(celsius, unit)}${unit.symbol.substring(1)}';
}

double convertWind(double metersPerSecond, WindUnit unit) {
  return switch (unit) {
    WindUnit.metersPerSecond => metersPerSecond,
    WindUnit.kilometersPerHour => metersPerSecond * 3.6,
    WindUnit.knots => metersPerSecond * 1.94384,
  };
}

String formatWind(double metersPerSecond, WindUnit unit, {int decimals = 1}) {
  return '${convertWind(metersPerSecond, unit).toStringAsFixed(decimals)} ${unit.symbol}';
}

double convertPressure(double hectopascal, PressureUnit unit) {
  if (unit == PressureUnit.hectopascal) return hectopascal;
  return hectopascal * 0.750062;
}

String formatPressure(
  double hectopascal,
  PressureUnit unit, {
  int decimals = 0,
}) {
  return '${convertPressure(hectopascal, unit).toStringAsFixed(decimals)} ${unit.symbol}';
}

String formatLux(double lux) {
  if (lux >= 1000) {
    return '${(lux / 1000).toStringAsFixed(1)}k lux';
  }
  return '${lux.toStringAsFixed(0)} lux';
}

String formatPercent(double value, {int decimals = 0}) =>
    '${value.toStringAsFixed(decimals)}%';

double computeHeatIndexC(double temperatureC, double humidityPct) {
  if (temperatureC < 27) return temperatureC;
  final t = temperatureC;
  final rh = humidityPct;
  return -8.78469475556 +
      1.61139411 * t +
      2.33854883889 * rh -
      0.14611605 * t * rh -
      0.012308094 * t * t -
      0.0164248277778 * rh * rh +
      0.002211732 * t * t * rh +
      0.00072546 * t * rh * rh -
      0.000003582 * t * t * rh * rh;
}

bool isNight(DateTime time) => time.hour < 6 || time.hour >= 18;
