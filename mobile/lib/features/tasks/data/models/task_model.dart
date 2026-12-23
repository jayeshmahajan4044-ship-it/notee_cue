enum TaskPriority {
  low('low', 'Low'),
  medium('medium', 'Medium'),
  high('high', 'High');

  const TaskPriority(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static TaskPriority fromApi(String? value) {
    return TaskPriority.values.firstWhere(
      (p) => p.apiValue == value?.toLowerCase(),
      orElse: () => TaskPriority.medium,
    );
  }
}

enum TaskStatusFilter {
  all('all', 'All'),
  pending('pending', 'Pending'),
  completed('completed', 'Completed'),
  overdue('overdue', 'Overdue'),
  upcoming('upcoming', 'Upcoming');

  const TaskStatusFilter(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class TaskModel {
  const TaskModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.description,
    required this.priority,
    required this.dueDate,
    required this.isCompleted,
    required this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String description;
  final TaskPriority priority;
  final DateTime? dueDate;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isOverdue =>
      !isCompleted && dueDate != null && dueDate!.isBefore(DateTime.now());

  bool get isUpcoming =>
      !isCompleted && dueDate != null && !dueDate!.isBefore(DateTime.now());

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    return TaskModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      priority: TaskPriority.fromApi(json['priority']?.toString()),
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'].toString())
          : null,
      isCompleted: json['isCompleted'] == true,
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'].toString())
          : null,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class TaskSummary {
  const TaskSummary({
    this.total = 0,
    this.pending = 0,
    this.completed = 0,
    this.overdue = 0,
    this.upcoming = 0,
  });

  final int total;
  final int pending;
  final int completed;
  final int overdue;
  final int upcoming;

  factory TaskSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const TaskSummary();
    return TaskSummary(
      total: (json['total'] as num?)?.toInt() ?? 0,
      pending: (json['pending'] as num?)?.toInt() ?? 0,
      completed: (json['completed'] as num?)?.toInt() ?? 0,
      overdue: (json['overdue'] as num?)?.toInt() ?? 0,
      upcoming: (json['upcoming'] as num?)?.toInt() ?? 0,
    );
  }
}

class TaskPageResult {
  const TaskPageResult({
    required this.tasks,
    required this.summary,
    required this.page,
    required this.totalPages,
    required this.totalItems,
    required this.hasNextPage,
  });

  final List<TaskModel> tasks;
  final TaskSummary summary;
  final int page;
  final int totalPages;
  final int totalItems;
  final bool hasNextPage;
}
