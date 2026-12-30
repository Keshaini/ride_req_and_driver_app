import 'config.dart';

/// Fictional fare rule: base 100 + 20 per simulated km (5 km = 200 units).
/// This is only a preview. The server calculates the official fare.
double estimateFare(double distanceKm) =>
    AppConfig.baseFare + AppConfig.farePerKm * distanceKm;

/// Shows whole numbers without decimals (200) and others with two (212.50).
String formatUnits(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

String formatKm(double km) => '${formatUnits(km)} km';
