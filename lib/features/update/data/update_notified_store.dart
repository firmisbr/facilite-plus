import 'package:shared_preferences/shared_preferences.dart';

const _prefKey = 'update_notified_remote_version';

/// Evita repetir a notificação da mesma versão remota.
abstract final class UpdateNotifiedStore {
  static Future<String?> lastNotifiedVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefKey);
  }

  static Future<void> markNotified(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, version);
  }
}
