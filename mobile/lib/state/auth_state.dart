import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/app_error.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/local_store.dart';

/// Who is signed in. Restores the session after an app restart.
class AuthState extends ChangeNotifier {
  AuthState(this._auth, this._store, this._api) {
    _api.onUnauthorized = _handleUnauthorized;
  }

  final AuthService _auth;
  final LocalStore _store;
  final ApiClient _api;

  AppUser? _user;
  bool _busy = false;
  String? _error;

  /// Set from main.dart so other state objects can react to sign in / sign out.
  void Function(AppUser user)? onLoggedIn;
  VoidCallback? onLoggedOut;

  AppUser? get user => _user;
  bool get busy => _busy;
  String? get error => _error;

  /// Called once at startup: signs in again from the saved session.
  Future<void> restoreSession() async {
    final session = _store.loadSession();
    if (session == null) return;
    _api.token = session.token;
    _user = session.user;
    onLoggedIn?.call(session.user);
    notifyListeners();
  }

  Future<bool> login(String username, String password) async {
    if (_busy) return false; // ignore repeated taps
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _auth.login(username.trim(), password);
      _api.token = result.token;
      _user = result.user;
      await _store.saveSession(result.token, result.user);
      onLoggedIn?.call(result.user);
      _busy = false;
      notifyListeners();
      return true;
    } on AppError catch (e) {
      _error = e.message;
      _busy = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    _api.token = null;
    _user = null;
    await _store.clearSession();
    onLoggedOut?.call();
    notifyListeners();
  }

  void _handleUnauthorized() {
    if (_user == null) return;
    logout();
    _error = 'Your session expired. Please sign in again.';
    notifyListeners();
  }
}
