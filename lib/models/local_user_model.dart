class LocalUser {
  String uid;
  String email;
  String name;
  String role;
  String password;

  LocalUser({
    required this.uid,
    required this.email,
    required this.password,
    this.name = '',
    this.role = 'member',
  });
}