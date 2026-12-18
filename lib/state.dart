import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/cables.dart';

/// Общее состояние: база кабелей (типовые + свои) и сеть (присоединения секции).
class AppState extends ChangeNotifier {
  final List<CableType> customCables = [];
  final List<Feeder> feeders = [];
  double networkUkv = 10;
  double kc = 1.15;
  SharedPreferences? _prefs;

  List<CableType> get cables => [...defaultCables, ...customCables];

  CableType? cable(String id) => cables.where((c) => c.id == id).firstOrNull;

  double get icSum =>
      kc * feeders.fold(0.0, (a, f) => a + f.ic(cables));

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final c = _prefs!.getString('customCables');
      if (c != null) {
        customCables
          ..clear()
          ..addAll((jsonDecode(c) as List)
              .map((e) => CableType.fromJson(e as Map<String, dynamic>)));
      }
      final f = _prefs!.getString('feeders');
      if (f != null) {
        feeders
          ..clear()
          ..addAll((jsonDecode(f) as List)
              .map((e) => Feeder.fromJson(e as Map<String, dynamic>)));
      }
      networkUkv = _prefs!.getDouble('networkUkv') ?? 10;
      kc = _prefs!.getDouble('kc') ?? 1.15;
    } catch (_) {
      // повреждённые данные не должны ронять приложение
    }
    notifyListeners();
  }

  void save() {
    final p = _prefs;
    if (p != null) {
      p.setString('customCables',
          jsonEncode(customCables.map((e) => e.toJson()).toList()));
      p.setString('feeders', jsonEncode(feeders.map((e) => e.toJson()).toList()));
      p.setDouble('networkUkv', networkUkv);
      p.setDouble('kc', kc);
    }
    notifyListeners();
  }

  void addCable(CableType c) {
    customCables.add(c);
    save();
  }

  void removeCable(String id) {
    customCables.removeWhere((c) => c.id == id);
    save();
  }
}
