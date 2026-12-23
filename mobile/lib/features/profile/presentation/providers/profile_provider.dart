import 'package:flutter/foundation.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../authentication/data/models/user_model.dart';
import '../../data/repositories/profile_repository.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._repository);

  final ProfileRepository _repository;

  bool _isBusy = false;
  String? _errorMessage;

  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<UserModel?> updateProfile({
    String? name,
    String? email,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      return await _repository.updateProfile(name: name, email: email);
    } on AppException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Could not update profile.';
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not update password.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> deleteAccount({required String password}) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.deleteAccount(password: password);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not delete account.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
