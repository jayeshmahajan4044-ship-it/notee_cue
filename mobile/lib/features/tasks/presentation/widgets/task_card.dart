import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../../glance/presentation/widgets/glance_sync_modal.dart';
import '../../data/models/task_model.dart';
import 'priority_badge.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    required this.onToggleComplete,
    this.showCompletedDate = false,
  });

  final TaskModel task;
  final VoidCallback onTap;
  final VoidCallback onToggleComplete;
  final bool showCompletedDate;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final overdue = task.isOverdue;

    return NoteeCard(
      onTap: onTap,
      radius: AppRadii.cardCompact,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s16,
        vertical: AppSpacing.s16,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CompletionToggleButton(
            isCompleted: task.isCompleted,
            onTap: onToggleComplete,
            taskTitle: task.title,
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        style: (context.textTheme.titleMedium ??
                                const TextStyle())
                            .copyWith(
                          fontWeight: FontWeight.w600,
                          color: task.isCompleted
                              ? colors.secondaryText
                              : colors.primaryText,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                        child: Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    PriorityBadge(priority: task.priority, compact: true),
                  ],
                ),
                if (task.description.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    task.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: AppSpacing.s12),
                Row(
                  children: [
                    Icon(
                      showCompletedDate
                          ? LucideIcons.circleCheck
                          : LucideIcons.clock,
                      size: 14,
                      color: overdue
                          ? colors.error
                          : (showCompletedDate
                              ? colors.success
                              : colors.secondaryText),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        showCompletedDate && task.completedAt != null
                            ? 'Completed ${DateFormatter.fullDate(task.completedAt!.toLocal())}'
                            : DateFormatter.dueLabel(
                                task.dueDate,
                                isCompleted: task.isCompleted,
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: overdue
                              ? colors.error
                              : (showCompletedDate
                                  ? colors.success
                                  : colors.secondaryText),
                          fontWeight:
                              overdue ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    _GlanceChipButton(
                      onTap: () => showGlanceSyncModal(context, task: task),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlanceChipButton extends StatelessWidget {
  const _GlanceChipButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    return Semantics(
      button: true,
      label: 'Send to Notee Glance',
      child: Material(
        color: colors.secondarySurface,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  LucideIcons.cpu,
                  size: 12,
                  color: colors.primaryText,
                ),
                const SizedBox(width: 4),
                Text(
                  'Glance',
                  style: context.textTheme.labelSmall?.copyWith(
                    color: colors.primaryText,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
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

class _CompletionToggleButton extends StatelessWidget {
  const _CompletionToggleButton({
    required this.isCompleted,
    required this.onTap,
    required this.taskTitle,
  });

  final bool isCompleted;
  final VoidCallback onTap;
  final String taskTitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    return Semantics(
      button: true,
      checked: isCompleted,
      label: isCompleted
          ? 'Reopen $taskTitle'
          : 'Mark $taskTitle as completed',
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isCompleted ? colors.primaryAccent : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: isCompleted ? colors.primaryAccent : colors.secondaryText,
                width: 1.7,
              ),
            ),
            child: AnimatedScale(
              scale: isCompleted ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              child: Icon(
                LucideIcons.check,
                size: 14,
                color: colors.onPrimaryAccent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
