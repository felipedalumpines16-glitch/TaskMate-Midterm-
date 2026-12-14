import 'package:flutter/material.dart';

import '../services/auth_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.auth});
  final AuthService auth;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool login = true;
  bool obscure = true;
  bool loading = false;
  String? error;
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      error = null;
      loading = true;
    });
    try {
      if (login) {
        if (email.text.trim().isEmpty) {
          throw Exception('Enter your username or email');
        }
      } else {
        if (name.text.trim().isEmpty) {
          throw Exception('Enter a username');
        }
        if (!RegExp(r'^.+@.+\..+$').hasMatch(email.text.trim())) {
          throw Exception('Enter a valid email address');
        }
      }
      if (password.text.length < 6) {
        throw Exception('Password must be at least 6 characters');
      }
      if (!login && password.text != confirm.text) {
        throw Exception('Passwords do not match');
      }
      if (login) {
        await widget.auth.login(email.text, password.text);
      } else {
        await widget.auth.register(name.text, email.text, password.text);
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> reset() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Local account password'),
        content: const Text(
          'TaskMate accounts are stored on this device and cannot be reset '
          'by email. If you forget your password, you will need to create '
          'a new local account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  void didUpdateWidget(covariant AuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      error = null;
    }
  }

  Widget field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool obscureText = false,
    VoidCallback? onEye,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          suffixIcon: onEye == null
              ? null
              : IconButton(
                  onPressed: onEye,
                  icon: Icon(
                    obscureText ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FF),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFF5B4ACF),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.task_alt,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    login ? 'Welcome back' : 'Create account',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF18233A),
                    ),
                  ),
                  Text(
                    login
                        ? 'Plan your deadlines with confidence'
                        : 'Join TaskMate and stay focused',
                    style: const TextStyle(color: Color(0xFF6B7280)),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Your account and tasks stay on this device.',
                    style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
                  ),
                  const SizedBox(height: 28),
                  if (!login) field(name, 'Username', Icons.person_outline),
                  field(
                    email,
                    login ? 'Username or email' : 'Email',
                    Icons.email_outlined,
                  ),
                  field(
                    password,
                    'Password',
                    Icons.lock_outline,
                    obscureText: obscure,
                    onEye: () => setState(() => obscure = !obscure),
                  ),
                  if (!login)
                    field(
                      confirm,
                      'Confirm password',
                      Icons.lock_outline,
                      obscureText: true,
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Color(0xFFD94F59)),
                      ),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: loading ? null : submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF5B4ACF),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(login ? 'Log in' : 'Create account'),
                    ),
                  ),
                  if (login)
                    TextButton(
                      onPressed: reset,
                      child: const Text('Forgot password?'),
                    ),
                  TextButton(
                    onPressed: () => setState(() => login = !login),
                    child: Text(
                      login
                          ? 'New here? Create an account'
                          : 'Already have an account? Log in',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
