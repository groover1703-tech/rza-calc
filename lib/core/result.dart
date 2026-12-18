/// Общие типы результата расчёта: строки отчёта с формулой, значением и статусом.
library;

enum Status { info, ok, warn, error }

class CalcLine {
  final String title;
  final String value;
  final String formula;
  final String source;
  final Status status;

  const CalcLine(
    this.title,
    this.value, {
    this.formula = '',
    this.source = '',
    this.status = Status.info,
  });
}

class CalcResult {
  final String name;
  final List<CalcLine> lines = [];
  final List<String> warnings = [];

  CalcResult(this.name);

  void add(CalcLine l) => lines.add(l);
  void warn(String w) => warnings.add(w);

  Status get worst {
    var s = Status.info;
    for (final l in lines) {
      if (l.status.index > s.index) s = l.status;
    }
    return s;
  }

  String toReport() {
    final b = StringBuffer('=== $name ===\n');
    for (final l in lines) {
      final mark = switch (l.status) {
        Status.ok => '[OK] ',
        Status.warn => '[!] ',
        Status.error => '[ОШИБКА] ',
        Status.info => '',
      };
      b.write('$mark${l.title}: ${l.value}');
      if (l.formula.isNotEmpty) b.write('   ${l.formula}');
      if (l.source.isNotEmpty) b.write('   [${l.source}]');
      b.writeln();
    }
    for (final w in warnings) {
      b.writeln('⚠ $w');
    }
    return b.toString();
  }
}

/// Форматирование числа с запятой, как принято в отечественной документации.
String fmt(double v, [int digits = 2]) {
  if (v.isNaN || v.isInfinite) return '—';
  var s = v.toStringAsFixed(digits);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
  }
  return s.replaceAll('.', ',');
}

/// Разбор числа из поля ввода: принимает и запятую, и точку.
double? parseNum(String s) {
  final t = s.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}
