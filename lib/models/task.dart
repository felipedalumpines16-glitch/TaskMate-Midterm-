class TaskModel {
  TaskModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.description,
    required this.subject,
    required this.dueAt,
    required this.priority,
    required this.isCompleted,
    required this.reminderEnabled,
    required this.reminderAt,
    required this.createdAt,
    required this.updatedAt,
  });
  final int? id;
  final int userId;
  final String title, description, subject, priority;
  final DateTime dueAt;
  final bool isCompleted, reminderEnabled;
  final DateTime? reminderAt;
  final DateTime createdAt, updatedAt;

  factory TaskModel.fromMap(Map<String, Object?> data) {
    final dueAt = DateTime.parse('${data['due_date']}T${data['due_time']}');
    return TaskModel(
      id: data['id'] as int,
      userId: data['user_id'] as int,
      title: data['title'] as String,
      description: data['description'] as String,
      subject: data['category'] as String,
      dueAt: dueAt,
      priority: data['priority'] as String,
      isCompleted: data['is_completed'] == 1,
      reminderEnabled: data['reminder_enabled'] == 1,
      reminderAt: data['reminder_enabled'] == 1 ? dueAt : null,
      createdAt: DateTime.parse(data['created_at'] as String),
      updatedAt: DateTime.parse(data['updated_at'] as String),
    );
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'user_id': userId,
    'title': title,
    'description': description,
    'category': subject,
    'priority': priority,
    'due_date':
        '${dueAt.year.toString().padLeft(4, '0')}-'
        '${dueAt.month.toString().padLeft(2, '0')}-'
        '${dueAt.day.toString().padLeft(2, '0')}',
    'due_time':
        '${dueAt.hour.toString().padLeft(2, '0')}:'
        '${dueAt.minute.toString().padLeft(2, '0')}:00',
    'is_completed': isCompleted ? 1 : 0,
    'reminder_enabled': reminderEnabled ? 1 : 0,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };
}
