/// База кабелей и ВЛ для расчёта ёмкостного тока.
/// Значения ТИПОВЫЕ (каталоги заводов и справочные таблицы); для проекта уточнять по паспорту кабеля.
/// В документах МТ таблиц удельных ёмкостей нет (см. свод правил, п. «Важно для реализации»).
library;

import 'dart:math' as math;

const omega = 2 * math.pi * 50;

enum Insulation {
  xlpe('СПЭ (сшитый полиэтилен)'),
  paper('Бумажная пропитанная'),
  oil('Маслонаполненная'),
  pvc('ПВХ / резина'),
  overhead('ВЛ (воздушная линия)');

  final String label;
  const Insulation(this.label);
}

class CableType {
  final String id;
  final String mark;
  final Insulation insulation;
  final double ukv;
  final double section; // мм²
  final String cores; // '1' — одножильный (три кабеля на линию), '3' — трёхжильный
  final double? c0; // мкФ/км, ёмкость фазы на землю
  final double? ic0Table; // А/км, ток ОЗЗ на км (справочный)
  final bool custom;

  const CableType({
    required this.id,
    required this.mark,
    required this.insulation,
    required this.ukv,
    required this.section,
    required this.cores,
    this.c0,
    this.ic0Table,
    this.custom = false,
  });

  String get title =>
      '$mark ${cores == '1' ? '1×' : '3×'}${_n(section)} ${_n(ukv)} кВ';

  /// Ток ОЗЗ, создаваемый 1 км линии (три фазы), А/км.
  /// При известной C0: I = 3·ω·C0·Uф = √3·ω·C0·Uном (множитель 3 — см. замечание к (3.221) МУ).
  double get ic0 {
    if (ic0Table != null) return ic0Table!;
    final c = (c0 ?? 0) * 1e-6;
    return math.sqrt(3) * omega * c * ukv * 1000;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mark': mark,
        'ins': insulation.name,
        'ukv': ukv,
        'section': section,
        'cores': cores,
        'c0': c0,
        'ic0': ic0Table,
      };

  factory CableType.fromJson(Map<String, dynamic> j) => CableType(
        id: j['id'] as String,
        mark: j['mark'] as String,
        insulation: Insulation.values.firstWhere((e) => e.name == j['ins'],
            orElse: () => Insulation.xlpe),
        ukv: (j['ukv'] as num).toDouble(),
        section: (j['section'] as num).toDouble(),
        cores: j['cores'] as String? ?? '1',
        c0: (j['c0'] as num?)?.toDouble(),
        ic0Table: (j['ic0'] as num?)?.toDouble(),
        custom: true,
      );
}

String _n(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString().replaceAll('.', ',');

List<CableType> _xlpe(String mark, double u, Map<double, double> c0) => [
      for (final e in c0.entries)
        CableType(
            id: '${mark}_${u}_${e.key}',
            mark: mark,
            insulation: Insulation.xlpe,
            ukv: u,
            section: e.key,
            cores: '1',
            c0: e.value),
    ];

List<CableType> _paper(String mark, double u, Map<double, double> ic) => [
      for (final e in ic.entries)
        CableType(
            id: '${mark}_${u}_${e.key}',
            mark: mark,
            insulation: Insulation.paper,
            ukv: u,
            section: e.key,
            cores: '3',
            ic0Table: e.value),
    ];

/// Типовые ёмкости одножильных кабелей СПЭ, мкФ/км (по каталогам отечественных заводов).
final defaultCables = <CableType>[
  ..._xlpe('АПвП / ПвП', 6, {
    50: 0.28, 70: 0.31, 95: 0.35, 120: 0.38, 150: 0.41, 185: 0.44,
    240: 0.49, 300: 0.54, 400: 0.60, 500: 0.67, 630: 0.74,
  }),
  ..._xlpe('АПвП / ПвП', 10, {
    50: 0.25, 70: 0.28, 95: 0.31, 120: 0.33, 150: 0.36, 185: 0.39,
    240: 0.43, 300: 0.47, 400: 0.52, 500: 0.58, 630: 0.64,
  }),
  ..._xlpe('АПвП / ПвП', 20, {
    50: 0.17, 70: 0.19, 95: 0.21, 120: 0.23, 150: 0.24, 185: 0.26,
    240: 0.29, 300: 0.31, 400: 0.34, 500: 0.38, 630: 0.42,
  }),
  ..._xlpe('АПвП / ПвП', 35, {
    70: 0.14, 95: 0.15, 120: 0.16, 150: 0.17, 185: 0.18, 240: 0.20,
    300: 0.21, 400: 0.23, 500: 0.25, 630: 0.27,
  }),
  // Трёхжильные с бумажной пропитанной изоляцией (ААШв, ААБл, АСБ...), ток ОЗЗ А/км — справочные таблицы.
  ..._paper('ААШв / ААБл / АСБ', 6, {
    16: 0.37, 25: 0.46, 35: 0.52, 50: 0.59, 70: 0.71, 95: 0.82,
    120: 0.89, 150: 1.10, 185: 1.20, 240: 1.30,
  }),
  ..._paper('ААШв / ААБл / АСБ', 10, {
    16: 0.52, 25: 0.62, 35: 0.69, 50: 0.77, 70: 0.90, 95: 1.00,
    120: 1.10, 150: 1.30, 185: 1.40, 240: 1.60,
  }),
  // ВЛ: оценка I ≈ Uном/350 А на км (без троса).
  for (final u in [6.0, 10.0, 20.0, 35.0])
    CableType(
        id: 'VL_$u',
        mark: 'ВЛ (АС, СИП-3)',
        insulation: Insulation.overhead,
        ukv: u,
        section: 0,
        cores: '3',
        ic0Table: double.parse((u / 350).toStringAsFixed(4))),
];

/// Участок линии: марка + длина + число параллельных кабелей.
class Segment {
  String cableId;
  double lengthKm;
  int parallel;

  Segment(this.cableId, this.lengthKm, [this.parallel = 1]);

  double current(List<CableType> db) {
    final c = db.where((e) => e.id == cableId).firstOrNull;
    if (c == null) return 0;
    return c.ic0 * lengthKm * parallel;
  }

  Map<String, dynamic> toJson() =>
      {'c': cableId, 'l': lengthKm, 'n': parallel};
  factory Segment.fromJson(Map<String, dynamic> j) => Segment(
      j['c'] as String, (j['l'] as num).toDouble(), (j['n'] as num?)?.toInt() ?? 1);
}

/// Присоединение секции: набор участков + доп. ёмкостный ток (ЭД, трансформаторы), А.
class Feeder {
  String name;
  List<Segment> segments;
  double extraIc;

  Feeder(this.name, [List<Segment>? s, this.extraIc = 0]) : segments = s ?? [];

  double ic(List<CableType> db) =>
      segments.fold(0.0, (a, s) => a + s.current(db)) + extraIc;

  Map<String, dynamic> toJson() => {
        'name': name,
        'seg': segments.map((e) => e.toJson()).toList(),
        'extra': extraIc,
      };
  factory Feeder.fromJson(Map<String, dynamic> j) => Feeder(
      j['name'] as String,
      (j['seg'] as List).map((e) => Segment.fromJson(e as Map<String, dynamic>)).toList(),
      (j['extra'] as num?)?.toDouble() ?? 0);
}

/// Ёмкостный ток двигателя по ёмкости фазы статора C0дв (мкФ): I = 3·ω·C0·Uф.
double motorIc(double c0uF, double ukv) =>
    math.sqrt(3) * omega * c0uF * 1e-6 * ukv * 1000;
