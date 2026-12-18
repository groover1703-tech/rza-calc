import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rza_calc/core/findings.dart';

void main() {
  test('docx собирается', () {
    final r = Report(
      title: 'Отчёт о проверке схемы',
      fileName: 'test.pdf',
      summary: 'Проверено 3 листа.',
      findings: const [
        Finding(severity: Severity.error, location: 'Лист 3, X10:1–4', problem: 'Порядок RS-485 <A,B> перепутан', fix: 'G, B, A, R', basis: 'РЭ Алтей-01, разд. 3'),
        Finding(severity: Severity.note, location: 'Штамп', problem: 'Нет даты', fix: 'Заполнить', basis: 'ГОСТ 21.101'),
      ],
      notes: ['Лист 5 не читается'],
    );
    final b = buildDocx(r);
    expect(b.length, greaterThan(1000));
    final out = Platform.environment['DOCX_OUT'];
    if (out != null) File(out).writeAsBytesSync(b);
  });
}
