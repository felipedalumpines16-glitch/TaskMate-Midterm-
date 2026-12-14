import 'dart:async';

import '../models/task.dart';
import 'database_service.dart';

class TaskService {
  TaskService(this._databaseService);

  final DatabaseService _databaseService;
  final StreamController<int> _changes = StreamController<int>.broadcast();

  Stream<List<TaskModel>> watchTasks(int userId) async* {
    yield await getTasks(userId);
    await for (final changedUserId in _changes.stream) {
      if (changedUserId == userId) yield await getTasks(userId);
    }
  }

  Future<List<TaskModel>> getTasks(int userId) async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'tasks',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'due_date, due_time',
    );
    return rows.map(TaskModel.fromMap).toList();
  }

  Future<int> createTask(int userId, TaskModel task) async {
    final db = await _databaseService.database;
    final id = await db.insert('tasks', task.toMap());
    _changes.add(userId);
    return id;
  }

  Future<void> updateTask(int userId, int id, TaskModel task) async {
    final db = await _databaseService.database;
    final updated = await db.update(
      'tasks',
      task.toMap(),
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );
    if (updated == 0) throw StateError('Task not found for this user');
    _changes.add(userId);
  }

  Future<void> deleteTask(int userId, int id) async {
    final db = await _databaseService.database;
    final deleted = await db.delete(
      'tasks',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );
    if (deleted == 0) throw StateError('Task not found for this user');
    _changes.add(userId);
  }

  Future<void> setCompleted(int userId, int id, bool value) async {
    final db = await _databaseService.database;
    final updated = await db.update(
      'tasks',
      {
        'is_completed': value ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    );
    if (updated == 0) throw StateError('Task not found for this user');
    _changes.add(userId);
  }
}
