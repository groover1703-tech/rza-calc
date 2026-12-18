import 'package:flutter_test/flutter_test.dart';
import 'package:rza_calc/core/cables.dart';
import 'package:rza_calc/core/calc_currents.dart';
import 'package:rza_calc/core/calc_ozz.dart';
import 'package:rza_calc/core/result.dart';
import 'package:rza_calc/core/terminals.dart';
import 'package:rza_calc/core/verify.dart';

CalcLine line(CalcResult r, String startsWith) =>
    r.lines.firstWhere((l) => l.title.startsWith(startsWith));

void main() {
  final altey = terminalById('altey01');
  final lyutik = terminalById('lyutik');

  test('округление уставки вверх до шага', () {
    expect(altey.imtz.roundUp(5.0175), 5.02);
    expect(altey.iozz1.roundUp(0.16), 0.16);
    expect(altey.iozz1.roundUp(0.1601), 0.17);
    expect(altey.imtz.check(130).status, Status.error);
    expect(altey.imtz.check(5.015).status, Status.warn);
  });

  test('МТЗ по (3.27) и kч по (3.31)', () {
    final r = calcMtz(MtzInput(
        terminal: altey, ktt: 60, iworkMax: 200, kszp: 1.3, ikz2MinEnd: 2000, tPrev: 0.5));
    // 1,1·1,3/0,95·200 = 301,05 А → 5,0175 А втор → 5,02
    expect(line(r, 'Уставка Iмтз').value, '5,02 А');
    expect(line(r, 'kч МТЗ основная').status, Status.ok);
    expect(line(r, 'Уставка Тмтз').value, '0,8 с');
  });

  test('МТЗ с ВМБ без kсзп (3.35)', () {
    final r = calcMtz(MtzInput(
        terminal: altey, ktt: 60, iworkMax: 200, kszp: 2.9, vmb: true, ikz2MinEnd: 2000));
    // 1,1/0,95·200 = 231,58 → 3,8596 → 3,86
    expect(line(r, 'Уставка Iмтз').value, '3,86 А');
  });

  test('МТЗ: у Лютика нет ВМБ', () {
    final r = calcMtz(MtzInput(
        terminal: lyutik, ktt: 60, iworkMax: 200, kszp: 1.3, vmb: true, ikz2MinEnd: 2000));
    expect(r.warnings.any((w) => w.contains('ВМБ')), isTrue);
    expect(line(r, 'Уставка Iмтз').value, '5,02 А');
  });

  test('МТЗ: недостаточная чувствительность', () {
    final r = calcMtz(MtzInput(
        terminal: altey, ktt: 60, iworkMax: 200, kszp: 1.3, ikz2MinEnd: 400));
    expect(line(r, 'kч МТЗ основная').status, Status.error);
  });

  test('ТО1: max из (3.2) и (3.3), kч (3.4)', () {
    final r = calcTo1(To1Input(
        terminal: altey,
        ktt: 60,
        ikz3MaxPoint: 3000,
        sumItr: 200,
        ikz3Install: 8000,
        btnMode: BtnMode.rmsFast));
    // 1,2·3000 = 3600 > 3,5·200 = 700 → 60 А втор
    expect(line(r, 'Уставка Iто 1').value, '60 А');
    expect(line(r, 'kч ТО1').status, Status.ok);
  });

  test('ТО1 у Лютика без выдержки', () {
    final r = calcTo1(To1Input(
        terminal: lyutik, ktt: 60, ikz3MaxPoint: 3000, sumItr: 200, ikz3Install: 8000));
    expect(line(r, 'Тто1').value, contains('нет уставки'));
  });

  test('ТО2: согласование и выдержка', () {
    final r = calcTo2(To2Input(
        terminal: altey, ktt: 60, sumItoPrev: 1500, sumIworkOther: 100, tPrev: 0, ikz2MinEnd: 4000));
    // 1,1·1600 = 1760 → 29,333 → 29,34
    expect(line(r, 'Уставка Iто 2').value, '29,34 А');
    expect(line(r, 'Уставка Тто 2').value, '0,3 с');
  });

  test('ВТХ: время и обратный расчёт kвтх', () {
    final t = vthTime(Vth.ni, 2, 1, 0);
    expect(t, closeTo(10.03, 0.01));
    final k = vthK(Vth.ni, 2, t, 0)!;
    expect(k, closeTo(1, 1e-9));
    expect(vthTime(Vth.vi, 3, 0.5, 0), closeTo(3.375, 1e-9));
    expect(vthTime(Vth.ri, 2, 1, 0), closeTo(1 / (0.339 - 0.118), 1e-9));
  });

  test('ёмкостный ток кабеля с множителем 3', () {
    final c = defaultCables.firstWhere((c) => c.id == 'АПвП / ПвП_10.0_240.0');
    // √3·314,16·0,43e-6·10000 = 2,34 А/км
    expect(c.ic0, closeTo(2.34, 0.01));
    expect(Segment(c.id, 2, 1).current(defaultCables), closeTo(4.68, 0.02));
    expect(motorIc(0.1, 10), closeTo(0.544, 0.001));
  });

  test('ОЗЗ изолированная нейтраль', () {
    final r = calcOzz(OzzInput(
        terminal: altey, neutral: Neutral.isolated, icPris: 2, icSumMin: 20, kttnp: 30));
    // 1,2·2,0·2 = 4,8 А → 0,16 А
    expect(line(r, 'Уставка Iозз 1').value, '0,16 А');
    final k = line(r, 'kч ОЗЗ');
    expect(k.value, '3,75');
    expect(k.status, Status.ok);
  });

  test('ОЗЗ: малое отношение ICΣ/ICприс — предупреждение', () {
    final r = calcOzz(OzzInput(
        terminal: lyutik, neutral: Neutral.isolated, icPris: 5, icSumMin: 10, kttnp: 30));
    expect(r.warnings.any((w) => w.contains('неселективна')), isTrue);
    expect(line(r, 'kч ОЗЗ').status, Status.error);
  });

  test('ОЗЗ низкоомный резистор', () {
    final r = calcOzz(OzzInput(
        terminal: altey, neutral: Neutral.lowR, icPris: 3, icSumMin: 30, kttnp: 50, rn: 57.7, unomKv: 10));
    // IR = 10000/(√3·57,7) ≈ 100 А; Iозз2 = 1,44·3 = 4,32 А → 0,0864 → минимум 0,1·50 = 5 А
    expect(line(r, 'Ток резистора').value, '100,1 А');
    expect(line(r, 'Уставка Iозз 2').value, '0,1 А');
    expect(line(r, 'kч ОЗЗ').status, Status.ok);
  });

  test('выбор нейтрали по ПУЭ 1.2.16', () {
    expect(adviseNeutral(25, 10).compensationRequired, isTrue);
    expect(adviseNeutral(25, 6).compensationRequired, isFalse);
    expect(adviseNeutral(12, 35).compensationRequired, isTrue);
    expect(adviseNeutral(12, 10, vlOnMetalPoles: true).compensationRequired, isTrue);
    expect(adviseNeutral(20, 10).dgrKva, closeTo(144.3, 0.1));
  });

  test('проверка чужих уставок', () {
    final r = verify(VerifyInput(
        terminal: altey,
        ktt: 60,
        imtz: 4,
        tmtz: 0.6,
        iworkMax: 200,
        kszp: 1.3,
        ikz2MinEnd: 2000,
        tPrev: 0.5));
    expect(line(r, 'МТЗ: отстройка').status, Status.error); // 240 < 301
    expect(line(r, 'Селективность с нижестоящей').status, Status.error); // Δt 0,1
  });
}
