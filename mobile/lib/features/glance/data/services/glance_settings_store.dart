import 'package:shared_preferences/shared_preferences.dart';

class GlanceSettingsStore {
  static const String _geminiApiKeyPref = 'notee_glance_gemini_api_key';
  static const String _autoDimIdlePref = 'notee_glance_auto_dim_idle';
  static const String _envGeminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
  );

  Future<bool> getAutoDimIdle() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoDimIdlePref) ?? true;
  }

  Future<void> setAutoDimIdle(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoDimIdlePref, enabled);
  }

  Future<String?> getGeminiApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_geminiApiKeyPref)?.trim();
    if (saved != null && saved.isNotEmpty) {
      return saved;
    }
    final envKey = _envGeminiApiKey.trim();
    return envKey.isNotEmpty ? envKey : null;
  }

  Future<String?> getSavedGeminiApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_geminiApiKeyPref)?.trim();
    return (saved != null && saved.isNotEmpty) ? saved : null;
  }

  Future<void> saveGeminiApiKey(String? key) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = key?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(_geminiApiKeyPref);
    } else {
      await prefs.setString(_geminiApiKeyPref, trimmed);
    }
  }
}
