import 'config.dart';

double estimateFare(double distanceKm) =>
    AppConfig.baseFare + AppConfig.farePerKm * distanceKm;

/// Shows whole numbers without decimals (200) and others with two (212.50).
String formatUnits(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

String formatKm(double km) => '${formatUnits(km)} km';
