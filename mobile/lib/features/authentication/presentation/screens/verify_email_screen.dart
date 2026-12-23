import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/notee_button.dart';
import '../../../../core/widgets/notee_logo.dart';
import '../providers/auth_provider.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _otpController = TextEditingController();

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    final ok = await auth.verifyEmail(
      email: widget.email,
      otp: _otpController.text,
    );
    if (ok && mounted) {
      context.go('/home');
    }
  }

  Future<void> _resend() async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.resendVerification(email: widget.email);
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification code sent to your email')),
      );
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
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const NoteeBrandHeader(markSize: 34, fontSize: 20),
                const SizedBox(height: AppSpacing.s32),
                Text(
                  'Verify your email',
                  style: context.textTheme.displayMedium,
                ),
                const SizedBox(height: AppSpacing.s8),
                Text(
                  'Enter the 6-digit code sent to ${widget.email}',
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
                      return 'Enter the 6-digit verification code';
                    }
                    return null;
                  },
                  decoration: const InputDecoration(
                    hintText: '000000',
                    prefixIcon: Icon(LucideIcons.shieldCheck, size: 18),
                  ),
                ),
                const SizedBox(height: AppSpacing.s24),
                NoteePrimaryButton(
                  label: 'Verify & continue',
                  isLoading: auth.isBusy,
                  onPressed: _submit,
                ),
                const SizedBox(height: AppSpacing.s16),
                Center(
                  child: TextButton(
                    onPressed: auth.isBusy ? null : _resend,
                    child: const Text('Resend verification code'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
