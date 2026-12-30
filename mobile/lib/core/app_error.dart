import '../models/trip.dart';

enum ErrorKind {
  network,
  timeout,
  unauthorized,
  forbidden,
  conflict,
  validation,
  notFound,
  server,
  unknown,
}

/// One error type for everything that can go wrong when talking to the API.
class AppError implements Exception {
  const AppError({
    required this.kind,
    required this.message,
    this.code = 'UNKNOWN',
    this.fieldErrors = const {},
    this.trip,
    this.statusCode,
  });

  final ErrorKind kind;
  final String code;
  final String message;
  final Map<String, String> fieldErrors;

  /// On conflict errors the server returns the real trip so the app can refresh.
  final Trip? trip;
  final int? statusCode;

  /// True when the request may or may not have reached the server.
  /// In that case the app must keep its request ID and retry with the same one.
  bool get outcomeUnknown =>
      kind == ErrorKind.timeout ||
      kind == ErrorKind.network ||
      kind == ErrorKind.server;

  @override
  String toString() => 'AppError($code): $message';
}
