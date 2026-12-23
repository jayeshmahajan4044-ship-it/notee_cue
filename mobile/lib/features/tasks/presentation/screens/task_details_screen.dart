import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/notee_button.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../../glance/presentation/widgets/glance_sync_modal.dart';
import '../../data/models/task_model.dart';
import '../providers/task_provider.dart';
import '../widgets/priority_badge.dart';

class TaskDetailsScreen extends StatefulWidget {
  const TaskDetailsScreen({super.key, required this.taskId});

  final String taskId;

  @override
  State<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends State<TaskDetailsScreen> {
  TaskModel? _task;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final provider = context.read<TaskProvider>();
    final fresh = await provider.fetchSingleTask(widget.taskId);
    if (!mounted) return;
    setState(() {
      _task = fresh ??
          provider.allUserTasks.where((t) => t.id == widget.taskId).firstOrNull;
      _loading = false;
    });
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: const Text(
          'This task will be permanently removed from your account. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: context.noteeColors.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final ok = await context.read<TaskProvider>().deleteTask(widget.taskId);
      if (ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Task deleted')),
        );
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final provider = context.watch<TaskProvider>();
    final task = provider.allUserTasks
            .where((t) => t.id == widget.taskId)
            .firstOrNull ??
        _task;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          tooltip: 'Back',
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
        ),
        title: const Text('Task details'),
        actions: [
          if (task != null) ...[
            IconButton(
              onPressed: () async {
                final edited =
                    await context.push<bool>('/tasks/${task.id}/edit');
                if (edited == true) _load();
              },
              tooltip: 'Edit task',
              icon: const Icon(LucideIcons.pencil, size: 18),
            ),
            IconButton(
              onPressed: _confirmDelete,
              tooltip: 'Delete task',
              icon: Icon(LucideIcons.trash2, size: 18, color: colors.error),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: _loading && task == null
            ? const Center(child: CircularProgressIndicator())
            : task == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.s24),
                      child: Text(
                        'Task could not be found.',
                        style: context.textTheme.bodyLarge?.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenHorizontal,
                      AppSpacing.s12,
                      AppSpacing.screenHorizontal,
                      AppSpacing.s32,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _StatusChip(task: task),
                            const SizedBox(width: AppSpacing.s8),
                            PriorityBadge(priority: task.priority),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s20),
                        Text(
                          task.title,
                          style: context.textTheme.headlineLarge?.copyWith(
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                            color: task.isCompleted
                                ? colors.secondaryText
                                : colors.primaryText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s20),
                        NoteeCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Description',
                                style: context.textTheme.labelLarge?.copyWith(
                                  color: colors.secondaryText,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s8),
                              Text(
                                task.description.trim().isEmpty
                                    ? 'No notes added to this task.'
                                    : task.description,
                                style: context.textTheme.bodyLarge?.copyWith(
                                  color: task.description.trim().isEmpty
                                      ? colors.secondaryText
                                      : colors.primaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        NoteeCard(
                          child: Column(
                            children: [
                              _DetailMetaRow(
                                icon: LucideIcons.calendar,
                                label: 'Due date',
                                value: task.dueDate != null
                                    ? DateFormatter.fullDate(
                                        task.dueDate!.toLocal(),
                                      )
                                    : 'Not set',
                                valueColor:
                                    task.isOverdue ? colors.error : null,
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: AppSpacing.s12,
                                ),
                                child: Divider(),
                              ),
                              _DetailMetaRow(
                                icon: LucideIcons.clock,
                                label: 'Due time',
                                value: task.dueDate != null &&
                                        (task.dueDate!.toLocal().hour != 23 ||
                                            task.dueDate!.toLocal().minute !=
                                                59)
                                    ? DateFormatter.timeOnly(task.dueDate!)
                                    : 'All day',
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: AppSpacing.s12,
                                ),
                                child: Divider(),
                              ),
                              _DetailMetaRow(
                                icon: LucideIcons.calendarPlus,
                                label: 'Created',
                                value: DateFormatter.fullDateTime(
                                  task.createdAt,
                                ),
                              ),
                              if (task.isCompleted &&
                                  task.completedAt != null) ...[
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: AppSpacing.s12,
                                  ),
                                  child: Divider(),
                                ),
                                _DetailMetaRow(
                                  icon: LucideIcons.circleCheck,
                                  label: 'Completed',
                                  value: DateFormatter.fullDateTime(
                                    task.completedAt!,
                                  ),
                                  valueColor: colors.success,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s24),
                        NoteePrimaryButton(
                          label: 'Send to Notee Glance',
                          leadingIcon: LucideIcons.cpu,
                          backgroundColor: colors.secondarySurface,
                          foregroundColor: colors.primaryText,
                          onPressed: () =>
                              showGlanceSyncModal(context, task: task),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        NoteePrimaryButton(
                          label: task.isCompleted
                              ? 'Reopen task'
                              : 'Mark as completed',
                          leadingIcon: task.isCompleted
                              ? LucideIcons.rotateCcw
                              : LucideIcons.check,
                          backgroundColor: task.isCompleted
                              ? colors.secondarySurface
                              : colors.primaryAccent,
                          foregroundColor: task.isCompleted
                              ? colors.primaryText
                              : colors.onPrimaryAccent,
                          onPressed: () async {
                            final updated =
                                await provider.toggleTaskCompletion(task);
                            if (updated != null && mounted) {
                              setState(() => _task = updated);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.task});

  final TaskModel task;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final (label, bg, fg) = task.isCompleted
        ? (
            'Completed',
            colors.success.withValues(alpha: 0.14),
            colors.success,
          )
        : task.isOverdue
            ? (
                'Overdue',
                colors.error.withValues(alpha: 0.14),
                colors.error,
              )
            : (
                'Pending',
                colors.primaryAccent.withValues(alpha: 0.25),
                colors.primaryText,
              );

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        label,
        style: context.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _DetailMetaRow extends StatelessWidget {
  const _DetailMetaRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.secondaryText),
        const SizedBox(width: AppSpacing.s12),
        Text(
          label,
          style: context.textTheme.bodyMedium?.copyWith(
            color: colors.secondaryText,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: context.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor ?? colors.primaryText,
            ),
          ),
        ),
      ],
    );
  }
}
