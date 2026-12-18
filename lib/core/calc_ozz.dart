/// Расчёт ОЗЗ по 3I0 и выбор режима нейтрали. МУ п. 3.15; ПУЭ 1.2.16.
library;

import 'dart:math' as math;

import 'calc_currents.dart' show kchLine;
import 'result.dart';
import 'terminals.dart';

enum Neutral {
  isolated('Изолированная'),
  highR('Через высокоомный резистор'),
  lowR('Через низкоомный резистор'),
  compensated('Компенсированная (ДГР)'),
  combined('Комбинированная (ДГР + резистор)');

  final String label;
  const Neutral(this.label);
}

enum LineKind { cable, overhead }

enum Zctype {
  ttnp('Кабельный ТТНП', 1.5),
  ftnp('Трёхтрансформаторный ФТНП', 1.25);

  final String label;
  final double kotsNb;
  const Zctype(this.label, this.kotsNb);
}

class OzzInput {
  Terminal terminal;
  Neutral neutral;
  double icPris; // собственный ёмкостный ток присоединения, А
  double icSumMin; // минимальный суммарный ёмкостный ток сети, А
  double kttnp; // коэффициент трансформации ТТНП
  bool withDelay; // ступень с выдержкой времени
  bool toSignal; // действие на сигнал
  double kots;
  double? kbr;
  double inbMax; // макс. первичный небаланс ТТНП/ФТНП, А
  Zctype zct;
  LineKind lineKind;
  double ir; // активный ток резистора, А
  double? rn; // сопротивление резистора, Ом (для низкоомного)
  double unomKv;
  double nu; // степень расстройки ДГР
  double d; // коэффициент успокоения

  OzzInput({
    required this.terminal,
    required this.neutral,
    required this.icPris,
    required this.icSumMin,
    required this.kttnp,
    this.withDelay = true,
    this.toSignal = true,
    this.kots = 1.2,
    this.kbr,
    this.inbMax = 0,
    this.zct = Zctype.ttnp,
    this.lineKind = LineKind.cable,
    this.ir = 0,
    this.rn,
    this.unomKv = 10,
    this.nu = 0.05,
    this.d = 0.05,
  });

  double get kbrDefault => switch (neutral) {
        Neutral.isolated || Neutral.compensated || Neutral.combined =>
          withDelay ? 2.0 : 3.3,
        Neutral.highR => 1.5,
        Neutral.lowR => 1.2,
      };

  String get kbrHint => switch (neutral) {
        Neutral.isolated || Neutral.compensated || Neutral.combined =>
          withDelay ? '2,0–2,1 (с выдержкой)' : '3,3–4,2 (без выдержки)',
        Neutral.highR => '1–1,5',
        Neutral.lowR => '1,2',
      };
}

CalcResult calcOzz(OzzInput i) {
  final t = i.terminal;
  final r = CalcResult('ОЗЗ по 3I0 — ${i.neutral.label} (${t.name})');
  const src = 'МУ п. 3.15.6';
  final kbr = i.kbr ?? i.kbrDefault;
  final conds = <double>[];
  final lowR = i.neutral == Neutral.lowR;

  if (lowR) {
    final ir = (i.rn != null && i.rn! > 0)
        ? i.unomKv * 1000 / (math.sqrt(3) * i.rn!)
        : i.ir;
    i.ir = ir;
    r.add(CalcLine('Ток резистора IR', '${fmt(ir, 1)} А',
        formula: 'IR = Uном/(√3·RN)', source: 'МУ (3.249)'));
    final c = 1.2 * 1.2 * i.icPris;
    conds.add(c);
    r.add(CalcLine('Отстройка от ICприс', '${fmt(c, 2)} А',
        formula: 'Iозз2 = kотс·kбр·ICприс = 1,2·1,2·${fmt(i.icPris, 2)}',
        source: 'МУ (3.250)'));
    if (i.inbMax > 0) {
      final c2 = 1.15 * i.inbMax;
      conds.add(c2);
      r.add(CalcLine('Отстройка от небаланса ФТНП', '${fmt(c2, 2)} А',
          formula: 'Iозз2 = kн·Iнб = 1,15·${fmt(i.inbMax, 2)}; Iнб = 1·0,1·Iкз.макс',
          source: 'МУ (3.251)–(3.252)'));
    }
  } else {
    if (i.neutral == Neutral.isolated) {
      final ratio = i.icPris > 0 ? i.icSumMin / i.icPris : double.infinity;
      final need = i.withDelay ? 3.0 : 5.0;
      r.add(CalcLine('Применимость ненаправленной ОЗЗ', 'ICΣ/ICприс = ${fmt(ratio, 1)}',
          formula: 'нужно ≥ ${i.withDelay ? '3–5' : '5–10'} (${i.withDelay ? 'с выдержкой' : 'без выдержки'})',
          source: 'МУ п. 3.15.6.1',
          status: ratio >= need ? Status.ok : Status.warn));
      if (ratio < need) {
        r.warn(t.hasDirectionalOzz
            ? 'Ненаправленная ОЗЗ может быть неселективна: рассмотрите направленную (РНМ НП) или по ВГ.'
            : 'Ненаправленная ОЗЗ может быть неселективна; в Лютике нет РНМ НП — рассмотрите ОЗЗ по ВГ или централизованную («Геум-И»).');
      }
    }
    final c1 = i.kots * kbr * i.icPris;
    conds.add(c1);
    r.add(CalcLine('Отстройка от собственного ёмкостного тока', '${fmt(c1, 2)} А',
        formula:
            'Iозз = kотс·kбр·ICприс = ${fmt(i.kots)}·${fmt(kbr)}·${fmt(i.icPris, 2)} (kбр ${i.kbrHint})',
        source: '$src, (3.238)'));
    if (i.inbMax > 0) {
      final c2 = i.zct.kotsNb * i.inbMax;
      conds.add(c2);
      r.add(CalcLine('Отстройка от небаланса', '${fmt(c2, 2)} А',
          formula: 'Iозз = kотс·Iнб = ${fmt(i.zct.kotsNb)}·${fmt(i.inbMax, 2)} (${i.zct.label})',
          source: '$src, (3.239)'));
      if (i.toSignal &&
          (i.neutral == Neutral.isolated || i.neutral == Neutral.highR)) {
        final c3 = 1.2 * i.icPris + i.zct.kotsNb * i.inbMax;
        conds.add(c3);
        r.add(CalcLine('Внешнее ОЗЗ + макс. небаланс (на сигнал)', '${fmt(c3, 2)} А',
            formula: 'Iозз = 1,2·ICприс + ${fmt(i.zct.kotsNb)}·Iнб',
            source: '$src, (3.240)'));
      }
    }
  }

  final stage = lowR ? t.iozz2 : t.iozz1;
  var prim = conds.reduce(math.max);
  final minPrim = stage.min * i.kttnp;
  if (prim < minPrim) {
    r.add(CalcLine('Меньше минимальной уставки', '${fmt(prim, 2)} < ${fmt(minPrim, 2)} А',
        formula: 'принимается Iозз = Iмин·kТТНП', source: 'МУ (3.242)'));
    prim = minPrim;
  }
  final sec = prim / i.kttnp;
  final set = stage.roundUp(sec);
  final setPrim = set * i.kttnp;
  r.add(CalcLine('Iозз первичный', '${fmt(prim, 2)} А'));
  r.add(CalcLine('Уставка ${stage.name}', '${fmt(set, 3)} А',
      formula: 'вторичный ${fmt(sec, 4)} А при kТТНП = ${fmt(i.kttnp, 1)}, округлено вверх'));
  r.add(stage.check(set));

  // Чувствительность
  final double req;
  final double num;
  String f;
  switch (i.neutral) {
    case Neutral.isolated:
      num = i.icSumMin - i.icPris;
      f = 'kч = (ICΣмин − ICприс)/Iозз = ${fmt(num, 2)} / ${fmt(setPrim, 2)}';
      req = i.lineKind == LineKind.cable ? 1.25 : 1.5;
    case Neutral.highR:
      num = math.sqrt(math.pow(i.icSumMin - i.icPris, 2) + i.ir * i.ir);
      f = 'kч = √((ICΣмин − ICприс)² + IR²)/Iозз = ${fmt(num, 2)} / ${fmt(setPrim, 2)}';
      req = 1.5;
    case Neutral.lowR:
      num = i.ir;
      f = 'kч = IR/Iозз2 = ${fmt(num, 1)} / ${fmt(setPrim, 2)}';
      req = 1.5;
    case Neutral.compensated:
    case Neutral.combined:
      num = math.sqrt(math.pow(i.nu * i.icSumMin - i.icPris, 2) +
          math.pow(i.d * i.icSumMin, 2) +
          (i.neutral == Neutral.combined ? i.ir * i.ir : 0));
      f = 'kч = √((ν·ICΣмин − ICприс)² + (d·ICΣмин)²${i.neutral == Neutral.combined ? ' + IR²' : ''})/Iозз';
      req = i.lineKind == LineKind.cable ? 1.25 : 1.5;
  }
  final kch = num / setPrim;
  r.add(kchLine('kч ОЗЗ', kch, req, f,
      lowR ? 'МУ (3.253)' : (i.neutral == Neutral.highR ? 'МУ (3.248)' : 'МУ (3.243)/(3.247)')));

  if (i.neutral == Neutral.compensated || i.neutral == Neutral.combined) {
    r.warn('В компенсированной сети ненаправленная ОЗЗ 50 Гц ограниченно применима: основной признак — ВГ 3I0 или направленная (МУ табл. 3.39). Формула (3.247) воспроизведена как в МУ.');
  }
  // Выдержки
  if (lowR) {
    r.add(const CalcLine('Тозз 2', 'tсз.рез + Δt',
        formula: 'выдержка резервной ступени от междуфазных КЗ + Δt; 0 с — только по проекту',
        source: 'МУ (3.254)'));
  } else if (i.toSignal) {
    r.add(const CalcLine('Тозз 1 (на сигнал)', '1–9 с',
        formula: 'отстройка от кратковременных ОЗЗ и феррорезонанса', source: 'МУ (3.244)'));
  } else {
    r.add(const CalcLine('Тозз на отключение', '0,5 с — резервная; 0 с — по безопасности',
        source: 'МУ (3.245)–(3.246)'));
  }
  if (t.hasUozz) {
    r.add(const CalcLine('Uозз 1 (контроль 3U0)', '15 В втор.',
        formula: 'при 100 В разомкнутого треугольника; уточнить по замерам небаланса',
        source: 'МУ (3.233)'));
  }
  return r;
}

/// Выбор режима нейтрали по ПУЭ 1.2.16 и подбор ДГР/резистора (справочно, общепринятая практика).
class NeutralAdvice {
  final double limit;
  final bool compensationRequired;
  final List<String> notes;
  final double dgrKva; // мощность ДГР, кВ·А
  final double rHigh; // высокоомный резистор, Ом (IR ≥ ICΣ)
  final double pHighKw;
  NeutralAdvice(this.limit, this.compensationRequired, this.notes, this.dgrKva,
      this.rHigh, this.pHighKw);
}

/// Порог компенсации ёмкостного тока по ПУЭ 1.2.16.
double compensationLimit(double ukv, {bool vlOnMetalPoles = false}) {
  if (ukv >= 35) return 10;
  if (vlOnMetalPoles) return 10;
  if (ukv <= 6) return 30;
  if (ukv <= 10) return 20;
  return 15; // 15–20 кВ
}

NeutralAdvice adviseNeutral(double icSum, double ukv,
    {bool vlOnMetalPoles = false, bool generators = false}) {
  final limit = generators ? 5.0 : compensationLimit(ukv, vlOnMetalPoles: vlOnMetalPoles);
  final need = icSum > limit;
  final uf = ukv * 1000 / math.sqrt(3);
  final dgr = 1.25 * icSum * ukv / math.sqrt(3); // кВ·А, Q = n·IC·Uном/√3, n = 1,25
  final rHigh = icSum > 0 ? uf / icSum : double.infinity; // IR = ICΣ
  final p = icSum > 0 ? uf * uf / rHigh / 1000 : 0.0;
  final notes = <String>[
    'ICΣ = ${fmt(icSum, 2)} А; порог компенсации по ПУЭ 1.2.16: ${fmt(limit, 0)} А.',
    if (need)
      'Требуется компенсация ёмкостного тока: ДГР (компенсированная или комбинированная нейтраль), допускается резистивное заземление.'
    else
      'Компенсация не обязательна: допустима изолированная нейтраль; для ограничения перенапряжений рекомендуется высокоомный резистор.',
    'ДГР: Q ≈ 1,25·ICΣ·Uном/√3 = ${fmt(dgr, 0)} кВ·А (с запасом на развитие сети), выбрать ближайший больший из ряда.',
    'Высокоомный резистор: R ≤ Uф/ICΣ = ${fmt(rHigh, 0)} Ом (IR ≥ ICΣ), P ≈ ${fmt(p, 1)} кВт.',
    'Низкоомный резистор: IR обычно 100–1000 А, ОЗЗ — на отключение (ТЗНП, МУ п. 3.15.6.5).',
    'Защиты ОЗЗ по режиму (МУ табл. 3.39): изолированная — ненаправленная 3I0, при недостатке kч — направленная/ВГ; '
        'ДГР — по ВГ 3I0 или направленная; резистор — токовая по 3I0.',
  ];
  return NeutralAdvice(limit, need, notes, dgr, rHigh, p);
}
