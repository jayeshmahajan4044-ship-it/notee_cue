import 'package:shared_preferences/shared_preferences.dart';

class GlanceSettingsStore {
  static const String _autoDimIdlePref = 'notee_glance_auto_dim_idle';

  Future<bool> getAutoDimIdle() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoDimIdlePref) ?? false;
  }

  Future<void> setAutoDimIdle(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoDimIdlePref, enabled);
  }
}
