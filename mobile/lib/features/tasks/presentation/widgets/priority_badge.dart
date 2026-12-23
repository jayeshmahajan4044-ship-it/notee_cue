import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../data/models/task_model.dart';

class PriorityBadge extends StatelessWidget {
  const PriorityBadge({
    super.key,
    required this.priority,
    this.compact = false,
  });

  final TaskPriority priority;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    final (bg, fg) = switch (priority) {
      TaskPriority.high => (
          colors.isDark ? colors.softLavender : colors.softLavender,
          colors.isDark ? colors.onSoftLavender : colors.secondaryAccent,
        ),
      TaskPriority.medium => (
          colors.secondarySurface,
          colors.primaryText,
        ),
      TaskPriority.low => (
          colors.isDark ? colors.elevatedSurface : colors.secondarySurface,
          colors.secondaryText,
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.s8 : AppSpacing.s12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        '${priority.label} Priority',
        style: context.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: compact ? 11 : 12,
        ),
      ),
    );
  }
}
