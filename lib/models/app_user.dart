class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.email,
    this.photoPath,
  });

  final int id;
  final String username;
  final String email;
  final String? photoPath;
}
