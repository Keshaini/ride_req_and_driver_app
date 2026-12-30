import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/trip.dart';
import 'app_error.dart';
import 'config.dart';

class ApiResponse {
  const ApiResponse(this.statusCode, this.data, this.headers);

  final int statusCode;
  final dynamic data;
  final Map<String, String> headers;

  /// True when the server recognised the request ID and returned the original trip.
  bool get replayed => headers['idempotent-replayed'] == 'true';
}

/// Thin wrapper around the HTTP client: adds the token, applies a timeout and
/// turns every failure into an [AppError].
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? AppConfig.baseUrl;

  final http.Client _client;
  final String baseUrl;

  String? token;

  /// Called when the server says the session is no longer valid (401).
  void Function()? onUnauthorized;

  Future<ApiResponse> get(String path) => _send('GET', path);

  Future<ApiResponse> post(String path, {Map<String, dynamic>? body}) =>
      _send('POST', path, body: body);

  Future<ApiResponse> patch(String path, {Map<String, dynamic>? body}) =>
      _send('PATCH', path, body: body);

  Future<ApiResponse> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final encoded = body == null ? null : jsonEncode(body);

    final http.Response response;
    try {
      final Future<http.Response> call;
      switch (method) {
        case 'POST':
          call = _client.post(uri, headers: headers, body: encoded);
          break;
        case 'PATCH':
          call = _client.patch(uri, headers: headers, body: encoded);
          break;
        default:
          call = _client.get(uri, headers: headers);
      }
      response = await call.timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw const AppError(
        kind: ErrorKind.timeout,
        code: 'TIMEOUT',
        message: 'The server took too long to respond.',
      );
    } on SocketException {
      throw const AppError(
        kind: ErrorKind.network,
        code: 'NETWORK',
        message: 'Cannot reach the server. Check that the API is running.',
      );
    } on http.ClientException {
      throw const AppError(
        kind: ErrorKind.network,
        code: 'NETWORK',
        message: 'The connection was lost before the server answered.',
      );
    }

    dynamic data;
    if (response.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        data = null;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return ApiResponse(response.statusCode, data, response.headers);
    }
    throw _toError(response.statusCode, data, path);
  }

  AppError _toError(int status, dynamic data, String path) {
    var code = 'HTTP_$status';
    var message = 'Something went wrong (code $status).';
    final fieldErrors = <String, String>{};
    Trip? trip;

    if (data is Map<String, dynamic>) {
      final error = data['error'];
      if (error is Map<String, dynamic>) {
        code = (error['code'] ?? code).toString();
        message = (error['message'] ?? message).toString();
      }
      final fields = data['fieldErrors'];
      if (fields is Map) {
        fields.forEach((key, value) {
          fieldErrors[key.toString()] = value.toString();
        });
      }
      final tripJson = data['trip'];
      if (tripJson is Map<String, dynamic>) {
        trip = Trip.fromJson(tripJson);
      }
    }

    if (status == 401 && path != '/auth/login') {
      onUnauthorized?.call();
    }

    return AppError(
      kind: _kindFor(status),
      code: code,
      message: message,
      fieldErrors: fieldErrors,
      trip: trip,
      statusCode: status,
    );
  }

  ErrorKind _kindFor(int status) {
    if (status == 400 || status == 422) return ErrorKind.validation;
    if (status == 401) return ErrorKind.unauthorized;
    if (status == 403) return ErrorKind.forbidden;
    if (status == 404) return ErrorKind.notFound;
    if (status == 409) return ErrorKind.conflict;
    if (status >= 500) return ErrorKind.server;
    return ErrorKind.unknown;
  }
}
