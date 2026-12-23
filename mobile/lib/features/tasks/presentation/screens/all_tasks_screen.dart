import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/notee_empty_state.dart';
import '../../../../core/widgets/notee_loading_skeleton.dart';
import '../../data/models/task_model.dart';
import '../providers/task_provider.dart';
import '../widgets/task_card.dart';

class AllTasksScreen extends StatefulWidget {
  const AllTasksScreen({super.key, this.initialStatus});

  final TaskStatusFilter? initialStatus;

  @override
  State<AllTasksScreen> createState() => _AllTasksScreenState();
}

class _AllTasksScreenState extends State<AllTasksScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<TaskProvider>();
      _searchController.text = provider.searchQuery;
      if (widget.initialStatus != null) {
        provider.setFilters(status: widget.initialStatus);
      } else {
        provider.loadFilteredTasks();
      }
    });
  }

  @override
  void didUpdateWidget(covariant AllTasksScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStatus != null &&
        widget.initialStatus != oldWidget.initialStatus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<TaskProvider>().setFilters(status: widget.initialStatus);
        }
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        context.read<TaskProvider>().setFilters(search: value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final provider = context.watch<TaskProvider>();

    final filterTabs = [
      (TaskStatusFilter.all, 'All', provider.summary.total),
      (TaskStatusFilter.pending, 'Pending', provider.summary.pending),
      (TaskStatusFilter.completed, 'Completed', provider.summary.completed),
      (TaskStatusFilter.overdue, 'Overdue', provider.summary.overdue),
    ];

    return Scaffold(
      backgroundColor: colors.background,
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/tasks/new'),
        backgroundColor: colors.primaryAccent,
        foregroundColor: colors.onPrimaryAccent,
        elevation: 0,
        shape: const CircleBorder(),
        tooltip: 'Create new task',
        child: const Icon(LucideIcons.plus, size: 22),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.secondaryAccent,
          onRefresh: provider.loadFilteredTasks,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  AppSpacing.s20,
                  AppSpacing.screenHorizontal,
                  AppSpacing.s12,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'All tasks',
                              style: context.textTheme.headlineLarge,
                            ),
                          ),
                          IconButton(
                            onPressed: () => context.push('/tasks/completed'),
                            tooltip: 'Completed archive',
                            style: IconButton.styleFrom(
                              backgroundColor: colors.primarySurface,
                              side: BorderSide(color: colors.border),
                            ),
                            icon: Icon(
                              LucideIcons.circleCheck,
                              size: 18,
                              color: colors.primaryText,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s8),
                          _SortMenuButton(
                            sortBy: provider.sortBy,
                            sortOrder: provider.sortOrder,
                            onSelected: (sortBy, sortOrder) {
                              provider.setFilters(
                                sortBy: sortBy,
                                sortOrder: sortOrder,
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      TextField(
                        controller: _searchController,
                        onChanged: _onSearchChanged,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search tasks by title or notes...',
                          prefixIcon: const Icon(LucideIcons.search, size: 18),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    provider.setFilters(search: '');
                                  },
                                  tooltip: 'Clear search',
                                  icon: const Icon(LucideIcons.x, size: 16),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s16),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: filterTabs.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: AppSpacing.s8),
                          itemBuilder: (context, index) {
                            final (status, label, count) = filterTabs[index];
                            final selected = provider.statusFilter == status;
                            return _FilterPill(
                              label: '$label ($count)',
                              selected: selected,
                              useLime: true,
                              onTap: () => provider.setFilters(status: status),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s12),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 34,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final p in TaskPriority.values) ...[
                                    _FilterPill(
                                      label: p.label,
                                      selected: provider.priorityFilter == p,
                                      useLime: false,
                                      onTap: () {
                                        if (provider.priorityFilter == p) {
                                          provider.setFilters(
                                            clearPriority: true,
                                          );
                                        } else {
                                          provider.setFilters(priority: p);
                                        }
                                      },
                                    ),
                                    const SizedBox(width: AppSpacing.s8),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (provider.hasActiveFilters)
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                provider.clearFilters();
                              },
                              child: const Text('Clear filters'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  AppSpacing.s8,
                  AppSpacing.screenHorizontal,
                  AppSpacing.s48 + AppSpacing.s32,
                ),
                sliver: provider.isListLoading
                    ? const SliverToBoxAdapter(
                        child: TaskListSkeleton(itemCount: 5),
                      )
                    : provider.filteredTasks.isEmpty
                        ? SliverToBoxAdapter(
                            child: NoteeEmptyState(
                              icon: LucideIcons.listChecks,
                              title: provider.hasActiveFilters
                                  ? 'No matching tasks'
                                  : 'No tasks yet',
                              message: provider.hasActiveFilters
                                  ? 'Try adjusting your search or clearing the active filters.'
                                  : 'Create your first task to start organizing your day.',
                              actionLabel: provider.hasActiveFilters
                                  ? 'Clear filters'
                                  : 'Create task',
                              onAction: () {
                                if (provider.hasActiveFilters) {
                                  _searchController.clear();
                                  provider.clearFilters();
                                } else {
                                  context.push('/tasks/new');
                                }
                              },
                            ),
                          )
                        : SliverList.separated(
                            itemCount: provider.filteredTasks.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.s12),
                            itemBuilder: (context, index) {
                              final task = provider.filteredTasks[index];
                              return TaskCard(
                                task: task,
                                onTap: () => context.push('/tasks/${task.id}'),
                                onToggleComplete: () =>
                                    provider.toggleTaskCompletion(task),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.useLime,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool useLime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final bg = selected
        ? (useLime
            ? colors.primaryAccent
            : (colors.isDark ? colors.softLavender : colors.secondaryAccent))
        : colors.primarySurface;
    final fg = selected
        ? (useLime
            ? colors.onPrimaryAccent
            : (colors.isDark ? colors.onSoftLavender : Colors.white))
        : colors.secondaryText;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s8,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected ? bg : colors.border,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: context.textTheme.labelLarge?.copyWith(
              fontSize: 13,
              color: fg,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _SortMenuButton extends StatelessWidget {
  const _SortMenuButton({
    required this.sortBy,
    required this.sortOrder,
    required this.onSelected,
  });

  final String sortBy;
  final String sortOrder;
  final void Function(String sortBy, String sortOrder) onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    return PopupMenuButton<(String, String)>(
      tooltip: 'Sort tasks',
      color: colors.elevatedSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.cardCompact),
        side: BorderSide(color: colors.border),
      ),
      onSelected: (pair) => onSelected(pair.$1, pair.$2),
      itemBuilder: (context) => [
        _buildItem(context, 'createdAt', 'desc', 'Newest first'),
        _buildItem(context, 'dueDate', 'asc', 'Due date (soonest)'),
        _buildItem(context, 'priority', 'desc', 'Highest priority'),
        _buildItem(context, 'priority', 'asc', 'Lowest priority'),
      ],
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.primarySurface,
          shape: BoxShape.circle,
          border: Border.all(color: colors.border),
        ),
        child: Icon(
          LucideIcons.arrowUpDown,
          size: 18,
          color: colors.primaryText,
        ),
      ),
    );
  }

  PopupMenuItem<(String, String)> _buildItem(
    BuildContext context,
    String field,
    String order,
    String label,
  ) {
    final active = sortBy == field && sortOrder == order;
    final colors = context.noteeColors;
    return PopupMenuItem<(String, String)>(
      value: (field, order),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (active)
            Icon(LucideIcons.check, size: 16, color: colors.secondaryAccent),
        ],
      ),
    );
  }
}
