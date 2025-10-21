import 'package:shared_preferences/shared_preferences.dart';
import '../models/local_user_model.dart';

class LocalUserPrefsRepository {
  static const String _keyUid = 'local_user_uid';
  static const String _keyEmail = 'local_user_email';
  static const String _keyPassword = 'local_user_password';
  static const String _keyName = 'local_user_name';
  static const String _keyRole = 'local_user_role';

  /// Sauvegarde l'utilisateur dans SharedPreferences
  Future<void> saveUser(LocalUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUid, user.uid);
    await prefs.setString(_keyEmail, user.email);
    await prefs.setString(_keyPassword, user.password);
    await prefs.setString(_keyName, user.name);
    await prefs.setString(_keyRole, user.role);
  }

  /// Récupère l'utilisateur depuis SharedPreferences
  Future<LocalUser?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString(_keyUid);
    if (uid == null || uid.isEmpty) return null;

    return LocalUser(
      uid: uid,
      email: prefs.getString(_keyEmail) ?? '',
      password: prefs.getString(_keyPassword) ?? '',
      name: prefs.getString(_keyName) ?? '',
      role: prefs.getString(_keyRole) ?? 'user',
    );
  }

  /// ✅ Supprime toutes les données utilisateur
  Future<void> clearUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUid);
    await prefs.remove(_keyEmail);
    await prefs.remove(_keyPassword);
    await prefs.remove(_keyName);
    await prefs.remove(_keyRole);

    // Optionnel : Supprimer aussi les données de workspace/userId
    await prefs.remove('userId');
    await prefs.remove('workspaceId');

    print('✅ Toutes les données utilisateur locales ont été supprimées');
  }

  /// Vérifie si un utilisateur est enregistré localement
  Future<bool> hasUser() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString(_keyUid);
    return uid != null && uid.isNotEmpty;
  }

  /// Met à jour uniquement le nom de l'utilisateur
  Future<void> updateUserName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyName, name);
  }

  /// Met à jour uniquement le rôle de l'utilisateur
  Future<void> updateUserRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyRole, role);
  }

  /// 🆕 Met à jour toutes les informations de l'utilisateur localement
  Future<void> updateUser(LocalUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUid, user.uid);
    await prefs.setString(_keyEmail, user.email);
    await prefs.setString(_keyPassword, user.password);
    await prefs.setString(_keyName, user.name);
    await prefs.setString(_keyRole, user.role);

    print('✅ Utilisateur mis à jour localement : ${user.name}');
  }
}
