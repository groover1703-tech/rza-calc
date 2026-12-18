/// Проверка готовых уставок (чужого проекта): диапазоны, шаги, отстройка, kч, селективность.
library;

import 'calc_currents.dart';
import 'calc_ozz.dart';
import 'result.dart';
import 'terminals.dart';

class VerifyInput {
  Terminal terminal;
  double ktt;
  // ТО1
  double? ito1;
  double? ikz3MaxEnd;
  double? ikz3Install;
  // МТЗ
  double? imtz;
  double? tmtz;
  double? iworkMax;
  double kszp;
  bool vmb;
  double? ikz2MinEnd;
  double? ikz2MinReserve;
  double? tPrev; // наибольшая выдержка нижестоящих защит
  double? tNext; // выдержка вышестоящей защиты
  double dt;
  // ОЗЗ
  double? iozz;
  double? kttnp;
  double? icPris;
  double? icSumMin;
  Neutral neutral;
  bool ozzWithDelay;

  VerifyInput({
    required this.terminal,
    required this.ktt,
    this.ito1,
    this.ikz3MaxEnd,
    this.ikz3Install,
    this.imtz,
    this.tmtz,
    this.iworkMax,
    this.kszp = 1.3,
    this.vmb = false,
    this.ikz2MinEnd,
    this.ikz2MinReserve,
    this.tPrev,
    this.tNext,
    this.dt = 0.3,
    this.iozz,
    this.kttnp,
    this.icPris,
    this.icSumMin,
    this.neutral = Neutral.isolated,
    this.ozzWithDelay = true,
  });
}

CalcResult verify(VerifyInput v) {
  final t = v.terminal;
  final r = CalcResult('Проверка уставок — ${t.name}');
  if (v.ito1 != null) {
    r.add(t.ito1.check(v.ito1!));
    final p = v.ito1! * v.ktt;
    if (v.ikz3MaxEnd != null) {
      final need = 1.2 * v.ikz3MaxEnd!;
      r.add(CalcLine('ТО1: отстройка от КЗ в конце линии',
          p >= need ? 'выполнена' : 'НЕ выполнена',
          formula: 'Iто1·kТТ = ${fmt(p, 0)} А; нужно ≥ 1,2·I(3)кз.макс = ${fmt(need, 0)} А (kотс 1,1 — только с обоснованием)',
          source: 'МУ (3.2)',
          status: p >= need ? Status.ok : (p >= 1.1 * v.ikz3MaxEnd! ? Status.warn : Status.error)));
    }
    if (v.ikz3Install != null) {
      r.add(kchLine('ТО1: kч в месте установки', v.ikz3Install! / p, 1.2,
          'kч = I(3)кз / Iто1', 'МУ (3.4)'));
    }
  }
  if (v.imtz != null) {
    r.add(t.imtz.check(v.imtz!));
    final p = v.imtz! * v.ktt;
    if (v.iworkMax != null) {
      final need = v.vmb
          ? 1.1 / t.kv * v.iworkMax!
          : 1.1 * v.kszp / t.kv * v.iworkMax!;
      r.add(CalcLine('МТЗ: отстройка от рабочего тока',
          p >= need - 1e-6 ? 'выполнена' : 'НЕ выполнена',
          formula: v.vmb
              ? 'нужно ≥ kотс/kв·Iраб.макс = ${fmt(need, 1)} А (ВМБ); задано ${fmt(p, 1)} А'
              : 'нужно ≥ kотс·kсзп/kв·Iраб.макс = ${fmt(need, 1)} А; задано ${fmt(p, 1)} А',
          source: v.vmb ? 'МУ (3.35)' : 'МУ (3.27)',
          status: p >= need - 1e-6 ? Status.ok : Status.error));
    }
    if (v.ikz2MinEnd != null) {
      r.add(kchLine('МТЗ: kч основная зона', v.ikz2MinEnd! / p, 1.5,
          'kч = I(2)кз.мин / Iмтз', 'МУ (3.31)'));
    }
    if (v.ikz2MinReserve != null) {
      r.add(kchLine('МТЗ: kч зона резервирования', v.ikz2MinReserve! / p, 1.2,
          'kч = I(2)кз.мин.рез / Iмтз', 'МУ (3.32)'));
    }
  }
  if (v.tmtz != null) {
    r.add(t.tmtz.check(v.tmtz!));
    if (v.tPrev != null) {
      final d = v.tmtz! - v.tPrev!;
      r.add(CalcLine('Селективность с нижестоящей защитой', 'Δt = ${fmt(d)} с',
          formula: 'нужно ≥ ${fmt(v.dt)} с (табл. 3.3)',
          source: 'МУ (3.33)',
          status: d >= v.dt - 1e-9 ? Status.ok : (d >= 0.2 ? Status.warn : Status.error)));
    }
    if (v.tNext != null) {
      final d = v.tNext! - v.tmtz!;
      r.add(CalcLine('Селективность с вышестоящей защитой', 'Δt = ${fmt(d)} с',
          formula: 'нужно ≥ ${fmt(v.dt)} с',
          source: 'МУ табл. 3.3',
          status: d >= v.dt - 1e-9 ? Status.ok : (d >= 0.2 ? Status.warn : Status.error)));
    }
    if (v.tmtz! > 1.5) {
      r.add(const CalcLine('Ускорение МТЗ при включении', 'должно быть введено',
          formula: 'выдержка > 1,5 с', source: 'МУ п. 3.8.3', status: Status.warn));
    }
  }
  if (v.iozz != null) {
    r.add(t.iozz1.check(v.iozz!));
    if (v.kttnp != null && v.icPris != null) {
      final p = v.iozz! * v.kttnp!;
      final kbr = switch (v.neutral) {
        Neutral.highR => 1.0,
        Neutral.lowR => 1.2,
        _ => v.ozzWithDelay ? 2.0 : 3.3,
      };
      final need = 1.2 * kbr * v.icPris!;
      r.add(CalcLine('ОЗЗ: отстройка от собственного ёмкостного тока',
          p >= need - 1e-6 ? 'выполнена' : 'НЕ выполнена',
          formula: 'Iозз·kТТНП = ${fmt(p, 2)} А; нужно ≥ 1,2·${fmt(kbr)}·ICприс = ${fmt(need, 2)} А',
          source: 'МУ (3.238)',
          status: p >= need - 1e-6 ? Status.ok : Status.error));
      if (v.icSumMin != null && v.neutral == Neutral.isolated) {
        r.add(kchLine('ОЗЗ: kч', (v.icSumMin! - v.icPris!) / p, 1.25,
            'kч = (ICΣмин − ICприс)/Iозз', 'МУ (3.243)'));
      }
    }
  }
  if (r.lines.isEmpty) {
    r.add(const CalcLine('Нет данных', 'введите хотя бы одну уставку'));
  }
  return r;
}
