import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/trip_request.dart';
import '../models/user.dart';

class StoredSession {
  const StoredSession(this.token, this.user);

  final String token;
  final AppUser user;
}

/// Small on-device storage (shared_preferences).
///
/// Stores only two things:
///  1. the signed-in session, so the app opens signed in after a restart;
///  2. the pending booking request, so a retry after a lost response reuses
///     the same request ID.
/// Trips themselves are NOT cached here. After a restart the app asks the
/// server, which is the source of truth.
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;

  static const _sessionKey = 'session';
  static String _pendingKey(String userId) => 'pending_request_$userId';

  // ---- session ----
  Future<void> saveSession(String token, AppUser user) => _prefs.setString(
        _sessionKey,
        jsonEncode({'token': token, 'user': user.toJson()}),
      );

  StoredSession? loadSession() {
    final raw = _prefs.getString(_sessionKey);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return StoredSession(
        map['token'] as String,
        AppUser.fromJson(map['user'] as Map<String, dynamic>),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSession() => _prefs.remove(_sessionKey);

  // ---- pending booking request (one per user) ----
  Future<void> savePending(String userId, PendingRequest request) =>
      _prefs.setString(_pendingKey(userId), jsonEncode(request.toJson()));

  PendingRequest? loadPending(String userId) {
    final raw = _prefs.getString(_pendingKey(userId));
    if (raw == null) return null;
    try {
      return PendingRequest.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearPending(String userId) =>
      _prefs.remove(_pendingKey(userId));
}
