import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/notee_button.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../../../core/widgets/notee_logo.dart';
import '../providers/auth_provider.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final auth = context.read<AuthProvider>();

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.s24,
                vertical: AppSpacing.s20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - AppSpacing.s40,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const NoteeBrandHeader(markSize: 34, fontSize: 20),
                            TextButton(
                              onPressed: () async {
                                await auth.completeOnboarding();
                                if (context.mounted) context.go('/login');
                              },
                              child: Text(
                                'Sign in',
                                style: context.textTheme.labelLarge?.copyWith(
                                  color: colors.secondaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s32),
                        Text(
                          'Take charge of\nyour daily tasks.',
                          style: context.textTheme.displayLarge?.copyWith(
                            height: 1.1,
                            letterSpacing: -1.1,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        Text(
                          'A calm, private workspace to plan deadlines, focus on today, and finish what matters.',
                          style: context.textTheme.bodyLarge?.copyWith(
                            color: colors.secondaryText,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s32),
                        const _OnboardingUiPreview(),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s32),
                    Column(
                      children: [
                        NoteePrimaryButton(
                          label: "Let's get started",
                          trailingBadgeIcon: LucideIcons.arrowRight,
                          onPressed: () async {
                            await auth.completeOnboarding();
                            if (context.mounted) context.go('/register');
                          },
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Already have an account? ',
                              style: context.textTheme.bodyMedium?.copyWith(
                                color: colors.secondaryText,
                              ),
                            ),
                            GestureDetector(
                              onTap: () async {
                                await auth.completeOnboarding();
                                if (context.mounted) context.go('/login');
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.s4,
                                  horizontal: AppSpacing.s4,
                                ),
                                child: Text(
                                  'Sign in',
                                  style: context.textTheme.labelLarge?.copyWith(
                                    color: colors.primaryText,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OnboardingUiPreview extends StatelessWidget {
  const _OnboardingUiPreview();

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    return NoteeCard(
      padding: const EdgeInsets.all(AppSpacing.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s12,
                  vertical: AppSpacing.s4,
                ),
                decoration: BoxDecoration(
                  color: colors.primaryAccent,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  'Today',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: colors.onPrimaryAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Text(
                'Personal Schedule',
                style: context.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          const _PreviewTaskRow(
            title: 'Draft weekly reading notes',
            timeLabel: '9:30 AM',
            priorityLabel: 'High',
            isDone: true,
          ),
          const SizedBox(height: AppSpacing.s12),
          const _PreviewTaskRow(
            title: 'Pick up prescription & groceries',
            timeLabel: '5:15 PM',
            priorityLabel: 'Medium',
            isDone: false,
          ),
          const SizedBox(height: AppSpacing.s12),
          const _PreviewTaskRow(
            title: 'Plan weekend hike route',
            timeLabel: '8:00 PM',
            priorityLabel: 'Low',
            isDone: false,
          ),
        ],
      ),
    );
  }
}

class _PreviewTaskRow extends StatelessWidget {
  const _PreviewTaskRow({
    required this.title,
    required this.timeLabel,
    required this.priorityLabel,
    required this.isDone,
  });

  final String title;
  final String timeLabel;
  final String priorityLabel;
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: colors.secondarySurface,
        borderRadius: BorderRadius.circular(AppRadii.input),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isDone ? colors.primaryAccent : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: isDone ? colors.primaryAccent : colors.secondaryText,
                width: 1.6,
              ),
            ),
            child: isDone
                ? Icon(
                    LucideIcons.check,
                    size: 14,
                    color: colors.onPrimaryAccent,
                  )
                : null,
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    decoration: isDone ? TextDecoration.lineThrough : null,
                    color: isDone ? colors.secondaryText : colors.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  timeLabel,
                  style: context.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.s8,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: colors.isDark
                  ? colors.elevatedSurface
                  : colors.softLavender,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Text(
              priorityLabel,
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.isDark
                    ? colors.softLavender
                    : colors.secondaryAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
