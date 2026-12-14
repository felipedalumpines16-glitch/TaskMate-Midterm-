import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  DatabaseService._() : _databasePath = null;
  DatabaseService.forTesting(String databasePath)
    : _databasePath = databasePath;

  static final DatabaseService instance = DatabaseService._();
  static const _databaseName = 'taskmate.db';
  static const _databaseVersion = 2;

  final String? _databasePath;
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await openDatabase(
      _databasePath ?? path.join(await getDatabasesPath(), _databaseName),
      version: _databaseVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createTables,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 1) {
          await _createTables(db, newVersion);
        } else if (oldVersion < 2) {
          await db.execute('ALTER TABLE users ADD COLUMN photo_path TEXT');
        }
      },
    );
    return _database!;
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null) await db.close();
  }

  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL COLLATE NOCASE UNIQUE,
            email TEXT NOT NULL COLLATE NOCASE UNIQUE,
            password_hash TEXT NOT NULL,
            created_at TEXT NOT NULL,
            photo_path TEXT
          )
        ''');
    await db.execute('''
          CREATE TABLE tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER NOT NULL,
            title TEXT NOT NULL CHECK(length(trim(title)) > 0),
            description TEXT NOT NULL DEFAULT '',
            category TEXT NOT NULL DEFAULT '',
            priority TEXT NOT NULL CHECK(priority IN ('low', 'medium', 'high')),
            due_date TEXT NOT NULL,
            due_time TEXT NOT NULL,
            is_completed INTEGER NOT NULL DEFAULT 0 CHECK(is_completed IN (0, 1)),
            reminder_enabled INTEGER NOT NULL DEFAULT 0 CHECK(reminder_enabled IN (0, 1)),
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
          )
        ''');
    await db.execute(
      'CREATE INDEX tasks_user_due_idx ON tasks(user_id, due_date, due_time)',
    );
  }
}
