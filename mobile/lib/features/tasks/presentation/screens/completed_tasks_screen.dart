import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/notee_empty_state.dart';
import '../../../../core/widgets/notee_loading_skeleton.dart';
import '../providers/task_provider.dart';
import '../widgets/task_card.dart';

class CompletedTasksScreen extends StatefulWidget {
  const CompletedTasksScreen({super.key});

  @override
  State<CompletedTasksScreen> createState() => _CompletedTasksScreenState();
}

class _CompletedTasksScreenState extends State<CompletedTasksScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TaskProvider>().loadCompletedTasks();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        context.read<TaskProvider>().loadCompletedTasks(search: value);
      }
    });
  }

  Future<void> _confirmDelete(String taskId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete completed task?'),
        content: const Text('This task will be permanently removed.'),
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
      await context.read<TaskProvider>().deleteTask(taskId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final provider = context.watch<TaskProvider>();

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          tooltip: 'Back',
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
        ),
        title: const Text('Completed tasks'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenHorizontal,
                AppSpacing.s8,
                AppSpacing.screenHorizontal,
                AppSpacing.s16,
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearch,
                decoration: InputDecoration(
                  hintText: 'Search completed tasks...',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _searchController.clear();
                            provider.loadCompletedTasks(search: '');
                          },
                          icon: const Icon(LucideIcons.x, size: 16),
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: colors.secondaryAccent,
                onRefresh: () => provider.loadCompletedTasks(
                  search: _searchController.text,
                ),
                child: provider.isCompletedLoading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.screenHorizontal,
                        ),
                        child: TaskListSkeleton(),
                      )
                    : provider.completedTasks.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(
                              AppSpacing.screenHorizontal,
                            ),
                            children: const [
                              NoteeEmptyState(
                                icon: LucideIcons.circleCheck,
                                title: 'No completed tasks yet',
                                message:
                                    'Tasks you finish will appear here so you can review or reopen them anytime.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.screenHorizontal,
                              0,
                              AppSpacing.screenHorizontal,
                              AppSpacing.s32,
                            ),
                            itemCount: provider.completedTasks.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.s12),
                            itemBuilder: (context, index) {
                              final task = provider.completedTasks[index];
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TaskCard(
                                    task: task,
                                    showCompletedDate: true,
                                    onTap: () =>
                                        context.push('/tasks/${task.id}'),
                                    onToggleComplete: () =>
                                        provider.toggleTaskCompletion(task),
                                  ),
                                  const SizedBox(height: AppSpacing.s4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () =>
                                            provider.toggleTaskCompletion(task),
                                        icon: const Icon(
                                          LucideIcons.rotateCcw,
                                          size: 14,
                                        ),
                                        label: const Text('Reopen'),
                                      ),
                                      TextButton.icon(
                                        onPressed: () =>
                                            _confirmDelete(task.id),
                                        style: TextButton.styleFrom(
                                          foregroundColor: colors.error,
                                        ),
                                        icon: const Icon(
                                          LucideIcons.trash2,
                                          size: 14,
                                        ),
                                        label: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
