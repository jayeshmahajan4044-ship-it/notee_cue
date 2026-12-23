import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/notee_button.dart';
import '../../../../core/widgets/notee_logo.dart';
import '../providers/auth_provider.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _codeSent = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    final ok = await auth.forgotPassword(email: _emailController.text);
    if (ok && mounted) {
      setState(() => _codeSent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('If an account exists, a reset code was sent'),
        ),
      );
    }
  }

  Future<void> _resetPassword() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    if (!(_resetFormKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    final ok = await auth.resetPassword(
      email: _emailController.text,
      otp: _otpController.text,
      newPassword: _passwordController.text,
    );
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset successfully. Sign in now.'),
        ),
      );
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () {
            auth.clearError();
            context.go('/login');
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s24,
            vertical: AppSpacing.s16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const NoteeBrandHeader(markSize: 34, fontSize: 20),
              const SizedBox(height: AppSpacing.s32),
              Text(
                _codeSent ? 'Set a new password' : 'Forgot password',
                style: context.textTheme.displayMedium,
              ),
              const SizedBox(height: AppSpacing.s8),
              Text(
                _codeSent
                    ? 'Enter the 6-digit code sent to ${_emailController.text.trim()} and choose a new password.'
                    : 'Enter your account email and we will send a 6-digit reset code.',
                style: context.textTheme.bodyLarge?.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              if (auth.errorMessage != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.s12),
                  decoration: BoxDecoration(
                    color: colors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadii.input),
                    border: Border.all(
                      color: colors.error.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.circleAlert,
                        size: 18,
                        color: colors.error,
                      ),
                      const SizedBox(width: AppSpacing.s12),
                      Expanded(
                        child: Text(
                          auth.errorMessage!,
                          style: context.textTheme.bodyMedium?.copyWith(
                            color: colors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s16),
              ],
              if (!_codeSent)
                Form(
                  key: _emailFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Email', style: context.textTheme.labelLarge),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        validator: AppValidators.email,
                        decoration: const InputDecoration(
                          hintText: 'you@example.com',
                          prefixIcon: Icon(LucideIcons.mail, size: 18),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      NoteePrimaryButton(
                        label: 'Send reset code',
                        isLoading: auth.isBusy,
                        onPressed: _sendCode,
                      ),
                    ],
                  ),
                )
              else
                Form(
                  key: _resetFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('6-digit code', style: context.textTheme.labelLarge),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.length != 6) {
                            return 'Enter the 6-digit reset code';
                          }
                          return null;
                        },
                        decoration: const InputDecoration(
                          hintText: '000000',
                          prefixIcon: Icon(LucideIcons.shieldCheck, size: 18),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      Text('New password', style: context.textTheme.labelLarge),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        validator: AppValidators.password,
                        decoration: InputDecoration(
                          hintText: 'At least 8 characters',
                          prefixIcon: const Icon(LucideIcons.lock, size: 18),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      Text(
                        'Confirm password',
                        style: context.textTheme.labelLarge,
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: _confirmController,
                        obscureText: _obscureConfirm,
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Please confirm your password';
                          }
                          if (v != _passwordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          hintText: 'Re-enter new password',
                          prefixIcon: const Icon(LucideIcons.lock, size: 18),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscureConfirm = !_obscureConfirm,
                            ),
                            icon: Icon(
                              _obscureConfirm
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      NoteePrimaryButton(
                        label: 'Reset password',
                        isLoading: auth.isBusy,
                        onPressed: _resetPassword,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
