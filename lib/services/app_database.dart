// AppDatabase (sqflite) removed. The project uses SharedPreferences/Hive for local storage.
// If a platform requires sqflite, reintroduce an AppDatabase implementation specifically
// for that platform. Any attempt to use this file will throw to prevent accidental use.
class AppDatabase {
  AppDatabase._() {
    throw UnsupportedError(
      'AppDatabase removed. Use SharedPreferences/Hive-based repos.',
    );
  }
}
