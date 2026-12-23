import 'package:flutter/foundation.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../data/models/task_model.dart';
import '../../data/repositories/task_repository.dart';

class TaskProvider extends ChangeNotifier {
  TaskProvider(this._repository);

  final TaskRepository _repository;
  void Function(List<TaskModel> tasks)? onTasksChanged;

  List<TaskModel> _allUserTasks = const [];
  List<TaskModel> _filteredTasks = const [];
  List<TaskModel> _completedTasks = const [];
  TaskSummary _summary = const TaskSummary();

  bool _isDashboardLoading = false;
  bool _isListLoading = false;
  bool _isCompletedLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  // Filters for All Tasks screen
  TaskStatusFilter _statusFilter = TaskStatusFilter.all;
  TaskPriority? _priorityFilter;
  String _searchQuery = '';
  String _sortBy = 'createdAt';
  String _sortOrder = 'desc';

  List<TaskModel> get allUserTasks => _allUserTasks;
  List<TaskModel> get filteredTasks => _filteredTasks;
  List<TaskModel> get completedTasks => _completedTasks;
  TaskSummary get summary => _summary;

  bool get isDashboardLoading => _isDashboardLoading;
  bool get isListLoading => _isListLoading;
  bool get isCompletedLoading => _isCompletedLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  TaskStatusFilter get statusFilter => _statusFilter;
  TaskPriority? get priorityFilter => _priorityFilter;
  String get searchQuery => _searchQuery;
  String get sortBy => _sortBy;
  String get sortOrder => _sortOrder;

  bool get hasActiveFilters =>
      _statusFilter != TaskStatusFilter.all ||
      _priorityFilter != null ||
      _searchQuery.trim().isNotEmpty;

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  void resetState() {
    _allUserTasks = const [];
    _filteredTasks = const [];
    _completedTasks = const [];
    _summary = const TaskSummary();
    _statusFilter = TaskStatusFilter.all;
    _priorityFilter = null;
    _searchQuery = '';
    _sortBy = 'createdAt';
    _sortOrder = 'desc';
    _errorMessage = null;
    onTasksChanged?.call(_allUserTasks);
    notifyListeners();
  }

  List<TaskModel> tasksForDate(DateTime date) {
    return _allUserTasks
        .where(
          (t) =>
              t.dueDate != null &&
              DateFormatter.isSameCalendarDay(t.dueDate!, date),
        )
        .toList()
      ..sort((a, b) {
        if (a.isCompleted != b.isCompleted) {
          return a.isCompleted ? 1 : -1;
        }
        return (a.dueDate ?? a.createdAt).compareTo(b.dueDate ?? b.createdAt);
      });
  }

  List<TaskModel> get upcomingTasks {
    final now = DateTime.now();
    return _allUserTasks
        .where((t) => !t.isCompleted && t.dueDate != null && !t.dueDate!.isBefore(now))
        .toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  Future<void> loadDashboard() async {
    _isDashboardLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.fetchTasks(
        limit: 100,
        sortBy: 'dueDate',
        sortOrder: 'asc',
      );
      _allUserTasks = result.tasks;
      _summary = result.summary;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Could not load your tasks.';
    } finally {
      _isDashboardLoading = false;
      onTasksChanged?.call(_allUserTasks);
      notifyListeners();
    }
  }

  Future<void> loadFilteredTasks() async {
    _isListLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.fetchTasks(
        limit: 100,
        status: _statusFilter,
        priority: _priorityFilter,
        search: _searchQuery,
        sortBy: _sortBy,
        sortOrder: _sortOrder,
      );
      _filteredTasks = result.tasks;
      _summary = result.summary;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Could not load tasks.';
    } finally {
      _isListLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadCompletedTasks({String? search}) async {
    _isCompletedLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _repository.fetchTasks(
        limit: 100,
        status: TaskStatusFilter.completed,
        search: search,
        sortBy: 'completedAt',
        sortOrder: 'desc',
      );
      _completedTasks = result.tasks;
      _summary = result.summary;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Could not load completed tasks.';
    } finally {
      _isCompletedLoading = false;
      notifyListeners();
    }
  }

  void setFilters({
    TaskStatusFilter? status,
    TaskPriority? priority,
    bool clearPriority = false,
    String? search,
    String? sortBy,
    String? sortOrder,
  }) {
    if (status != null) _statusFilter = status;
    if (clearPriority) {
      _priorityFilter = null;
    } else if (priority != null) {
      _priorityFilter = priority;
    }
    if (search != null) _searchQuery = search;
    if (sortBy != null) _sortBy = sortBy;
    if (sortOrder != null) _sortOrder = sortOrder;
    loadFilteredTasks();
  }

  void clearFilters() {
    _statusFilter = TaskStatusFilter.all;
    _priorityFilter = null;
    _searchQuery = '';
    _sortBy = 'createdAt';
    _sortOrder = 'desc';
    loadFilteredTasks();
  }

  Future<TaskModel?> fetchSingleTask(String id) async {
    try {
      final task = await _repository.getTaskById(id);
      _replaceTaskInLists(task);
      notifyListeners();
      return task;
    } on AppException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<TaskModel?> createTask({
    required String title,
    String description = '',
    TaskPriority priority = TaskPriority.medium,
    DateTime? dueDate,
  }) async {
    if (_isSubmitting) return null;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _repository.createTask(
        title: title,
        description: description,
        priority: priority,
        dueDate: dueDate,
      );
      await Future.wait([loadDashboard(), loadFilteredTasks()]);
      return created;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Could not create task.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<TaskModel?> updateTask(
    String taskId, {
    String? title,
    String? description,
    TaskPriority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) async {
    if (_isSubmitting) return null;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _repository.updateTask(
        taskId,
        title: title,
        description: description,
        priority: priority,
        dueDate: dueDate,
        clearDueDate: clearDueDate,
      );
      _replaceTaskInLists(updated);
      await loadDashboard();
      return updated;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Could not update task.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<TaskModel?> toggleTaskCompletion(TaskModel task) async {
    _errorMessage = null;
    try {
      final updated = task.isCompleted
          ? await _repository.reopenTask(task.id)
          : await _repository.completeTask(task.id);
      _replaceTaskInLists(updated);
      await Future.wait([
        loadDashboard(),
        loadFilteredTasks(),
        if (_completedTasks.isNotEmpty) loadCompletedTasks(),
      ]);
      return updated;
    } on AppException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<bool> deleteTask(String taskId) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.deleteTask(taskId);
      _allUserTasks = _allUserTasks.where((t) => t.id != taskId).toList();
      _filteredTasks = _filteredTasks.where((t) => t.id != taskId).toList();
      _completedTasks = _completedTasks.where((t) => t.id != taskId).toList();
      await loadDashboard();
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not delete task.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void _replaceTaskInLists(TaskModel updated) {
    _allUserTasks = _allUserTasks
        .map((t) => t.id == updated.id ? updated : t)
        .toList();
    _filteredTasks = _filteredTasks
        .map((t) => t.id == updated.id ? updated : t)
        .toList();
    _completedTasks = _completedTasks
        .map((t) => t.id == updated.id ? updated : t)
        .toList();
  }
}
