import '../../../../core/network/api_client.dart';
import '../models/user_model.dart';

class AuthResult {
  const AuthResult({required this.user, required this.token});

  final UserModel user;
  final String token;
}

class AuthRepository {
  AuthRepository(this._api);

  final ApiClient _api;

  Future<AuthResult?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await _api.post('/auth/register', data: {
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'password': password,
    });
    final data = res['data'] as Map<String, dynamic>;
    if (data['token'] != null && data['user'] != null) {
      return AuthResult(
        user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
        token: data['token'] as String,
      );
    }
    return null;
  }

  Future<AuthResult> verifyEmail({
    required String email,
    required String otp,
  }) async {
    final res = await _api.post('/auth/verify-email', data: {
      'email': email.trim().toLowerCase(),
      'otp': otp.trim(),
    });
    final data = res['data'] as Map<String, dynamic>;
    return AuthResult(
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
      token: data['token'] as String,
    );
  }

  Future<void> resendVerification({required String email}) async {
    await _api.post('/auth/resend-verification', data: {
      'email': email.trim().toLowerCase(),
    });
  }

  Future<void> forgotPassword({required String email}) async {
    await _api.post('/auth/forgot-password', data: {
      'email': email.trim().toLowerCase(),
    });
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    await _api.post('/auth/reset-password', data: {
      'email': email.trim().toLowerCase(),
      'otp': otp.trim(),
      'newPassword': newPassword,
    });
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final res = await _api.post('/auth/login', data: {
      'email': email.trim().toLowerCase(),
      'password': password,
    });
    final data = res['data'] as Map<String, dynamic>;
    return AuthResult(
      user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
      token: data['token'] as String,
    );
  }

  Future<UserModel> getMe() async {
    final res = await _api.get('/auth/me');
    final data = res['data'] as Map<String, dynamic>;
    return UserModel.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> logout() async {
    await _api.post('/auth/logout');
  }
}
