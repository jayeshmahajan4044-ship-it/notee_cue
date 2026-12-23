import '../../../../core/network/api_client.dart';
import '../models/task_model.dart';

class TaskRepository {
  TaskRepository(this._api);

  final ApiClient _api;

  Future<TaskPageResult> fetchTasks({
    int page = 1,
    int limit = 50,
    String? search,
    TaskStatusFilter status = TaskStatusFilter.all,
    TaskPriority? priority,
    DateTime? dateFrom,
    DateTime? dateTo,
    String sortBy = 'createdAt',
    String sortOrder = 'desc',
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'limit': limit,
      'status': status.apiValue,
      'sortBy': sortBy,
      'sortOrder': sortOrder,
    };

    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (priority != null) {
      query['priority'] = priority.apiValue;
    }
    if (dateFrom != null) {
      query['dateFrom'] = dateFrom.toUtc().toIso8601String();
    }
    if (dateTo != null) {
      query['dateTo'] = dateTo.toUtc().toIso8601String();
    }

    final res = await _api.get('/tasks', queryParameters: query);
    final data = res['data'] as Map<String, dynamic>;
    final meta = res['meta'] as Map<String, dynamic>? ?? const {};
    final pagination =
        meta['pagination'] as Map<String, dynamic>? ?? const {};
    final summary = TaskSummary.fromJson(
      meta['summary'] as Map<String, dynamic>?,
    );

    final rawList = data['tasks'] as List<dynamic>? ?? const [];
    final tasks = rawList
        .map((item) => TaskModel.fromJson(item as Map<String, dynamic>))
        .toList();

    return TaskPageResult(
      tasks: tasks,
      summary: summary,
      page: (pagination['page'] as num?)?.toInt() ?? page,
      totalPages: (pagination['totalPages'] as num?)?.toInt() ?? 1,
      totalItems: (pagination['totalItems'] as num?)?.toInt() ?? tasks.length,
      hasNextPage: pagination['hasNextPage'] == true,
    );
  }

  Future<TaskModel> getTaskById(String taskId) async {
    final res = await _api.get('/tasks/$taskId');
    final data = res['data'] as Map<String, dynamic>;
    return TaskModel.fromJson(data['task'] as Map<String, dynamic>);
  }

  Future<TaskModel> createTask({
    required String title,
    String description = '',
    TaskPriority priority = TaskPriority.medium,
    DateTime? dueDate,
  }) async {
    final res = await _api.post('/tasks', data: {
      'title': title.trim(),
      'description': description.trim(),
      'priority': priority.apiValue,
      'dueDate': dueDate?.toUtc().toIso8601String(),
    });
    final data = res['data'] as Map<String, dynamic>;
    return TaskModel.fromJson(data['task'] as Map<String, dynamic>);
  }

  Future<TaskModel> updateTask(
    String taskId, {
    String? title,
    String? description,
    TaskPriority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) async {
    final body = <String, dynamic>{};
    if (title != null) body['title'] = title.trim();
    if (description != null) body['description'] = description.trim();
    if (priority != null) body['priority'] = priority.apiValue;
    if (clearDueDate) {
      body['dueDate'] = null;
    } else if (dueDate != null) {
      body['dueDate'] = dueDate.toUtc().toIso8601String();
    }

    final res = await _api.patch('/tasks/$taskId', data: body);
    final data = res['data'] as Map<String, dynamic>;
    return TaskModel.fromJson(data['task'] as Map<String, dynamic>);
  }

  Future<TaskModel> completeTask(String taskId) async {
    final res = await _api.patch('/tasks/$taskId/complete');
    final data = res['data'] as Map<String, dynamic>;
    return TaskModel.fromJson(data['task'] as Map<String, dynamic>);
  }

  Future<TaskModel> reopenTask(String taskId) async {
    final res = await _api.patch('/tasks/$taskId/reopen');
    final data = res['data'] as Map<String, dynamic>;
    return TaskModel.fromJson(data['task'] as Map<String, dynamic>);
  }

  Future<void> deleteTask(String taskId) async {
    await _api.delete('/tasks/$taskId');
  }
}
