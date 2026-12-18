/// Офлайн-проверка по правилам (без ИИ и интернета) по тексту PDF.
/// Работает только для PDF с текстовым слоем; в чертежах AutoCAD надписи часто превращены в линии.
library;

import 'findings.dart';
import 'result.dart' show fmt;
import 'terminals.dart';

/// Поиск терминалов МТ, упомянутых в тексте.
List<Terminal> detectTerminals(String text) {
  final t = text.toLowerCase();
  final found = <Terminal>[];
  if (RegExp(r'алтей\s*-?\s*01').hasMatch(t)) found.add(terminalById('altey01'));
  if (RegExp(r'лютик\s*-?\s*(плюс|\+)').hasMatch(t)) found.add(terminalById('lyutikplus'));
  if (RegExp(r'лютик(?!\s*-?\s*(плюс|\+))').hasMatch(t)) found.add(terminalById('lyutik'));
  return found;
}

/// Максимальный номер клеммы по разъёмам (карты клемм по РЭ).
const connectorMax = <String, Map<int, int>>{
  'altey01': {1: 8, 2: 4, 3: 8, 4: 14, 5: 14, 6: 14, 7: 14, 8: 6, 10: 4, 11: 7},
  'lyutikplus': {1: 4, 2: 4, 3: 8, 4: 15, 5: 15, 6: 6, 7: 7, 8: 4},
  'lyutik': {1: 8, 2: 14, 3: 7, 6: 4, 7: 8},
};

class _Pattern {
  final String label;
  final RegExp re;
  final SettingRange Function(Terminal) range;
  _Pattern(this.label, String core, this.range)
      : re = RegExp(
            core +
                r'(?![\d])[^\d\n]{0,40}?(\d+(?:[.,]\d+)?)',
            caseSensitive: false);
}

const _i = r'[IІ]\s*';
const _t = r'[ТT]\s*';

final _patterns = <_Pattern>[
  _Pattern('Iто 1', '$_iто\\s*1', (t) => t.ito1),
  _Pattern('Iто 2', '$_iто\\s*2', (t) => t.ito2),
  _Pattern('Тто 1', '$_tто\\s*1', (t) => t.tto1 ?? const SettingRange('Тто 1', 0, 0, 0.01, 'с')),
  _Pattern('Тто 2', '$_tто\\s*2', (t) => t.tto2),
  _Pattern('Iмтз 1', '$_iмтз\\s*1(?!\\s*гр)', (t) => t.imtz),
  _Pattern('Iмтз 2', '$_iмтз\\s*2(?!\\s*гр)', (t) => t.imtz),
  _Pattern('Iмтз', '$_iмтз(?!\\s*[12])(?!\\s*гр)', (t) => t.imtz),
  _Pattern('Тмтз 1', '$_tмтз\\s*1(?!\\s*гр)', (t) => t.tmtz),
  _Pattern('Тмтз 2', '$_tмтз\\s*2(?!\\s*гр)', (t) => t.tmtz),
  _Pattern('Тмтз', '$_tмтз(?!\\s*[12])(?!\\s*гр)', (t) => t.tmtz),
  _Pattern('Iозз 1', '$_iозз\\s*1(?!\\s*вг)', (t) => t.iozz1),
  _Pattern('Iозз 2', '$_iозз\\s*2', (t) => t.iozz2),
  _Pattern('Тозз 1', '$_tозз\\s*1(?!\\s*(откл|возв))', (t) => t.tozz1),
  _Pattern('Тозз 2', '$_tозз\\s*2', (t) => t.tozz2),
];

double? _num(String s) => double.tryParse(s.replaceAll(',', '.'));

/// Офлайн-проверка уставок: найденные в тексте уставки сверяются с диапазоном и шагом РЭ.
Report offlineSettings(List<String> pages, String fileName, {Terminal? terminal}) {
  final all = pages.join('\n');
  final notes = <String>[];
  final findings = <Finding>[];
  if (all.trim().isEmpty) {
    return Report(
      title: 'Отчёт о проверке уставок (офлайн)',
      fileName: fileName,
      summary: 'В PDF нет текстового слоя: уставки не удалось прочитать без ИИ.',
      findings: const [],
      notes: ['Используйте проверку с ИИ (нужен интернет) или PDF, сохранённый из Word/Excel.'],
    );
  }
  final terms = terminal != null ? [terminal] : detectTerminals(all);
  final t = terms.isEmpty ? null : terms.first;
  if (t == null) {
    notes.add('Тип терминала в документе не найден — выберите его вручную. Диапазоны проверены по Алтей-01.');
  } else if (terms.length > 1 && terminal == null) {
    notes.add('В документе упомянуто несколько терминалов (${terms.map((e) => e.name).join(', ')}); диапазоны проверены по ${t.name}. Для точности выберите терминал вручную.');
  }
  final term = t ?? terminalById('altey01');
  var checked = 0;
  for (var p = 0; p < pages.length; p++) {
    for (final pat in _patterns) {
      for (final m in pat.re.allMatches(pages[p])) {
        final v = _num(m.group(1)!);
        if (v == null) continue;
        checked++;
        final rng = pat.range(term);
        final loc = 'Стр. ${p + 1}, ${pat.label} = ${fmt(v, 3)}';
        if (pat.label == 'Тто 1' && term.tto1 == null) {
          findings.add(Finding(
              severity: Severity.error,
              location: loc,
              problem: 'У терминала ${term.name} нет уставки выдержки ТО1.',
              fix: 'Отстройку от БТН выполнить током или применить ТО2 с выдержкой.',
              basis: 'МУ п. 3.4, ст. 5; табл. 3.6'));
          continue;
        }
        if (!rng.inRange(v)) {
          findings.add(Finding(
              severity: Severity.error,
              location: loc,
              problem: 'Уставка вне диапазона терминала ${term.name} (${rng.rangeText}).',
              fix: 'Проверить единицы (первичные/вторичные) и пересчитать уставку.',
              basis: term.source));
        } else if (!rng.onStep(v)) {
          findings.add(Finding(
              severity: Severity.warning,
              location: loc,
              problem: 'Уставка не кратна шагу ${fmt(rng.step, 3)} ${rng.unit}.',
              fix: 'Ввести ${fmt(rng.roundNearest(v), 3)} ${rng.unit} (или округлить вверх для отстройки).',
              basis: term.source));
        }
      }
    }
  }
  notes.add('Офлайн-проверка сверяет только диапазоны и шаги уставок ТО, МТЗ, ОЗЗ по РЭ. '
      'Расчёт по методике, kч и Δt проверяются в режиме с ИИ.');
  return Report(
    title: 'Отчёт о проверке уставок (офлайн)',
    fileName: fileName,
    summary: 'Терминал: ${term.name}. Найдено значений уставок: $checked.',
    findings: findings,
    notes: notes,
  );
}

/// Офлайн-проверка схемы: ссылки на клеммы терминала сверяются с картой разъёмов по РЭ.
Report offlineScheme(List<String> pages, String fileName, {Terminal? terminal}) {
  final all = pages.join('\n');
  if (all.trim().isEmpty) {
    return Report(
      title: 'Отчёт о проверке схемы (офлайн)',
      fileName: fileName,
      summary: 'В PDF нет текстового слоя (надписи AutoCAD превращены в линии): схему нельзя прочитать без ИИ.',
      findings: const [],
      notes: ['Используйте проверку с ИИ (нужен интернет).'],
    );
  }
  final terms = terminal != null ? [terminal] : detectTerminals(all);
  final findings = <Finding>[];
  final notes = <String>[];
  if (terms.length != 1) {
    notes.add(terms.isEmpty
        ? 'Тип терминала в тексте не найден — выберите его вручную.'
        : 'В схеме несколько типов терминалов; проверка клемм выполнена по ${terms.first.name}. Выберите терминал вручную для точности.');
  }
  var refs = 0;
  if (terms.isNotEmpty) {
    final t = terms.first;
    final map = connectorMax[t.id]!;
    final re = RegExp(r'[XХ]\s*(\d{1,2})\s*[:.]\s*(\d{1,2})');
    final reported = <String>{};
    for (var p = 0; p < pages.length; p++) {
      for (final m in re.allMatches(pages[p])) {
        refs++;
        final x = int.parse(m.group(1)!);
        final c = int.parse(m.group(2)!);
        final key = 'X$x:$c';
        final max = map[x];
        if (max == null || c < 1 || c > max) {
          if (!reported.add(key)) continue;
          findings.add(Finding(
            severity: Severity.warning,
            location: 'Стр. ${p + 1}, $key',
            problem: max == null
                ? 'У ${t.name} нет разъёма X$x (если это клемма терминала).'
                : 'У ${t.name} на разъёме X$x только клеммы 1–$max.',
            fix: 'Сверить с рисунком «Схема подключения» в РЭ. Если это клеммник шкафа, а не терминала — замечание снять.',
            basis: 'РЭ ${t.name}, схема подключения (карта клемм)',
          ));
        }
      }
    }
    if (t.id == 'altey01' && RegExp(r'X\s*10').hasMatch(all)) {
      findings.add(const Finding(
        severity: Severity.note,
        location: 'RS-485 Алтей-01, X10',
        problem: 'Проверьте порядок сигналов: по РЭ Алтей-01 X10:1 G, X10:2 B, X10:3 A, X10:4 R (у Лютика наоборот: R, A, B, G).',
        fix: 'Подписи и подключение линий A/B выполнить по РЭ Алтей-01.',
        basis: 'РЭ МТ.АЛТЕЙ-01.38.РЭ, рис. Б.1',
      ));
    }
  }
  notes.add('Офлайн-проверка сверяет только номера клемм терминала с РЭ. Цепи ТТ/ТН, логику и оформление проверяет режим с ИИ.');
  return Report(
    title: 'Отчёт о проверке схемы (офлайн)',
    fileName: fileName,
    summary: 'Терминалы в тексте: ${terms.isEmpty ? 'не найдены' : terms.map((e) => e.name).join(', ')}. Ссылок на клеммы: $refs.',
    findings: findings,
    notes: notes,
  );
}
