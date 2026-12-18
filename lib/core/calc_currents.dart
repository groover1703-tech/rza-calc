/// Расчёт ТО1, ТО2 и МТЗ линии 6–35 кВ по методике МТ (ред. 15.11.2026), разд. 3.3–3.8.
/// Все токи на входе первичные, А. Уставки терминала — вторичные, А.
library;

import 'dart:math' as math;

import 'result.dart';
import 'terminals.dart';

/// Требуемые kч (ПУЭ / Приказ 546). Для Приказа 546 достаточно > 0,9·kч.баз.
CalcLine kchLine(String title, double kch, double required, String formula,
    String source) {
  final Status st;
  String note = 'треб. ≥ ${fmt(required)} (ПУЭ)';
  if (kch >= required - 1e-9) {
    st = Status.ok;
  } else if (kch > 0.9 * required) {
    st = Status.warn;
    note += '; по Приказу 546 допустимо > ${fmt(0.9 * required)}';
  } else {
    st = Status.error;
  }
  return CalcLine(title, fmt(kch), formula: '$formula; $note',
      source: source, status: st);
}

double toSecondary(double primary, double ktt) => primary / ktt;

/// Режим отстройки ТО1 от броска тока намагничивания (БТН), (3.3).
enum BtnMode {
  instantFast('tсумм < 0,1 с, по мгновенным значениям', 5.5),
  rmsFast('tсумм < 0,1 с, по действующим значениям', 3.5),
  delayed('tсумм ≥ 0,1 с', 2.5);

  final String label;
  final double kbtnDefault;
  const BtnMode(this.label, this.kbtnDefault);
}

class To1Input {
  Terminal terminal;
  double ktt; // Iперв/Iвтор
  double ikz3MaxPoint; // I(3)кз.макс в расчётной точке, А
  double sumItr; // ΣIном.тр, А
  double ikz3Install; // I(3)кз в месте установки, А
  double kots;
  BtnMode btnMode;
  double? kbtn;
  bool harmonicBlock; // блокировка по 2-й гармонике снимает (3.3)
  bool btnByTime; // отстройка от БТН выдержкой времени
  bool directional;

  To1Input({
    required this.terminal,
    required this.ktt,
    required this.ikz3MaxPoint,
    required this.sumItr,
    required this.ikz3Install,
    this.kots = 1.2,
    this.btnMode = BtnMode.rmsFast,
    this.kbtn,
    this.harmonicBlock = false,
    this.btnByTime = false,
    this.directional = false,
  });
}

CalcResult calcTo1(To1Input i) {
  final r = CalcResult('ТО1 — токовая отсечка без выдержки (${i.terminal.name})');
  const src = 'МУ п. 3.4';
  final c1 = i.kots * i.ikz3MaxPoint;
  r.add(CalcLine('Отстройка от КЗ в расчётной точке', '${fmt(c1, 1)} А',
      formula:
          'Iто1 = kотс·I(3)кз.макс = ${fmt(i.kots)}·${fmt(i.ikz3MaxPoint, 0)}',
      source: '$src, (3.2)'));
  var c2 = 0.0;
  final kbtn = i.kbtn ?? i.btnMode.kbtnDefault;
  if (i.harmonicBlock) {
    r.add(const CalcLine('Отстройка от БТН', 'не требуется',
        formula: 'введена блокировка по 2-й гармонике (ИПБ Iф)',
        source: '$src, (3.3)'));
  } else if (i.btnByTime && i.terminal.tto1 != null) {
    r.add(const CalcLine('Отстройка от БТН', 'выдержкой времени Тто1 ≥ 0,1 с',
        source: '$src, (3.6)'));
  } else {
    c2 = kbtn * i.sumItr;
    r.add(CalcLine('Отстройка от БТН', '${fmt(c2, 1)} А',
        formula:
            'Iто1 = kбтн·ΣIном.тр = ${fmt(kbtn, 1)}·${fmt(i.sumItr, 1)} (${i.btnMode.label})',
        source: '$src, (3.3)'));
  }
  final prim = math.max(c1, c2);
  final sec = toSecondary(prim, i.ktt);
  final rng = i.terminal.ito1;
  final set = rng.roundUp(sec);
  r.add(CalcLine('Iто1 первичный (max условий)', '${fmt(prim, 1)} А'));
  r.add(CalcLine('Iто1 вторичный расчётный', '${fmt(sec, 3)} А',
      formula: 'Iперв / kТТ = ${fmt(prim, 1)} / ${fmt(i.ktt, 1)}',
      source: 'МУ п. 2.1'));
  r.add(CalcLine('Уставка Iто 1', '${fmt(set, 2)} А',
      formula: 'округление вверх до шага ${fmt(rng.step, 3)}',
      status: Status.info));
  r.add(rng.check(set));
  final setPrim = set * i.ktt;
  r.add(kchLine('kч ТО1 (3ф КЗ в месте установки)', i.ikz3Install / setPrim,
      1.2, 'kч = I(3)кз / Iто1 = ${fmt(i.ikz3Install, 0)} / ${fmt(setPrim, 0)}',
      '$src, (3.4)'));
  // Выдержка времени
  final tto1 = i.terminal.tto1;
  if (tto1 == null) {
    r.add(const CalcLine('Тто1', 'нет уставки (Лютик)',
        formula:
            'отстройка от БТН только током; если невозможно — вывести ТО1 или применить ТО2',
        source: 'МУ п. 3.4, ст. 5'));
  } else {
    var t = 0.0;
    var why = 'без выдержки (3.5)';
    if (i.btnByTime && !i.harmonicBlock) {
      t = 0.1;
      why = 'отстройка от БТН временем (3.6)';
    }
    if (i.directional && t < 0.02) {
      t = 0.02;
      why = 'контроль направления (3.24)';
    }
    r.add(CalcLine('Уставка Тто 1', '${fmt(t)} с', formula: why, source: src));
  }
  if (i.ikz3Install / setPrim < 1.2) {
    r.warn('ТО1 не проходит по ПУЭ 3.2.26 как дополнительная защита. '
        'Может оставаться доп. быстродействующей ступенью, если не нарушает селективность (МУ стр. 33).');
  }
  return r;
}

class To2Input {
  Terminal terminal;
  double ktt;
  double kns;
  double kr;
  double sumItoPrev; // Σ Iто предыдущих (наибольшая геом. сумма), А
  double sumIworkOther; // Σ Iраб.макс остальных N−n, А
  double? ikz3BehindTr; // I(3)кз.макс за трансформатором, приведённый, А
  double kotsTr;
  double tPrev; // выдержка согласуемой ступени ТО, с
  double dt;
  double ikz2MinEnd; // I(2)кз.мин в конце линии, А
  double? ikz2MinReserve; // I(2)кз.мин в конце зоны резервирования, А
  bool hasReserveStage; // резервная ступень с kч 1,5 → треб. 1,3
  bool directional;

  To2Input({
    required this.terminal,
    required this.ktt,
    this.kns = 1.1,
    this.kr = 1.0,
    required this.sumItoPrev,
    this.sumIworkOther = 0,
    this.ikz3BehindTr,
    this.kotsTr = 1.1,
    this.tPrev = 0,
    this.dt = 0.3,
    required this.ikz2MinEnd,
    this.ikz2MinReserve,
    this.hasReserveStage = true,
    this.directional = false,
  });
}

CalcResult calcTo2(To2Input i) {
  final r = CalcResult('ТО2 — токовая отсечка с выдержкой (${i.terminal.name})');
  const src = 'МУ п. 3.6';
  final c1 = i.kns * i.kr * (i.sumItoPrev + i.sumIworkOther);
  r.add(CalcLine('Согласование с ТО предыдущего элемента', '${fmt(c1, 1)} А',
      formula:
          'Iто2 = kнс·kр·(ΣIто.пред + ΣIраб) = ${fmt(i.kns)}·${fmt(i.kr)}·(${fmt(i.sumItoPrev, 1)} + ${fmt(i.sumIworkOther, 1)})',
      source: '$src, (3.17)'));
  var c2 = 0.0;
  if (i.ikz3BehindTr != null && i.ikz3BehindTr! > 0) {
    c2 = i.kotsTr * i.ikz3BehindTr!;
    r.add(CalcLine('Отстройка от КЗ за трансформатором', '${fmt(c2, 1)} А',
        formula: 'Iто2 = kотс·I(3)кз.макс = ${fmt(i.kotsTr)}·${fmt(i.ikz3BehindTr!, 0)}',
        source: '$src, (3.18)'));
  }
  final prim = math.max(c1, c2);
  final sec = toSecondary(prim, i.ktt);
  final rng = i.terminal.ito2;
  final set = rng.roundUp(sec);
  r.add(CalcLine('Iто2 первичный (max условий)', '${fmt(prim, 1)} А'));
  r.add(CalcLine('Уставка Iто 2', '${fmt(set, 2)} А',
      formula: 'вторичный ${fmt(sec, 3)} А, округлено вверх'));
  r.add(rng.check(set));
  final setPrim = set * i.ktt;
  final req = i.hasReserveStage ? 1.3 : 1.5;
  r.add(kchLine('kч ТО2 основная (2ф КЗ в конце линии)', i.ikz2MinEnd / setPrim,
      req, 'kч = I(2)кз.мин / Iто2 = ${fmt(i.ikz2MinEnd, 0)} / ${fmt(setPrim, 0)}',
      '$src, (3.19)'));
  if (i.ikz2MinReserve != null && i.ikz2MinReserve! > 0) {
    r.add(kchLine('kч ТО2 резервная', i.ikz2MinReserve! / setPrim, 1.2,
        'kч = I(2)кз.мин.рез / Iто2', '$src, (3.20)'));
  }
  var t = c2 > c1 ? i.dt : i.tPrev + i.dt;
  var why = c2 > c1
      ? 'Тто2 = Δt (быстродействующая защита тр-ра), (3.22)'
      : 'Тто2 = tто.пред + Δt = ${fmt(i.tPrev)} + ${fmt(i.dt)}, (3.21)';
  if (i.directional && t < 0.02) {
    t = 0.02;
    why = 'контроль направления (3.25)';
  }
  final trng = i.terminal.tto2;
  final tset = trng.roundUp(t);
  r.add(CalcLine('Уставка Тто 2', '${fmt(tset)} с', formula: why, source: src));
  r.add(trng.check(tset));
  r.warn('При ответвительных трансформаторах с предохранителями проверьте согласование с ВТХ вставок (Тто2 = tпл + Δt, (3.23)).');
  return r;
}

/// Коэффициенты самозапуска по МУ стр. 42–43.
const kszpPresets = <String, double>{
  'Бытовая нагрузка (1,2–1,3)': 1.3,
  'Городские сети (1,1–1,3)': 1.3,
  'Обобщённая промышленная, ЭД 0,4 кВ (2,9)': 2.9,
  'Задать вручную / расчёт по ЭД > 1 кВ': 0,
};

class MtzInput {
  Terminal terminal;
  double ktt;
  double iworkMax;
  double kszp;
  double kots;
  bool vmb; // пуск по напряжению
  // (3.28) пуск/самозапуск ВВ ЭД
  double? iworkConst;
  double? iSzpSum;
  // (3.29) согласование
  double kns;
  double kr;
  double sumImtzPrev;
  double sumIworkOther;
  double tPrev;
  double dt;
  double ikz2MinEnd;
  double? ikz2MinReserve;
  bool hasReserveStage;

  MtzInput({
    required this.terminal,
    required this.ktt,
    required this.iworkMax,
    this.kszp = 1.3,
    this.kots = 1.1,
    this.vmb = false,
    this.iworkConst,
    this.iSzpSum,
    this.kns = 1.1,
    this.kr = 1.0,
    this.sumImtzPrev = 0,
    this.sumIworkOther = 0,
    this.tPrev = 0,
    this.dt = 0.3,
    required this.ikz2MinEnd,
    this.ikz2MinReserve,
    this.hasReserveStage = false,
  });
}

CalcResult calcMtz(MtzInput i) {
  final t = i.terminal;
  final r = CalcResult('МТЗ (${t.name})');
  const src = 'МУ п. 3.8.2';
  final kv = t.kv;
  final conds = <double>[];
  if (i.vmb && !t.hasVmb) {
    r.warn('${t.name} не имеет пуска МТЗ по напряжению (ВМБ) — расчёт выполнен без ВМБ.');
    i.vmb = false;
  }
  if (!i.vmb) {
    final c1 = i.kots * i.kszp / kv * i.iworkMax;
    conds.add(c1);
    r.add(CalcLine('Отстройка от Iраб.макс с самозапуском', '${fmt(c1, 1)} А',
        formula:
            'Iмтз = kотс·kсзп/kв·Iраб.макс = ${fmt(i.kots)}·${fmt(i.kszp)}/${fmt(kv)}·${fmt(i.iworkMax, 1)}',
        source: '$src, (3.27)'));
    if (i.iworkConst != null && i.iSzpSum != null && i.iSzpSum! > 0) {
      final c2 = i.kots / kv * (i.iworkConst! + i.iSzpSum!);
      conds.add(c2);
      r.add(CalcLine('Отстройка от пуска/самозапуска ВВ ЭД', '${fmt(c2, 1)} А',
          formula:
              'Iмтз = kотс/kв·(Iраб.пост + IΣсзп) = ${fmt(i.kots)}/${fmt(kv)}·(${fmt(i.iworkConst!, 1)} + ${fmt(i.iSzpSum!, 1)})',
          source: '$src, (3.28)'));
    }
  } else {
    final c5 = i.kots / kv * i.iworkMax;
    conds.add(c5);
    r.add(CalcLine('Отстройка от Iраб.макс (с ВМБ)', '${fmt(c5, 1)} А',
        formula: 'Iмтз = kотс/kв·Iраб.макс = ${fmt(i.kots)}/${fmt(kv)}·${fmt(i.iworkMax, 1)}',
        source: 'МУ п. 3.8.5, (3.35)'));
  }
  if (i.sumImtzPrev > 0) {
    final c3 = i.kns * i.kr * (i.sumImtzPrev + i.sumIworkOther);
    conds.add(c3);
    r.add(CalcLine('Согласование с МТЗ предыдущих элементов', '${fmt(c3, 1)} А',
        formula:
            'Iмтз = kнс·kр·(ΣIмтз.пред + ΣIраб) = ${fmt(i.kns)}·${fmt(i.kr)}·(${fmt(i.sumImtzPrev, 1)} + ${fmt(i.sumIworkOther, 1)})',
        source: '$src, (3.29)'));
  }
  final prim = conds.reduce(math.max);
  final sec = toSecondary(prim, i.ktt);
  final rng = t.imtz;
  final set = rng.roundUp(sec);
  r.add(CalcLine('Iмтз первичный (max условий)', '${fmt(prim, 1)} А'));
  r.add(CalcLine('Уставка Iмтз', '${fmt(set, 2)} А',
      formula: 'вторичный ${fmt(sec, 3)} А, округлено вверх; kТТ = ${fmt(i.ktt, 1)}'));
  r.add(rng.check(set));
  final setPrim = set * i.ktt;
  final req = i.hasReserveStage ? 1.3 : 1.5;
  final kch = i.ikz2MinEnd / setPrim;
  r.add(kchLine('kч МТЗ основная зона (2ф КЗ в конце)', kch, req,
      'kч = I(2)кз.мин / Iмтз = ${fmt(i.ikz2MinEnd, 0)} / ${fmt(setPrim, 0)}',
      'МУ (3.31)'));
  if (i.ikz2MinReserve != null && i.ikz2MinReserve! > 0) {
    final kr = i.ikz2MinReserve! / setPrim;
    r.add(kchLine('kч МТЗ зона резервирования', kr, 1.2,
        'kч = I(2)кз.мин.рез / Iмтз = ${fmt(i.ikz2MinReserve!, 0)} / ${fmt(setPrim, 0)}',
        'МУ (3.32)'));
    if (kr < 1.2) {
      r.warn('Дальнее резервирование не обеспечено. ПУЭ 3.2.17 допускает не резервировать КЗ за трансформаторами; '
          'для повышения чувствительности можно применить ВМБ (п. 3.8.5).');
    }
  }
  if (kch < req && !i.vmb && t.hasVmb) {
    r.warn('Чувствительность недостаточна — рассмотрите пуск по напряжению (ВМБ), тогда kсзп не учитывается (3.35).');
  }
  final tm = i.tPrev + i.dt;
  final trng = t.tmtz;
  final tset = trng.roundUp(tm);
  r.add(CalcLine('Уставка Тмтз', '${fmt(tset)} с',
      formula: 'Тмтз = tмтз.пред + Δt = ${fmt(i.tPrev)} + ${fmt(i.dt)}',
      source: 'МУ (3.33)'));
  r.add(trng.check(tset));
  if (tset > 1.5) {
    r.add(CalcLine('Ускорение при включении', 'рекомендуется',
        formula: 'выдержка МТЗ > 1,5 с; Тумтз ≈ 0,1 с',
        source: 'МУ п. 3.8.3, ПУЭ 3.3.4',
        status: Status.warn));
  }
  return r;
}

/// Зависимые времятоковые характеристики, табл. 3.10 [МУ].
enum Vth {
  ni(0, 'Нормально инверсная (IEC)'),
  vi(1, 'Сильно инверсная (IEC)'),
  ei(2, 'Чрезвычайно инверсная (IEC)'),
  rtv(3, 'Крутая (аналог РТВ-1)'),
  rt80(4, 'Пологая (аналог РТ-80)'),
  ri(5, 'RI');

  final int code;
  final String label;
  const Vth(this.code, this.label);

  bool get hasK => this != rtv && this != rt80;
}

/// Время срабатывания по ВТХ. Для RI используется стандартная форма 0,339 − 0,236/(I/Iмтз):
/// в МУ (3.46) напечатано 0,236·I/Iмтз — вероятная опечатка (см. свод правил).
double vthTime(Vth v, double m, double k, double tAdd) {
  if (m <= 1) return double.infinity;
  final t = switch (v) {
    Vth.ni => 0.14 * k / (math.pow(m, 0.02) - 1),
    Vth.vi => 13.5 * k / (m - 1),
    Vth.ei => 80 * k / (m * m - 1),
    Vth.rtv => 1 / (30 * math.pow(m - 1, 3)),
    Vth.rt80 => 1 / (20 * math.pow((m - 1) / 6, 1.8)),
    Vth.ri => k / (0.339 - 0.236 / m),
  };
  return t + tAdd;
}

/// kвтх по требуемому времени T при кратности m, табл. 3.11 [МУ].
double? vthK(Vth v, double m, double tReq, double tAdd) {
  if (m <= 1) return null;
  final dt = tReq - tAdd;
  return switch (v) {
    Vth.ni => dt * (math.pow(m, 0.02) - 1) / 0.14,
    Vth.vi => dt * (m - 1) / 13.5,
    Vth.ei => dt * (m * m - 1) / 80,
    Vth.ri => dt * (0.339 - 0.236 / m),
    _ => null,
  };
}
