import 'package:flutter_test/flutter_test.dart';
import 'package:rza_calc/core/findings.dart';
import 'package:rza_calc/core/offline_check.dart';

void main() {
  test('уставки: диапазон и шаг', () {
    final r = offlineSettings([
      'Терминал Алтей-01\nIмтз 1 ток срабатывания 5,015 А\nТмтз 1 0,8 с\nIто 1 200 А\nIозз 1 0,16 А'
    ], 'a.pdf');
    expect(r.summary, contains('Алтей-01'));
    expect(r.findings.where((f) => f.severity == Severity.error).length, 1); // Iто 1 = 200 > 180
    expect(r.findings.where((f) => f.severity == Severity.warning).length, 1); // 5,015
  });

  test('уставки: Тто 1 у Лютика', () {
    final r = offlineSettings(['Лютик-1\nТто 1 0,1 с'], 'b.pdf');
    expect(r.findings.single.problem, contains('нет уставки'));
  });

  test('без текста', () {
    final r = offlineScheme([''], 'c.pdf');
    expect(r.summary, contains('нет текстового слоя'));
  });

  test('схема: несуществующая клемма', () {
    final r = offlineScheme(['Лютик-плюс БЗП X4:16 X8:2 X5:3'], 'd.pdf');
    expect(r.findings.length, 1);
    expect(r.findings.first.location, contains('X4:16'));
  });
}
