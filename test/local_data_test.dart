import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:taskmate/models/app_user.dart';
import 'package:taskmate/models/task.dart';
import 'package:taskmate/screens/auth_screen.dart';
import 'package:taskmate/screens/main_shell.dart';
import 'package:taskmate/services/auth_service.dart';
import 'package:taskmate/services/database_service.dart';
import 'package:taskmate/services/task_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory directory;
  late DatabaseService database;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('taskmate-test-');
    database = DatabaseService.forTesting(
      path.join(directory.path, 'taskmate-test.db'),
    );
    await database.database;
  });

  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  test(
    'local registration enforces unique usernames and restores sessions',
    () async {
      final auth = AuthService(database);
      await auth.initialize();
      final user = await auth.register(
        'Planner',
        'planner@example.com',
        'strong-pass',
      );
      expect(auth.currentUser?.id, user.id);

      final db = await database.database;
      final rows = await db.query(
        'users',
        where: 'id = ?',
        whereArgs: [user.id],
      );
      final passwordHash = rows.single['password_hash'] as String;
      expect(passwordHash, startsWith('pbkdf2-sha256'));
      expect(passwordHash, isNot(contains('strong-pass')));

      await expectLater(
        auth.register('planner', 'another@example.com', 'strong-pass'),
        throwsA(isA<AuthException>()),
      );
      await auth.signOut();
      await expectLater(
        auth.login('planner@example.com', 'wrong-pass'),
        throwsA(isA<AuthException>()),
      );
      final loggedIn = await auth.login('Planner', 'strong-pass');
      expect(loggedIn.id, user.id);
      await auth.updateProfile(
        username: 'Planner Plus',
        email: 'planner.plus@example.com',
      );
      await auth.updateProfilePicture('/local/profile.jpg');

      final restoredAuth = AuthService(database);
      await restoredAuth.initialize();
      expect(restoredAuth.currentUser?.id, user.id);
      expect(restoredAuth.currentUser?.username, 'Planner Plus');
      expect(restoredAuth.currentUser?.email, 'planner.plus@example.com');
      expect(restoredAuth.currentUser?.photoPath, '/local/profile.jpg');

      final nextLaunchAuth = AuthService(database);
      await nextLaunchAuth.initialize(restoreSession: false);
      expect(nextLaunchAuth.currentUser, isNull);
    },
  );

  testWidgets('login screen can switch to registration', (tester) async {
    final auth = AuthService(database);
    await auth.initialize(restoreSession: false);
    await tester.pumpWidget(MaterialApp(home: AuthScreen(auth: auth)));
    await tester.pumpAndSettle();

    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('New here? Create an account'), findsOneWidget);
    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsNWidgets(2));
    expect(find.text('Already have an account? Log in'), findsOneWidget);
  });

  test(
    'upgrades an existing local user table with the photo path field',
    () async {
      final oldDatabasePath = path.join(directory.path, 'version-1.db');
      final oldDatabase = await databaseFactory.openDatabase(
        oldDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) => db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL COLLATE NOCASE UNIQUE,
            email TEXT NOT NULL COLLATE NOCASE UNIQUE,
            password_hash TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        '''),
        ),
      );
      await oldDatabase.insert('users', {
        'username': 'legacy',
        'email': 'legacy@example.com',
        'password_hash': 'hash',
        'created_at': DateTime.now().toIso8601String(),
      });
      await oldDatabase.close();

      final upgradedDatabase = DatabaseService.forTesting(oldDatabasePath);
      final db = await upgradedDatabase.database;
      final columns = await db.rawQuery('PRAGMA table_info(users)');
      expect(columns.map((column) => column['name']), contains('photo_path'));
      expect((await db.query('users')).single['username'], 'legacy');
      await upgradedDatabase.close();
    },
  );

  test('task CRUD is isolated by user and persists in SQLite', () async {
    final db = await database.database;
    final userId = await db.insert('users', {
      'username': 'owner',
      'email': 'owner@example.com',
      'password_hash': 'test-hash',
      'created_at': DateTime.now().toIso8601String(),
    });
    final otherUserId = await db.insert('users', {
      'username': 'other',
      'email': 'other@example.com',
      'password_hash': 'test-hash',
      'created_at': DateTime.now().toIso8601String(),
    });
    final tasks = TaskService(database);
    final taskId = await tasks.createTask(userId, _task(userId, 'Assignment'));

    expect((await tasks.getTasks(userId)).single.title, 'Assignment');
    expect(await tasks.getTasks(otherUserId), isEmpty);
    await expectLater(
      tasks.setCompleted(otherUserId, taskId, true),
      throwsA(isA<StateError>()),
    );

    await tasks.updateTask(
      userId,
      taskId,
      _task(userId, 'Updated assignment', id: taskId),
    );
    await tasks.setCompleted(userId, taskId, true);
    final savedTask = (await tasks.getTasks(userId)).single;
    expect(savedTask.title, 'Updated assignment');
    expect(savedTask.isCompleted, isTrue);

    await database.close();
    final reopenedDatabase = DatabaseService.forTesting(
      path.join(directory.path, 'taskmate-test.db'),
    );
    final reopenedTasks = TaskService(reopenedDatabase);
    expect(
      (await reopenedTasks.getTasks(userId)).single.title,
      'Updated assignment',
    );
    await reopenedTasks.deleteTask(userId, taskId);
    expect(await reopenedTasks.getTasks(userId), isEmpty);
    await reopenedDatabase.close();
  });

  testWidgets('task search, category, and priority filters work', (
    tester,
  ) async {
    const userId = 1;
    final tasks = _MemoryTaskService(database, [
      _task(
        userId,
        'Biology quiz',
        id: 1,
        category: 'Science',
        priority: 'high',
      ),
      _task(
        userId,
        'History essay',
        id: 2,
        category: 'Humanities',
        priority: 'low',
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TasksPage(
            tasks: tasks,
            user: AppUser(
              id: userId,
              username: 'filter-user',
              email: 'filter@example.com',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Biology quiz'), findsOneWidget);
    expect(find.text('History essay'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'biology');
    await tester.pumpAndSettle();
    expect(find.text('Biology quiz'), findsOneWidget);
    expect(find.text('History essay'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science').last);
    await tester.pumpAndSettle();
    expect(find.text('Biology quiz'), findsOneWidget);
    expect(find.text('History essay'), findsNothing);

    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('High').last);
    await tester.pumpAndSettle();
    expect(find.text('Biology quiz'), findsOneWidget);
    expect(find.text('History essay'), findsNothing);
  });
}

class _MemoryTaskService extends TaskService {
  _MemoryTaskService(super.databaseService, this.items);

  final List<TaskModel> items;

  @override
  Stream<List<TaskModel>> watchTasks(int userId) => Stream.value(items);
}

TaskModel _task(
  int userId,
  String title, {
  int? id,
  String category = 'School',
  String priority = 'medium',
}) {
  final now = DateTime.now();
  return TaskModel(
    id: id,
    userId: userId,
    title: title,
    description: 'Description',
    subject: category,
    dueAt: now.add(const Duration(days: 1)),
    priority: priority,
    isCompleted: false,
    reminderEnabled: false,
    reminderAt: null,
    createdAt: now,
    updatedAt: now,
  );
}
