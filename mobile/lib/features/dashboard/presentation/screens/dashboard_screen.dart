import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/notee_button.dart';
import '../../../../core/widgets/notee_empty_state.dart';
import '../../../../core/widgets/notee_loading_skeleton.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../glance/presentation/providers/glance_connection_provider.dart';
import '../../../glance/presentation/widgets/cue_deck_modal.dart';
import '../../../glance/presentation/widgets/glance_sync_modal.dart';
import '../../../tasks/data/models/task_model.dart';
import '../../../tasks/presentation/providers/task_provider.dart';
import '../../../tasks/presentation/widgets/task_card.dart';
import '../widgets/date_strip.dart';
import '../widgets/overview_bento.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TaskProvider>().loadDashboard();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final auth = context.watch<AuthProvider>();
    final taskProvider = context.watch<TaskProvider>();
    final glance = context.watch<GlanceConnectionProvider>();
    final user = auth.user;

    final now = DateTime.now();
    final greeting = DateFormatter.greetingForHour(now.hour);
    final selectedDayTasks = taskProvider.tasksForDate(_selectedDate);
    final upcoming = taskProvider.upcomingTasks
        .where(
          (t) =>
              t.dueDate != null &&
              !DateFormatter.isSameCalendarDay(t.dueDate!, _selectedDate),
        )
        .take(3)
        .toList();

    final isTodaySelected = DateFormatter.isSameCalendarDay(_selectedDate, now);
    final selectedHeading = isTodaySelected
        ? "Today's tasks"
        : 'Tasks for ${DateFormatter.shortDayMonth(_selectedDate)}';

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.secondaryAccent,
          onRefresh: taskProvider.loadDashboard,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  AppSpacing.s20,
                  AppSpacing.screenHorizontal,
                  AppSpacing.s32,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Header
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$greeting,\n${user?.firstName ?? 'there'}',
                                style: context.textTheme.headlineLarge?.copyWith(
                                  height: 1.15,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.s4),
                              Text(
                                DateFormatter.headerDate(now),
                                style: context.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => context.go('/profile'),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                          child: Semantics(
                            button: true,
                            label: 'Open profile',
                            child: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: colors.isDark
                                    ? colors.secondarySurface
                                    : colors.softLavender,
                                shape: BoxShape.circle,
                                border: Border.all(color: colors.border),
                              ),
                              child: Center(
                                child: Text(
                                  user?.initials ?? 'N',
                                  style: context.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colors.isDark
                                        ? colors.primaryText
                                        : colors.secondaryAccent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s24),

                    // Quick Action CTA
                    NoteePrimaryButton(
                      label: 'Create new task',
                      leadingIcon: LucideIcons.plus,
                      onPressed: () => context.push('/tasks/new'),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    Row(
                      children: [
                        Expanded(
                          child: NoteePrimaryButton(
                            label: glance.isConnected
                                ? 'Notee Glance • Live'
                                : 'Notee Glance',
                            leadingIcon: LucideIcons.cpu,
                            backgroundColor: colors.secondarySurface,
                            foregroundColor: colors.primaryText,
                            height: 46,
                            onPressed: () {
                              showGlanceSyncModal(
                                context,
                                allTasks: taskProvider.allUserTasks,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: NoteePrimaryButton(
                            label: 'Cue Deck',
                            leadingIcon: LucideIcons.layers,
                            backgroundColor: colors.secondarySurface,
                            foregroundColor: colors.primaryText,
                            height: 46,
                            onPressed: () => showCueDeckModal(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s24),

                    // Empty dashboard state when user has zero tasks
                    if (!taskProvider.isDashboardLoading &&
                        taskProvider.summary.total == 0) ...[
                      NoteeEmptyState(
                        icon: LucideIcons.sparkles,
                        title: 'Your workspace is clear',
                        message:
                            'Add your first personal task to organize deadlines and track what is due today.',
                        actionLabel: 'Create first task',
                        onAction: () => context.push('/tasks/new'),
                      ),
                    ] else ...[
                      // Task Overview
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Tasks overview',
                              style: context.textTheme.titleLarge,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s8),
                          TextButton(
                            onPressed: () {
                              taskProvider.setFilters(
                                status: TaskStatusFilter.all,
                              );
                              context.go('/tasks');
                            },
                            child: const Text('See all'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s12),
                      if (taskProvider.isDashboardLoading &&
                          taskProvider.allUserTasks.isEmpty)
                        const TaskListSkeleton(itemCount: 2)
                      else
                        OverviewBento(
                          summary: taskProvider.summary,
                          onTapAll: () {
                            taskProvider.setFilters(
                              status: TaskStatusFilter.all,
                            );
                            context.go('/tasks');
                          },
                          onTapPending: () {
                            taskProvider.setFilters(
                              status: TaskStatusFilter.pending,
                            );
                            context.go('/tasks');
                          },
                          onTapCompleted: () => context.push('/tasks/completed'),
                          onTapOverdue: () {
                            taskProvider.setFilters(
                              status: TaskStatusFilter.overdue,
                            );
                            context.go('/tasks');
                          },
                        ),
                      const SizedBox(height: AppSpacing.s24),

                      // Horizontal Date Strip
                      HorizontalDateStrip(
                        selectedDate: _selectedDate,
                        onSelectDate: (date) =>
                            setState(() => _selectedDate = date),
                      ),
                      const SizedBox(height: AppSpacing.s24),

                      // Selected day tasks
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              selectedHeading,
                              style: context.textTheme.titleLarge,
                            ),
                          ),
                          if (selectedDayTasks.isNotEmpty) ...[
                            const SizedBox(width: AppSpacing.s8),
                            Text(
                              '${selectedDayTasks.length} ${selectedDayTasks.length == 1 ? 'task' : 'tasks'}',
                              style: context.textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s12),
                      if (taskProvider.isDashboardLoading &&
                          taskProvider.allUserTasks.isEmpty)
                        const TaskListSkeleton(itemCount: 3)
                      else if (selectedDayTasks.isEmpty)
                        NoteeEmptyState(
                          icon: LucideIcons.calendarCheck,
                          title: isTodaySelected
                              ? 'Nothing due today'
                              : 'No tasks scheduled',
                          message:
                              'No deadlines set for ${DateFormatter.shortDayMonth(_selectedDate)}.',
                          actionLabel: 'Add task for this day',
                          onAction: () => context.push(
                            '/tasks/new',
                            extra: _selectedDate,
                          ),
                        )
                      else
                        ...selectedDayTasks.map(
                          (task) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.s12,
                            ),
                            child: TaskCard(
                              task: task,
                              onTap: () => context.push('/tasks/${task.id}'),
                              onToggleComplete: () =>
                                  taskProvider.toggleTaskCompletion(task),
                            ),
                          ),
                        ),

                      // Upcoming tasks
                      if (upcoming.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Upcoming',
                                style: context.textTheme.titleLarge,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.s8),
                            TextButton(
                              onPressed: () {
                                taskProvider.setFilters(
                                  status: TaskStatusFilter.upcoming,
                                );
                                context.go('/tasks');
                              },
                              child: const Text('See all'),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        ...upcoming.map(
                          (task) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.s12,
                            ),
                            child: TaskCard(
                              task: task,
                              onTap: () => context.push('/tasks/${task.id}'),
                              onToggleComplete: () =>
                                  taskProvider.toggleTaskCompletion(task),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
