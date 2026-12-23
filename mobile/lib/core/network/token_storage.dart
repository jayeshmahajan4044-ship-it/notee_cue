import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class SecureTokenStore {
  Future<void> saveToken(String token);
  Future<String?> readToken();
  Future<void> clearToken();
  Future<void> saveRememberedEmail(String? email);
  Future<String?> readRememberedEmail();
  Future<bool> isOnboardingSeen();
  Future<void> markOnboardingSeen();
}

class TokenStorage implements SecureTokenStore {
  TokenStorage({
    FlutterSecureStorage? secureStorage,
    SharedPreferences? prefs,
  })  : _secureStorage = secureStorage ?? const FlutterSecureStorage(),
        _prefs = prefs;

  static const String _tokenKey = 'notee_jwt_token';
  static const String _rememberEmailKey = 'notee_remembered_email';
  static const String _onboardingSeenKey = 'notee_onboarding_seen';

  final FlutterSecureStorage _secureStorage;
  SharedPreferences? _prefs;

  Future<SharedPreferences> get _preferences async =>
      _prefs ??= await SharedPreferences.getInstance();

  @override
  Future<void> saveToken(String token) async {
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  @override
  Future<String?> readToken() async {
    return _secureStorage.read(key: _tokenKey);
  }

  @override
  Future<void> clearToken() async {
    await _secureStorage.delete(key: _tokenKey);
  }

  @override
  Future<void> saveRememberedEmail(String? email) async {
    final prefs = await _preferences;
    if (email == null || email.trim().isEmpty) {
      await prefs.remove(_rememberEmailKey);
    } else {
      await prefs.setString(_rememberEmailKey, email.trim().toLowerCase());
    }
  }

  @override
  Future<String?> readRememberedEmail() async {
    final prefs = await _preferences;
    return prefs.getString(_rememberEmailKey);
  }

  @override
  Future<bool> isOnboardingSeen() async {
    final prefs = await _preferences;
    return prefs.getBool(_onboardingSeenKey) ?? false;
  }

  @override
  Future<void> markOnboardingSeen() async {
    final prefs = await _preferences;
    await prefs.setBool(_onboardingSeenKey, true);
  }
}
