import '../core/api_client.dart';
import '../models/user.dart';

class LoginResult {
  const LoginResult(this.token, this.user);

  final String token;
  final AppUser user;
}

class AuthService {
  AuthService(this._api);

  final ApiClient _api;

  Future<LoginResult> login(String username, String password) async {
    final res = await _api.post(
      '/auth/login',
      body: {'username': username, 'password': password},
    );
    final data = res.data as Map<String, dynamic>;
    return LoginResult(
      data['token'] as String,
      AppUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }
}
