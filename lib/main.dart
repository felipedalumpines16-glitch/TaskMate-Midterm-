import 'package:flutter/material.dart';

import 'models/app_user.dart';
import 'services/auth_service.dart';
import 'services/database_service.dart';
import 'services/task_service.dart';
import 'services/notification_service.dart';
import 'screens/auth_screen.dart';
import 'screens/main_shell.dart';
import 'screens/startup_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TaskMateBootstrap());
}

class TaskMateBootstrap extends StatefulWidget {
  const TaskMateBootstrap({super.key});

  @override
  State<TaskMateBootstrap> createState() => _TaskMateBootstrapState();
}

class _TaskMateBootstrapState extends State<TaskMateBootstrap> {
  late Future<_AppServices> _initialization;

  @override
  void initState() {
    super.initState();
    _initialization = _initializeServices();
  }

  Future<_AppServices> _initializeServices() async {
    final database = DatabaseService.instance;
    await database.database;
    final auth = AuthService(database);
    await auth.initialize(restoreSession: false);
    await NotificationService.instance.initialize();
    return _AppServices(auth, TaskService(database));
  }

  void _retry() {
    setState(() => _initialization = _initializeServices());
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'TaskMate',
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF5B4ACF)),
      scaffoldBackgroundColor: const Color(0xFFF8F7FF),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: Colors.white,
      ),
    ),
    home: FutureBuilder<_AppServices>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return StartupScreen(error: snapshot.error, onRetry: _retry);
        }
        if (!snapshot.hasData) return const StartupScreen();
        return TaskMateApp(
          auth: snapshot.data!.auth,
          tasks: snapshot.data!.tasks,
        );
      },
    ),
  );
}

class TaskMateApp extends StatelessWidget {
  const TaskMateApp({super.key, required this.auth, required this.tasks});
  final AuthService auth;
  final TaskService tasks;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: auth.userChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const StartupScreen();
        }
        if (snapshot.data == null) return AuthScreen(auth: auth);
        return MainShell(auth: auth, tasks: tasks, user: snapshot.data!);
      },
    );
  }
}

class _AppServices {
  const _AppServices(this.auth, this.tasks);

  final AuthService auth;
  final TaskService tasks;
}
