import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../glance/data/services/glance_settings_store.dart';
import '../../../glance/presentation/providers/glance_connection_provider.dart';
import '../../../tasks/presentation/providers/task_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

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

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final themeProvider = context.watch<ThemeProvider>();

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          tooltip: 'Back',
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
        ),
        title: const Text('Settings'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenHorizontal,
            AppSpacing.s12,
            AppSpacing.screenHorizontal,
            AppSpacing.s32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Appearance',
                style: context.textTheme.labelLarge?.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              NoteeCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _ThemeOptionTile(
                      icon: LucideIcons.sun,
                      title: 'Light mode',
                      subtitle: 'Crisp white surfaces and soft lavender',
                      selected: themeProvider.themeMode == ThemeMode.light,
                      onTap: () => themeProvider.setThemeMode(ThemeMode.light),
                    ),
                    const Divider(),
                    _ThemeOptionTile(
                      icon: LucideIcons.moon,
                      title: 'Dark mode',
                      subtitle: 'Deep charcoal with high-contrast lime',
                      selected: themeProvider.themeMode == ThemeMode.dark,
                      onTap: () => themeProvider.setThemeMode(ThemeMode.dark),
                    ),
                    const Divider(),
                    _ThemeOptionTile(
                      icon: LucideIcons.smartphone,
                      title: 'System default',
                      subtitle: 'Match your device appearance',
                      selected: themeProvider.themeMode == ThemeMode.system,
                      onTap: () => themeProvider.setThemeMode(ThemeMode.system),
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
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s16,
                        vertical: AppSpacing.s4,
                      ),
                      leading: Icon(
                        LucideIcons.user,
                        size: 20,
                        color: colors.primaryText,
                      ),
                      title: Text(
                        'Account settings',
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: colors.secondaryText,
                      ),
                      onTap: () => context.go('/profile'),
                    ),
                    const Divider(),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s16,
                        vertical: AppSpacing.s4,
                      ),
                      leading: Icon(
                        LucideIcons.info,
                        size: 20,
                        color: colors.secondaryText,
                      ),
                      title: Text(
                        'App version',
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: Text(
                        '1.0.0',
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s24),
              Text(
                'Notee Glance',
                style: context.textTheme.labelLarge?.copyWith(
                  color: colors.secondaryText,
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              _GlanceSettingsCard(),
              const SizedBox(height: AppSpacing.s24),
              NoteeCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s16,
                    vertical: AppSpacing.s4,
                  ),
                  leading: Icon(
                    LucideIcons.logOut,
                    size: 20,
                    color: colors.error,
                  ),
                  title: Text(
                    'Sign out',
                    style: context.textTheme.titleMedium?.copyWith(
                      color: colors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => _confirmLogout(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlanceSettingsCard extends StatefulWidget {
  @override
  State<_GlanceSettingsCard> createState() => _GlanceSettingsCardState();
}

class _GlanceSettingsCardState extends State<_GlanceSettingsCard> {
  final _store = GlanceSettingsStore();
  bool _hasKey = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = await _store.getSavedGeminiApiKey();
    if (mounted) {
      setState(() => _hasKey = key != null && key.isNotEmpty);
    }
  }

  Future<void> _editApiKey() async {
    final existing = await _store.getSavedGeminiApiKey() ?? '';
    if (!mounted) return;
    final controller = TextEditingController(text: existing);

    final saved = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gemini AI Key (Optional)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Optional: Add a Gemini API key to summarize long notes with AI. '
              'Notee Glance always works 100% offline without a key.',
            ),
            const SizedBox(height: AppSpacing.s12),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Gemini API Key',
                hintText: 'AIza...',
              ),
            ),
          ],
        ),
        actions: [
          if (existing.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(''),
              style: TextButton.styleFrom(
                foregroundColor: ctx.noteeColors.error,
              ),
              child: const Text('Clear'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    controller.dispose();
    if (saved != null) {
      await _store.saveGeminiApiKey(saved);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved.trim().isEmpty
                  ? 'Gemini API key cleared (using offline extractor)'
                  : 'Gemini API key saved for Notee Glance',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final glance = context.watch<GlanceConnectionProvider?>();
    final autoDim = glance?.autoDimIdle ?? true;

    return NoteeCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s4,
            ),
            secondary: Icon(
              LucideIcons.moonStar,
              size: 20,
              color: colors.primaryText,
            ),
            title: Text(
              'Dim screen when idle',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              glance != null && !glance.isConnected
                  ? (autoDim
                      ? 'On (connect device in Notee Glance to apply)'
                      : 'Off (connect device in Notee Glance to apply)')
                  : (autoDim
                      ? 'Dims device display after 15s of inactivity'
                      : 'Keeps device display at full brightness'),
              style: context.textTheme.bodySmall,
            ),
            value: autoDim,
            activeTrackColor: colors.primaryAccent,
            activeThumbColor: colors.onPrimaryAccent,
            onChanged: glance?.setAutoDimIdle,
          ),
          const Divider(),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s16,
              vertical: AppSpacing.s4,
            ),
            leading: Icon(
              LucideIcons.sparkles,
              size: 20,
              color: colors.primaryText,
            ),
            title: Text(
              'AI Summarization Key',
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              _hasKey
                  ? 'Gemini key saved (falls back to offline if unreachable)'
                  : 'Using 100% offline smart extractor',
              style: context.textTheme.bodySmall,
            ),
            trailing: Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: colors.secondaryText,
            ),
            onTap: _editApiKey,
          ),
        ],
      ),
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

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
                color: selected ? colors.primaryAccent : colors.secondarySurface,
                borderRadius: BorderRadius.circular(AppSpacing.s12),
              ),
              child: Icon(
                icon,
                size: 18,
                color:
                    selected ? colors.onPrimaryAccent : colors.primaryText,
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
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: context.textTheme.bodySmall),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? colors.primaryAccent : Colors.transparent,
                border: Border.all(
                  color: selected ? colors.primaryAccent : colors.border,
                  width: 1.8,
                ),
              ),
              child: selected
                  ? Icon(
                      LucideIcons.check,
                      size: 13,
                      color: colors.onPrimaryAccent,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
