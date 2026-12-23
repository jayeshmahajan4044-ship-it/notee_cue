import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/notee_card.dart';
import '../../../../core/widgets/notee_empty_state.dart';
import '../../../tasks/presentation/providers/task_provider.dart';
import '../../../tasks/presentation/widgets/task_card.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _focusedMonth = DateTime(now.year, now.month, 1);
  }

  void _changeMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final provider = context.watch<TaskProvider>();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final daysInMonth =
        DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekdayOffset = (_focusedMonth.weekday - 1) % 7; // Mon = 0

    // Map day-of-month -> has pending or completed tasks
    final daysWithTasks = <int>{};
    for (final task in provider.allUserTasks) {
      if (task.dueDate == null) continue;
      final local = task.dueDate!.toLocal();
      if (local.year == _focusedMonth.year &&
          local.month == _focusedMonth.month) {
        daysWithTasks.add(local.day);
      }
    }

    final selectedTasks = provider.tasksForDate(_selectedDate);

    return Scaffold(
      backgroundColor: colors.background,
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/tasks/new', extra: _selectedDate),
        backgroundColor: colors.primaryAccent,
        foregroundColor: colors.onPrimaryAccent,
        elevation: 0,
        shape: const CircleBorder(),
        tooltip: 'Add task for selected date',
        child: const Icon(LucideIcons.plus, size: 22),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.secondaryAccent,
          onRefresh: provider.loadDashboard,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  AppSpacing.s20,
                  AppSpacing.screenHorizontal,
                  AppSpacing.s48 + AppSpacing.s32,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Calendar',
                          style: context.textTheme.headlineLarge,
                        ),
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _selectedDate = today;
                              _focusedMonth =
                                  DateTime(today.year, today.month, 1);
                            });
                          },
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.s16,
                            ),
                          ),
                          child: const Text('Today'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s20),
                    NoteeCard(
                      padding: const EdgeInsets.all(AppSpacing.s16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                DateFormat('MMMM yyyy').format(_focusedMonth),
                                style: context.textTheme.titleLarge,
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: () => _changeMonth(-1),
                                tooltip: 'Previous month',
                                icon: const Icon(
                                  LucideIcons.chevronLeft,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                onPressed: () => _changeMonth(1),
                                tooltip: 'Next month',
                                icon: const Icon(
                                  LucideIcons.chevronRight,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          Row(
                            children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                                .map(
                                  (d) => Expanded(
                                    child: Center(
                                      child: Text(
                                        d,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: AppSpacing.s8),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 4,
                              childAspectRatio: 1.0,
                            ),
                            itemCount: firstWeekdayOffset + daysInMonth,
                            itemBuilder: (context, index) {
                              if (index < firstWeekdayOffset) {
                                return const SizedBox.shrink();
                              }
                              final day = index - firstWeekdayOffset + 1;
                              final cellDate = DateTime(
                                _focusedMonth.year,
                                _focusedMonth.month,
                                day,
                              );
                              final isSelected = DateFormatter.isSameCalendarDay(
                                cellDate,
                                _selectedDate,
                              );
                              final isToday = DateFormatter.isSameCalendarDay(
                                cellDate,
                                today,
                              );
                              final hasTasks = daysWithTasks.contains(day);

                              return InkWell(
                                onTap: () =>
                                    setState(() => _selectedDate = cellDate),
                                borderRadius:
                                    BorderRadius.circular(AppRadii.pill),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? colors.primaryAccent
                                        : (isToday
                                            ? (colors.isDark
                                                ? colors.secondarySurface
                                                : colors.softLavender)
                                            : Colors.transparent),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '$day',
                                        style: context.textTheme.bodyMedium
                                            ?.copyWith(
                                          fontWeight: isSelected || isToday
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? colors.onPrimaryAccent
                                              : (isToday
                                                  ? colors.secondaryAccent
                                                  : colors.primaryText),
                                        ),
                                      ),
                                      if (hasTasks)
                                        Container(
                                          margin: const EdgeInsets.only(top: 2),
                                          width: 5,
                                          height: 5,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: isSelected
                                                ? colors.onPrimaryAccent
                                                : colors.secondaryAccent,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            DateFormatter.isSameCalendarDay(_selectedDate, today)
                                ? 'Today · ${DateFormatter.shortDayMonth(_selectedDate)}'
                                : DateFormatter.fullDate(_selectedDate),
                            style: context.textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.s8),
                        Text(
                          '${selectedTasks.length} ${selectedTasks.length == 1 ? 'task' : 'tasks'}',
                          style: context.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    if (selectedTasks.isEmpty)
                      NoteeEmptyState(
                        icon: LucideIcons.calendarDays,
                        title: 'No tasks on this date',
                        message:
                            'Tap below to schedule a task for ${DateFormatter.shortDayMonth(_selectedDate)}.',
                        actionLabel: 'Add task',
                        onAction: () =>
                            context.push('/tasks/new', extra: _selectedDate),
                      )
                    else
                      ...selectedTasks.map(
                        (task) => Padding(
                          padding:
                              const EdgeInsets.only(bottom: AppSpacing.s12),
                          child: TaskCard(
                            task: task,
                            onTap: () => context.push('/tasks/${task.id}'),
                            onToggleComplete: () =>
                                provider.toggleTaskCompletion(task),
                          ),
                        ),
                      ),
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
