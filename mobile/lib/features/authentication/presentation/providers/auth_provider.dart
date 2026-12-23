import 'package:flutter/foundation.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/network/token_storage.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';

enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required AuthRepository repository,
    required SecureTokenStore tokenStorage,
  })  : _repository = repository,
        _tokenStorage = tokenStorage;

  final AuthRepository _repository;
  final SecureTokenStore _tokenStorage;

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  bool _isBusy = false;
  bool _requiresVerification = false;
  bool _onboardingSeen = false;
  String? _rememberedEmail;
  String? _errorMessage;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  bool get isBusy => _isBusy;
  bool get requiresVerification => _requiresVerification;
  bool get onboardingSeen => _onboardingSeen;
  String? get rememberedEmail => _rememberedEmail;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _user != null;

  void clearError() {
    if (_errorMessage != null || _requiresVerification) {
      _errorMessage = null;
      _requiresVerification = false;
      notifyListeners();
    }
  }

  Future<void> initialize() async {
    _onboardingSeen = await _tokenStorage.isOnboardingSeen();
    _rememberedEmail = await _tokenStorage.readRememberedEmail();

    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      _status = AuthStatus.unauthenticated;
      _user = null;
      notifyListeners();
      return;
    }

    try {
      _user = await _repository.getMe();
      _status = AuthStatus.authenticated;
    } catch (_) {
      await _tokenStorage.clearToken();
      _user = null;
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    if (!_onboardingSeen) {
      _onboardingSeen = true;
      await _tokenStorage.markOnboardingSeen();
      notifyListeners();
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    _requiresVerification = false;
    notifyListeners();

    try {
      final result = await _repository.register(
        name: name,
        email: email,
        password: password,
      );
      if (result != null) {
        await _tokenStorage.saveToken(result.token);
        await _tokenStorage.markOnboardingSeen();
        _onboardingSeen = true;
        _requiresVerification = false;
        _user = result.user;
        _status = AuthStatus.authenticated;
      }
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not create your account. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> verifyEmail({
    required String email,
    required String otp,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.verifyEmail(email: email, otp: otp);
      await _tokenStorage.saveToken(result.token);
      await _tokenStorage.markOnboardingSeen();
      _onboardingSeen = true;
      _requiresVerification = false;
      _user = result.user;
      _status = AuthStatus.authenticated;
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Verification failed. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> resendVerification({required String email}) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.resendVerification(email: email);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not resend verification code.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> forgotPassword({required String email}) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.forgotPassword(email: email);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not send reset code. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.resetPassword(
        email: email,
        otp: otp,
        newPassword: newPassword,
      );
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not reset password. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    required bool rememberEmail,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.login(email: email, password: password);
      await _tokenStorage.saveToken(result.token);
      await _tokenStorage.markOnboardingSeen();
      _onboardingSeen = true;

      if (rememberEmail) {
        final normalized = email.trim().toLowerCase();
        await _tokenStorage.saveRememberedEmail(normalized);
        _rememberedEmail = normalized;
      } else {
        await _tokenStorage.saveRememberedEmail(null);
        _rememberedEmail = null;
      }

      _user = result.user;
      _status = AuthStatus.authenticated;
      return true;
    } on AppException catch (e) {
      _requiresVerification = e.statusCode == 403;
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Sign in failed. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    _isBusy = true;
    notifyListeners();
    try {
      await _repository.logout();
    } catch (_) {
      // Clear local session regardless of network reachability
    } finally {
      await _tokenStorage.clearToken();
      _user = null;
      _status = AuthStatus.unauthenticated;
      _errorMessage = null;
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> clearSession() async {
    await _tokenStorage.clearToken();
    await _tokenStorage.saveRememberedEmail(null);
    _rememberedEmail = null;
    _user = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> handleUnauthorized() async {
    if (_status == AuthStatus.unauthenticated) return;
    await _tokenStorage.clearToken();
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  void updateUser(UserModel updated) {
    _user = updated;
    notifyListeners();
  }
}
