import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Настройки приложения: API-ключ Claude (хранится только на устройстве).
class AppState extends ChangeNotifier {
  String apiKey = '';
  SharedPreferences? _prefs;

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      apiKey = _prefs!.getString('apiKey') ?? '';
    } catch (_) {}
    notifyListeners();
  }

  void setApiKey(String k) {
    apiKey = k.trim();
    _prefs?.setString('apiKey', apiKey);
    notifyListeners();
  }
}
