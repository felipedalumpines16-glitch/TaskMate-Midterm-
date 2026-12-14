import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';

enum _PhotoChoice { camera, gallery, remove }

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.auth, required this.user});
  final AuthService auth;
  final AppUser user;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ImagePicker _imagePicker = ImagePicker();

  Future<void> editProfile() async {
    final username = TextEditingController(text: widget.user.username);
    final email = TextEditingController(text: widget.user.email);
    final formKey = GlobalKey<FormState>();
    (String, String)? result;
    try {
      result = await showDialog<(String, String)>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Edit profile'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: username,
                  decoration: const InputDecoration(labelText: 'Username'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a username'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (value) =>
                      value == null ||
                          !RegExp(r'^.+@.+\..+$').hasMatch(value.trim())
                      ? 'Enter a valid email address'
                      : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context, (
                    username.text.trim(),
                    email.text.trim(),
                  ));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } finally {
      username.dispose();
      email.dispose();
    }

    if (result == null) return;
    try {
      await widget.auth.updateProfile(username: result.$1, email: result.$2);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update profile: $error')),
        );
      }
    }
  }

  Future<void> changeProfilePicture() async {
    final choice = await showModalBottomSheet<_PhotoChoice>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, _PhotoChoice.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, _PhotoChoice.gallery),
            ),
            if (widget.user.photoPath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Remove profile picture'),
                onTap: () => Navigator.pop(context, _PhotoChoice.remove),
              ),
          ],
        ),
      ),
    );
    if (choice == null) return;

    try {
      if (choice == _PhotoChoice.remove) {
        final oldPath = widget.user.photoPath;
        await widget.auth.updateProfilePicture(null);
        if (oldPath != null) {
          final oldFile = File(oldPath);
          if (await oldFile.exists()) await oldFile.delete();
        }
        return;
      }

      final image = await _imagePicker.pickImage(
        source: choice == _PhotoChoice.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (image == null || !mounted) return;

      final directory = await getApplicationDocumentsDirectory();
      final oldPath = widget.user.photoPath;
      final savedPath = path.join(
        directory.path,
        'profile_${widget.user.id}_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      await File(image.path).copy(savedPath);
      try {
        await widget.auth.updateProfilePicture(savedPath);
      } catch (_) {
        await File(savedPath).delete();
        rethrow;
      }
      if (oldPath != null &&
          path.dirname(oldPath) == directory.path &&
          await File(oldPath).exists()) {
        await File(oldPath).delete();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update profile picture: $error')),
        );
      }
    }
  }

  Widget _avatarInitial() => Text(
    widget.user.username.isNotEmpty
        ? widget.user.username[0].toUpperCase()
        : 'U',
    style: const TextStyle(fontSize: 24),
  );

  Widget _profileAvatar() => SizedBox(
    width: 76,
    height: 76,
    child: Stack(
      children: [
        CircleAvatar(
          radius: 38,
          backgroundColor: const Color(0xFFE6E0FF),
          child: widget.user.photoPath == null
              ? _avatarInitial()
              : ClipOval(
                  child: Image.file(
                    File(widget.user.photoPath!),
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        Center(child: _avatarInitial()),
                  ),
                ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Material(
            color: const Color(0xFF5B4ACF),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: changeProfilePicture,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(
                  Icons.camera_alt_outlined,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> notifications() async {
    final enabled = await NotificationService.instance.requestPermission();
    if (mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(enabled ? 'Notifications enabled' : 'Permission needed'),
          content: Text(
            enabled
                ? 'Reminder notifications can be scheduled for your tasks.'
                : 'Enable notifications in device settings, then try saving a reminder again.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> signOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (yes == true) await widget.auth.signOut();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Profile',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Color(0xFF18233A),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _profileAvatar(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.user.username,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.user.email,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit username and email',
                  onPressed: editProfile,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notification settings'),
            trailing: const Icon(Icons.chevron_right),
            onTap: notifications,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('About TaskMate'),
            subtitle: const Text('Plan. Focus. Achieve.'),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'TaskMate',
              applicationVersion: '1.0.0',
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: signOut,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: const Color(0xFFD94F59),
          ),
        ),
      ],
    ),
  );
}
