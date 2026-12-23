import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/notee_button.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../tasks/presentation/providers/task_provider.dart';
import '../providers/profile_provider.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _showEditProfileSheet(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final profileProvider = context.read<ProfileProvider>();
    final user = auth.user;
    if (user == null) return;

    profileProvider.clearError();
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: user.name);
    final emailCtrl = TextEditingController(text: user.email);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.s24,
            AppSpacing.s24,
            AppSpacing.s24,
            MediaQuery.of(sheetCtx).viewInsets.bottom + AppSpacing.s24,
          ),
          child: Consumer<ProfileProvider>(
            builder: (ctx, p, _) => Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Edit profile', style: ctx.textTheme.headlineMedium),
                  const SizedBox(height: AppSpacing.s16),
                  if (p.errorMessage != null) ...[
                    Text(
                      p.errorMessage!,
                      style: ctx.textTheme.bodyMedium?.copyWith(
                        color: ctx.noteeColors.error,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                  ],
                  Text('Full name', style: ctx.textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.s8),
                  TextFormField(
                    controller: nameCtrl,
                    validator: AppValidators.name,
                    textCapitalization: TextCapitalization.words,
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Text('Email', style: ctx.textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.s8),
                  TextFormField(
                    controller: emailCtrl,
                    validator: AppValidators.email,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  NoteePrimaryButton(
                    label: 'Save changes',
                    isLoading: p.isBusy,
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      final updated = await p.updateProfile(
                        name: nameCtrl.text,
                        email: emailCtrl.text,
                      );
                      if (updated != null && sheetCtx.mounted) {
                        auth.updateUser(updated);
                        Navigator.of(sheetCtx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Profile updated')),
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    nameCtrl.dispose();
    emailCtrl.dispose();
  }

  Future<void> _showChangePasswordSheet(BuildContext context) async {
    final profileProvider = context.read<ProfileProvider>();
    profileProvider.clearError();

    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        bool obscureCurrent = true;
        bool obscureNew = true;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.s24,
                AppSpacing.s24,
                AppSpacing.s24,
                MediaQuery.of(sheetCtx).viewInsets.bottom + AppSpacing.s24,
              ),
              child: Consumer<ProfileProvider>(
                builder: (c, p, _) => Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Change password',
                        style: c.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      if (p.errorMessage != null) ...[
                        Text(
                          p.errorMessage!,
                          style: c.textTheme.bodyMedium?.copyWith(
                            color: c.noteeColors.error,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                      ],
                      Text('Current password', style: c.textTheme.labelLarge),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: currentCtrl,
                        obscureText: obscureCurrent,
                        validator: AppValidators.loginPassword,
                        decoration: InputDecoration(
                          suffixIcon: IconButton(
                            onPressed: () => setSheetState(
                              () => obscureCurrent = !obscureCurrent,
                            ),
                            icon: Icon(
                              obscureCurrent
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      Text('New password', style: c.textTheme.labelLarge),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: newCtrl,
                        obscureText: obscureNew,
                        validator: AppValidators.password,
                        decoration: InputDecoration(
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setSheetState(() => obscureNew = !obscureNew),
                            icon: Icon(
                              obscureNew
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      Text(
                        'Confirm new password',
                        style: c.textTheme.labelLarge,
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: confirmCtrl,
                        obscureText: obscureNew,
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Please confirm your new password';
                          }
                          if (v != newCtrl.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      NoteePrimaryButton(
                        label: 'Update password',
                        isLoading: p.isBusy,
                        onPressed: () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          final ok = await p.changePassword(
                            currentPassword: currentCtrl.text,
                            newPassword: newCtrl.text,
                          );
                          if (ok && sheetCtx.mounted) {
                            Navigator.of(sheetCtx).pop();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Password updated'),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    currentCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You will need to sign back in to access your tasks.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: ctx.noteeColors.error,
            ),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<TaskProvider>().resetState();
      await context.read<AuthProvider>().logout();
      if (context.mounted) context.go('/login');
    }
  }

  Future<void> _showDeleteAccountSheet(BuildContext context) async {
    final passwordCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var obscurePassword = true;
    context.read<ProfileProvider>().clearError();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.s24,
                AppSpacing.s24,
                AppSpacing.s24,
                MediaQuery.of(sheetCtx).viewInsets.bottom + AppSpacing.s24,
              ),
              child: Consumer<ProfileProvider>(
                builder: (c, p, _) => Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delete account',
                        style: c.textTheme.headlineMedium?.copyWith(
                          color: c.noteeColors.error,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s8),
                      Text(
                        'This permanently deletes your account and all your tasks. This action cannot be undone.',
                        style: c.textTheme.bodyMedium?.copyWith(
                          color: c.noteeColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      if (p.errorMessage != null) ...[
                        Text(
                          p.errorMessage!,
                          style: c.textTheme.bodyMedium?.copyWith(
                            color: c.noteeColors.error,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                      ],
                      Text('Confirm password', style: c.textTheme.labelLarge),
                      const SizedBox(height: AppSpacing.s8),
                      TextFormField(
                        controller: passwordCtrl,
                        obscureText: obscurePassword,
                        validator: AppValidators.loginPassword,
                        decoration: InputDecoration(
                          suffixIcon: IconButton(
                            onPressed: () => setSheetState(
                              () => obscurePassword = !obscurePassword,
                            ),
                            icon: Icon(
                              obscurePassword
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s24),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: p.isBusy
                              ? null
                              : () async {
                                  if (!(formKey.currentState?.validate() ??
                                      false)) {
                                    return;
                                  }
                                  final ok = await p.deleteAccount(
                                    password: passwordCtrl.text,
                                  );
                                  if (ok && sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                    if (context.mounted) {
                                      context.read<TaskProvider>().resetState();
                                      await context
                                          .read<AuthProvider>()
                                          .clearSession();
                                      if (context.mounted) {
                                        context.go('/login');
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text('Account deleted'),
                                          ),
                                        );
                                      }
                                    }
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.noteeColors.error,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: p.isBusy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Permanently delete account'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    passwordCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.s20,
            AppSpacing.screenHorizontal,
            AppSpacing.s32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Profile', style: context.textTheme.headlineLarge),
                  IconButton(
                    onPressed: () => context.push('/settings'),
                    tooltip: 'Settings',
                    style: IconButton.styleFrom(
                      backgroundColor: colors.primarySurface,
                      side: BorderSide(color: colors.border),
                    ),
                    icon: const Icon(LucideIcons.settings, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s24),
              NoteeCard(
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: colors.isDark
                            ? colors.secondarySurface
                            : colors.softLavender,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          user?.initials ?? 'N',
                          style: context.textTheme.headlineMedium?.copyWith(
                            color: colors.isDark
                                ? colors.primaryAccent
                                : colors.secondaryAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? '',
                            style: context.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            user?.email ?? '',
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: colors.secondaryText,
                            ),
                          ),
                          if (user != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Member since ${DateFormatter.fullDate(user.createdAt.toLocal())}',
                              style: context.textTheme.labelSmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              Text(
                'Account',
                style: context.textTheme.labelLarge?.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              NoteeCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SettingsTile(
                      icon: LucideIcons.userPen,
                      title: 'Edit profile',
                      subtitle: 'Update your display name or email',
                      onTap: () => _showEditProfileSheet(context),
                    ),
                    const Divider(),
                    _SettingsTile(
                      icon: LucideIcons.keyRound,
                      title: 'Change password',
                      subtitle: 'Keep your account secure',
                      onTap: () => _showChangePasswordSheet(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              Text(
                'Workspace',
                style: context.textTheme.labelLarge?.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              NoteeCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SettingsTile(
                      icon: LucideIcons.circleCheck,
                      title: 'Completed tasks',
                      subtitle: 'View archive and reopen finished items',
                      onTap: () => context.push('/tasks/completed'),
                    ),
                    const Divider(),
                    _SettingsTile(
                      icon: LucideIcons.palette,
                      title: 'Appearance & settings',
                      subtitle: 'Light, dark, or system theme',
                      onTap: () => context.push('/settings'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              NoteeCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _SettingsTile(
                      icon: LucideIcons.logOut,
                      title: 'Sign out',
                      titleColor: colors.error,
                      iconColor: colors.error,
                      showChevron: false,
                      onTap: () => _confirmLogout(context),
                    ),
                    const Divider(),
                    _SettingsTile(
                      icon: LucideIcons.trash2,
                      title: 'Delete account',
                      subtitle: 'Permanently remove your account and tasks',
                      titleColor: colors.error,
                      iconColor: colors.error,
                      showChevron: false,
                      onTap: () => _showDeleteAccountSheet(context),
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

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.titleColor,
    this.iconColor,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? titleColor;
  final Color? iconColor;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s16,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colors.secondarySurface,
                borderRadius: BorderRadius.circular(AppSpacing.s12),
              ),
              child: Icon(
                icon,
                size: 18,
                color: iconColor ?? colors.primaryText,
              ),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textTheme.titleMedium?.copyWith(
                      color: titleColor ?? colors.primaryText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: context.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            if (showChevron)
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: colors.secondaryText,
              ),
          ],
        ),
      ),
    );
  }
}
