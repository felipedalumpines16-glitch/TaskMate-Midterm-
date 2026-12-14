import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/app_user.dart';
import 'database_service.dart';

class AuthService {
  AuthService(this._databaseService);

  static const _sessionKey = 'current_user_id';
  static const _iterations = 210000;
  static final _passwordAlgorithm = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );
  final DatabaseService _databaseService;
  final StreamController<AppUser?> _userChanges =
      StreamController<AppUser?>.broadcast();
  AppUser? currentUser;

  Stream<AppUser?> get userChanges => Stream.multi((controller) {
    controller.add(currentUser);
    final subscription = _userChanges.stream.listen(controller.add);
    controller.onCancel = subscription.cancel;
  });

  Future<void> initialize({bool restoreSession = true}) async {
    final preferences = await SharedPreferences.getInstance();
    if (!restoreSession) {
      await preferences.remove(_sessionKey);
      currentUser = null;
      _userChanges.add(null);
      return;
    }

    final userId = preferences.getInt(_sessionKey);
    if (userId != null) {
      final db = await _databaseService.database;
      final users = await db.query(
        'users',
        where: 'id = ?',
        whereArgs: [userId],
      );
      if (users.isNotEmpty) {
        currentUser = _toUser(users.first);
      } else {
        await preferences.remove(_sessionKey);
      }
    }
    _userChanges.add(currentUser);
  }

  Future<AppUser> login(String usernameOrEmail, String password) async {
    final db = await _databaseService.database;
    final users = await db.query(
      'users',
      where: 'username = ? OR email = ?',
      whereArgs: [usernameOrEmail.trim(), usernameOrEmail.trim()],
      limit: 1,
    );
    if (users.isEmpty ||
        !await _verifyPassword(
          password,
          users.first['password_hash'] as String,
        )) {
      throw AuthException('Incorrect username/email or password');
    }
    final user = _toUser(users.first);
    await _saveSession(user);
    return user;
  }

  Future<AppUser> register(
    String username,
    String email,
    String password,
  ) async {
    final normalizedUsername = username.trim();
    final normalizedEmail = email.trim();
    if (normalizedUsername.isEmpty || normalizedEmail.isEmpty) {
      throw AuthException('Username and email are required');
    }

    final db = await _databaseService.database;
    final existing = await db.query(
      'users',
      where: 'username = ? OR email = ?',
      whereArgs: [normalizedUsername, normalizedEmail],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final sameUsername =
          (existing.first['username'] as String).toLowerCase() ==
          normalizedUsername.toLowerCase();
      throw AuthException(
        sameUsername
            ? 'That username is already in use'
            : 'An account with that email already exists',
      );
    }

    final now = DateTime.now().toIso8601String();
    try {
      final id = await db.insert('users', {
        'username': normalizedUsername,
        'email': normalizedEmail,
        'password_hash': await _hashPassword(password),
        'created_at': now,
      });
      final user = AppUser(
        id: id,
        username: normalizedUsername,
        email: normalizedEmail,
      );
      await _saveSession(user);
      return user;
    } on DatabaseException catch (error) {
      if (error.toString().contains('UNIQUE constraint failed')) {
        throw AuthException('That username or email is already in use');
      }
      rethrow;
    }
  }

  Future<void> updateProfile({
    required String username,
    required String email,
  }) async {
    final user = currentUser;
    if (user == null) return;
    username = username.trim();
    email = email.trim();
    if (username.isEmpty) throw AuthException('Username cannot be empty');
    if (!RegExp(r'^.+@.+\..+$').hasMatch(email)) {
      throw AuthException('Enter a valid email address');
    }
    final db = await _databaseService.database;
    try {
      await db.update(
        'users',
        {'username': username, 'email': email},
        where: 'id = ?',
        whereArgs: [user.id],
      );
    } on DatabaseException catch (error) {
      if (error.toString().contains('UNIQUE constraint failed')) {
        throw AuthException('That username or email is already in use');
      }
      rethrow;
    }
    await _saveSession(
      AppUser(
        id: user.id,
        username: username,
        email: email,
        photoPath: user.photoPath,
      ),
    );
  }

  Future<void> updateProfilePicture(String? photoPath) async {
    final user = currentUser;
    if (user == null) return;
    final db = await _databaseService.database;
    await db.update(
      'users',
      {'photo_path': photoPath},
      where: 'id = ?',
      whereArgs: [user.id],
    );
    await _saveSession(
      AppUser(
        id: user.id,
        username: user.username,
        email: user.email,
        photoPath: photoPath,
      ),
    );
  }

  Future<void> signOut() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_sessionKey);
    currentUser = null;
    _userChanges.add(null);
  }

  Future<void> _saveSession(AppUser user) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_sessionKey, user.id);
    currentUser = user;
    _userChanges.add(user);
  }

  Future<String> _hashPassword(String password) async {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final key = await _passwordAlgorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return 'pbkdf2-sha256\$$_iterations\$'
        '${base64UrlEncode(salt)}\$'
        '${base64UrlEncode(await key.extractBytes())}';
  }

  Future<bool> _verifyPassword(String password, String encoded) async {
    final parts = encoded.split(r'$');
    if (parts.length != 4 || parts[0] != 'pbkdf2-sha256') return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations != _iterations) return false;
    final salt = base64Url.decode(parts[2]);
    final expected = base64Url.decode(parts[3]);
    final key = await _passwordAlgorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    final actual = await key.extractBytes();
    if (actual.length != expected.length) return false;
    var difference = 0;
    for (var i = 0; i < actual.length; i++) {
      difference |= actual[i] ^ expected[i];
    }
    return difference == 0;
  }

  AppUser _toUser(Map<String, Object?> row) => AppUser(
    id: row['id'] as int,
    username: row['username'] as String,
    email: row['email'] as String,
    photoPath: row['photo_path'] as String?,
  );
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}
