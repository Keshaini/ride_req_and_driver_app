/// App-wide settings.
///
/// The Android emulator reaches the computer's localhost at 10.0.2.2.
/// For a real phone with `adb reverse tcp:3000 tcp:3000`, run:
///   flutter run --dart-define=API_BASE_URL=http://localhost:3000
class AppConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );

  /// If the server has not answered in this time, the outcome is "unknown".
  static const Duration requestTimeout = Duration(seconds: 6);

  // Fictional fare rule, the same as the mock API: base 100 + 20 per km.
  static const double baseFare = 100;
  static const double farePerKm = 20;

  static const double maxDistanceKm = 100;
  static const int maxLabelLength = 80;
}
