/// Профили терминалов НПП «Микропроцессорные технологии»: диапазоны и шаги уставок.
/// Источники: свод правил rza-rules (05, 06, 01 и 02), РЭ терминалов, табл. 3.4–3.9, 3.35–3.37 [МУ].
library;

import 'dart:math' as math;

import 'result.dart';

class SettingRange {
  final String name;
  final double min;
  final double max;
  final double step;
  final String unit;
  final String note;

  const SettingRange(this.name, this.min, this.max, this.step, this.unit,
      {this.note = ''});

  /// Округление вверх до шага (для отстройки уставка не должна уменьшаться).
  double roundUp(double v) {
    final n = ((v - min) / step - 1e-9).ceil();
    return _clean(min + n * step);
  }

  double roundNearest(double v) {
    final n = ((v - min) / step).round();
    return _clean(min + n * step);
  }

  double _clean(double v) {
    final d = math.max(0, -(math.log(step) / math.ln10).floor());
    return double.parse(v.toStringAsFixed(d.toInt()));
  }

  bool inRange(double v) => v >= min - 1e-9 && v <= max + 1e-9;

  bool onStep(double v) {
    final n = (v - min) / step;
    return (n - n.round()).abs() < 1e-6;
  }

  String get rangeText =>
      '${fmt(min, 3)}…${fmt(max, 3)} $unit, шаг ${fmt(step, 3)}';

  /// Проверка уставки: в диапазоне и кратна шагу.
  CalcLine check(double v) {
    if (!inRange(v)) {
      return CalcLine('$name вне диапазона', '${fmt(v, 3)} $unit',
          formula: 'допустимо $rangeText', status: Status.error);
    }
    if (!onStep(v)) {
      return CalcLine('$name не кратна шагу', '${fmt(v, 3)} $unit',
          formula: 'ближайшее ${fmt(roundNearest(v), 3)} $unit; $rangeText',
          status: Status.warn);
    }
    return CalcLine('$name в диапазоне терминала', '${fmt(v, 3)} $unit',
        formula: rangeText, status: Status.ok);
  }
}

class Terminal {
  final String id;
  final String name;
  final double kv; // коэффициент возврата токовых органов
  final SettingRange ito1;
  final SettingRange? tto1; // у Лютика нет выдержки ТО1
  final SettingRange ito2;
  final SettingRange tto2;
  final SettingRange imtz;
  final SettingRange tmtz;
  final int mtzStages;
  final int vthMax; // 4 — без RI, 5 — с RI
  final SettingRange kvth;
  final SettingRange iozz1;
  final SettingRange iozz2;
  final SettingRange tozz1;
  final SettingRange tozz2;
  final bool hasUozz;
  final bool hasDirectionalOzz;
  final bool hasVmb;
  final String source;

  const Terminal({
    required this.id,
    required this.name,
    required this.kv,
    required this.ito1,
    required this.tto1,
    required this.ito2,
    required this.tto2,
    required this.imtz,
    required this.tmtz,
    required this.mtzStages,
    required this.vthMax,
    required this.kvth,
    required this.iozz1,
    required this.iozz2,
    required this.tozz1,
    required this.tozz2,
    required this.hasUozz,
    required this.hasDirectionalOzz,
    required this.hasVmb,
    required this.source,
  });
}

const terminals = <Terminal>[
  Terminal(
    id: 'altey01',
    name: 'Алтей-01',
    kv: 0.95,
    ito1: SettingRange('Iто 1', 1, 180, 0.01, 'А'),
    tto1: SettingRange('Тто 1', 0, 1, 0.01, 'с'),
    ito2: SettingRange('Iто 2', 1, 180, 0.01, 'А'),
    tto2: SettingRange('Тто 2', 0, 1, 0.01, 'с'),
    imtz: SettingRange('Iмтз', 1, 125, 0.01, 'А'),
    tmtz: SettingRange('Тмтз', 0, 20, 0.01, 'с'),
    mtzStages: 2,
    vthMax: 5,
    kvth: SettingRange('kвтх', 0.05, 2, 0.001, ''),
    iozz1: SettingRange('Iозз 1', 0.02, 5, 0.01, 'А'),
    iozz2: SettingRange('Iозз 2', 0.1, 100, 0.01, 'А'),
    tozz1: SettingRange('Тозз 1', 0, 100, 0.01, 'с'),
    tozz2: SettingRange('Тозз 2', 0, 10, 0.01, 'с'),
    hasUozz: true,
    hasDirectionalOzz: true,
    hasVmb: true,
    source: 'РЭ МТ.АЛТЕЙ-01.38.РЭ, табл. 6.8',
  ),
  Terminal(
    id: 'lyutikplus',
    name: 'Лютик-плюс',
    kv: 0.95,
    ito1: SettingRange('Iто 1', 1, 150, 0.01, 'А'),
    tto1: SettingRange('Тто 1', 0, 1, 0.01, 'с'),
    ito2: SettingRange('Iто 2', 1, 150, 0.01, 'А'),
    tto2: SettingRange('Тто 2', 0, 1, 0.01, 'с'),
    imtz: SettingRange('Iмтз', 0.1, 125, 0.01, 'А'),
    tmtz: SettingRange('Тмтз', 0, 10, 0.01, 'с'),
    mtzStages: 2,
    vthMax: 5,
    kvth: SettingRange('kвтх', 0.05, 2, 0.001, ''),
    iozz1: SettingRange('Iозз 1', 0.02, 5, 0.01, 'А'),
    iozz2: SettingRange('Iозз 2', 0.1, 100, 0.01, 'А'),
    tozz1: SettingRange('Тозз 1', 0, 100, 0.01, 'с'),
    tozz2: SettingRange('Тозз 2', 0, 10, 0.01, 'с'),
    hasUozz: true,
    hasDirectionalOzz: true,
    hasVmb: true,
    source: 'МУ табл. 3.4–3.8, 3.36 (шаги в РЭ Лютик-плюс не указаны, сверить с KIWI)',
  ),
  Terminal(
    id: 'lyutik',
    name: 'Лютик',
    kv: 0.95,
    ito1: SettingRange('Iто 1', 1, 150, 0.01, 'А'),
    tto1: null,
    ito2: SettingRange('Iто 2', 1, 150, 0.01, 'А'),
    tto2: SettingRange('Тто 2', 0, 10, 0.01, 'с'),
    imtz: SettingRange('Iмтз', 0.5, 125, 0.01, 'А'),
    tmtz: SettingRange('Тмтз', 0, 10, 0.01, 'с'),
    mtzStages: 1,
    vthMax: 4,
    kvth: SettingRange('kвтх', 0.03, 3, 0.001, ''),
    iozz1: SettingRange('Iозз 1', 0.02, 60, 0.001, 'А'),
    iozz2: SettingRange('Iозз 2', 0.02, 60, 0.001, 'А'),
    tozz1: SettingRange('Тозз 1', 0, 100, 0.01, 'с'),
    tozz2: SettingRange('Тозз 2', 0, 10, 0.01, 'с'),
    hasUozz: false,
    hasDirectionalOzz: false,
    hasVmb: false,
    source: 'РЭ МТ.ЛЮТИК.52.РЭ, табл. 8.4',
  ),
];

Terminal terminalById(String id) =>
    terminals.firstWhere((t) => t.id == id, orElse: () => terminals.first);
