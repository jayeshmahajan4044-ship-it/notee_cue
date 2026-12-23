import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../tasks/data/models/task_model.dart';

class OverviewBento extends StatelessWidget {
  const OverviewBento({
    super.key,
    required this.summary,
    required this.onTapAll,
    required this.onTapPending,
    required this.onTapCompleted,
    required this.onTapOverdue,
  });

  final TaskSummary summary;
  final VoidCallback onTapAll;
  final VoidCallback onTapPending;
  final VoidCallback onTapCompleted;
  final VoidCallback onTapOverdue;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    return Column(
      children: [
        _PrimaryOverviewCard(
          count: summary.pending,
          totalCount: summary.total,
          onTapPending: onTapPending,
          onTapAll: onTapAll,
        ),
        const SizedBox(height: AppSpacing.s12),
        Row(
          children: [
            Expanded(
              child: _SecondaryStatCard(
                label: 'Completed',
                count: summary.completed,
                backgroundColor: colors.isDark
                    ? colors.primarySurface
                    : colors.softLavender,
                borderColor: colors.isDark
                    ? colors.border
                    : colors.softLavender,
                countColor: colors.primaryText,
                onTap: onTapCompleted,
              ),
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(
              child: _SecondaryStatCard(
                label: 'Overdue',
                count: summary.overdue,
                backgroundColor: colors.primarySurface,
                borderColor: summary.overdue > 0
                    ? colors.error.withValues(alpha: 0.35)
                    : colors.border,
                countColor:
                    summary.overdue > 0 ? colors.error : colors.primaryText,
                onTap: onTapOverdue,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PrimaryOverviewCard extends StatelessWidget {
  const _PrimaryOverviewCard({
    required this.count,
    required this.totalCount,
    required this.onTapPending,
    required this.onTapAll,
  });

  final int count;
  final int totalCount;
  final VoidCallback onTapPending;
  final VoidCallback onTapAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final isDark = colors.isDark;
    final bg = isDark ? colors.primarySurface : colors.secondaryAccent;
    final fg = isDark ? colors.primaryText : Colors.white;
    final subFg =
        isDark ? colors.secondaryText : Colors.white.withValues(alpha: 0.84);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTapPending,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.s20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: isDark ? Border.all(color: colors.border) : null,
          ),
          child: Stack(
            children: [
              if (!isDark)
                Positioned(
                  right: -24,
                  bottom: -36,
                  child: IgnorePointer(
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          'Pending tasks',
                          style: context.textTheme.titleMedium?.copyWith(
                            color: subFg,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const _LimeArrowBadge(),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        count.toString().padLeft(2, '0'),
                        style: context.textTheme.displayLarge?.copyWith(
                          color: fg,
                          fontSize: 40,
                          height: 1.0,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: onTapAll,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? colors.secondarySurface
                                : Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                          child: Text(
                            'All tasks · $totalCount',
                            style: context.textTheme.labelSmall?.copyWith(
                              color: fg,
                              fontWeight: FontWeight.w600,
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
      ),
    );
  }
}

class _SecondaryStatCard extends StatelessWidget {
  const _SecondaryStatCard({
    required this.label,
    required this.count,
    required this.backgroundColor,
    required this.borderColor,
    required this.countColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color backgroundColor;
  final Color borderColor;
  final Color countColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    count.toString().padLeft(2, '0'),
                    style: context.textTheme.displayMedium?.copyWith(
                      color: countColor,
                      height: 1.05,
                    ),
                  ),
                  const _LimeArrowBadge(size: 30),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Text(
                label,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: colors.secondaryText,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LimeArrowBadge extends StatelessWidget {
  const _LimeArrowBadge({this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.primaryAccent,
        shape: BoxShape.circle,
      ),
      child: Icon(
        LucideIcons.arrowUpRight,
        size: size * 0.48,
        color: colors.onPrimaryAccent,
      ),
    );
  }
}
