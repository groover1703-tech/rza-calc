/// Замечание проверки (схемы или уставок) и выгрузка отчёта в Word (.docx) с жёлтыми выделениями.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

enum Severity {
  error('Ошибка'),
  warning('Замечание'),
  note('Рекомендация');

  final String label;
  const Severity(this.label);

  static Severity parse(String? s) => switch (s) {
        'error' => Severity.error,
        'warning' => Severity.warning,
        _ => Severity.note,
      };
}

class Finding {
  final Severity severity;
  final String location; // лист, элемент, клемма или уставка
  final String problem; // что не так — выделяется жёлтым
  final String fix; // как исправить
  final String basis; // обоснование со ссылкой на РЭ / МУ / ПУЭ

  const Finding({
    required this.severity,
    required this.location,
    required this.problem,
    required this.fix,
    required this.basis,
  });

  factory Finding.fromJson(Map<String, dynamic> j) => Finding(
        severity: Severity.parse(j['severity'] as String?),
        location: (j['location'] ?? '') as String,
        problem: (j['problem'] ?? '') as String,
        fix: (j['fix'] ?? '') as String,
        basis: (j['basis'] ?? '') as String,
      );
}

class Report {
  final String title;
  final String fileName;
  final String summary;
  final List<Finding> findings;
  final List<String> notes; // что не удалось проверить, ограничения
  final DateTime date;

  Report({
    required this.title,
    required this.fileName,
    required this.summary,
    required this.findings,
    this.notes = const [],
    DateTime? date,
  }) : date = date ?? DateTime.now();

  int count(Severity s) => findings.where((f) => f.severity == s).length;

  String toText() {
    final b = StringBuffer('$title\nФайл: $fileName\n\n$summary\n\n');
    for (var i = 0; i < findings.length; i++) {
      final f = findings[i];
      b.writeln('${i + 1}. [${f.severity.label}] ${f.location}');
      b.writeln('   Замечание: ${f.problem}');
      b.writeln('   Исправить: ${f.fix}');
      b.writeln('   Обоснование: ${f.basis}');
    }
    for (final n in notes) {
      b.writeln('• $n');
    }
    return b.toString();
  }
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _run(String text,
    {bool bold = false, String? highlight, String? color, int? size}) {
  final rpr = StringBuffer();
  if (bold) rpr.write('<w:b/>');
  if (color != null) rpr.write('<w:color w:val="$color"/>');
  if (size != null) rpr.write('<w:sz w:val="$size"/><w:szCs w:val="$size"/>');
  if (highlight != null) rpr.write('<w:highlight w:val="$highlight"/>');
  final lines = text.split('\n');
  final t = StringBuffer();
  for (var i = 0; i < lines.length; i++) {
    if (i > 0) t.write('<w:br/>');
    t.write('<w:t xml:space="preserve">${_esc(lines[i])}</w:t>');
  }
  return '<w:r>${rpr.isEmpty ? '' : '<w:rPr>$rpr</w:rPr>'}$t</w:r>';
}

String _p(String runs, {String? style, String? align}) {
  final ppr = StringBuffer();
  if (style != null) ppr.write('<w:pStyle w:val="$style"/>');
  if (align != null) ppr.write('<w:jc w:val="$align"/>');
  return '<w:p>${ppr.isEmpty ? '' : '<w:pPr>$ppr</w:pPr>'}$runs</w:p>';
}

String _cell(String content, int width, {String? fill}) =>
    '<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>'
    '${fill != null ? '<w:shd w:val="clear" w:color="auto" w:fill="$fill"/>' : ''}'
    '</w:tcPr>$content</w:tc>';

/// Отчёт в .docx: таблица замечаний, текст замечания выделен жёлтым.
Uint8List buildDocx(Report r) {
  const widths = [500, 2100, 3300, 2600, 2600]; // ≈ 11100 dxa — альбомный A4 с полями
  final heads = ['№', 'Место', 'Замечание', 'Как исправить', 'Обоснование'];
  final rows = StringBuffer();
  rows.write('<w:tr><w:trPr><w:tblHeader/></w:trPr>');
  for (var i = 0; i < heads.length; i++) {
    rows.write(_cell(_p(_run(heads[i], bold: true)), widths[i], fill: 'D9E2F3'));
  }
  rows.write('</w:tr>');
  for (var i = 0; i < r.findings.length; i++) {
    final f = r.findings[i];
    final sevColor = switch (f.severity) {
      Severity.error => 'C00000',
      Severity.warning => 'B36B00',
      Severity.note => '2F5597',
    };
    rows.write('<w:tr>');
    rows.write(_cell(_p(_run('${i + 1}')), widths[0]));
    rows.write(_cell(
        _p(_run(f.severity.label, bold: true, color: sevColor)) + _p(_run(f.location)),
        widths[1]));
    rows.write(_cell(_p(_run(f.problem, highlight: 'yellow')), widths[2]));
    rows.write(_cell(_p(_run(f.fix)), widths[3]));
    rows.write(_cell(_p(_run(f.basis, size: 18)), widths[4]));
    rows.write('</w:tr>');
  }
  final grid = widths.map((w) => '<w:gridCol w:w="$w"/>').join();
  const border =
      '<w:top w:val="single" w:sz="4" w:color="808080"/><w:left w:val="single" w:sz="4" w:color="808080"/>'
      '<w:bottom w:val="single" w:sz="4" w:color="808080"/><w:right w:val="single" w:sz="4" w:color="808080"/>'
      '<w:insideH w:val="single" w:sz="4" w:color="808080"/><w:insideV w:val="single" w:sz="4" w:color="808080"/>';
  final table = '<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/><w:tblBorders>$border</w:tblBorders>'
      '<w:tblLayout w:type="fixed"/></w:tblPr><w:tblGrid>$grid</w:tblGrid>$rows</w:tbl>';

  final d = r.date;
  String two(int v) => v.toString().padLeft(2, '0');
  final dateStr = '${two(d.day)}.${two(d.month)}.${d.year}';
  final body = StringBuffer()
    ..write(_p(_run(r.title, bold: true, size: 32), align: 'center'))
    ..write(_p(_run('Файл: ${r.fileName}    Дата проверки: $dateStr')))
    ..write(_p(_run(
        'Итого: ошибок — ${r.count(Severity.error)}, замечаний — ${r.count(Severity.warning)}, '
        'рекомендаций — ${r.count(Severity.note)}. Места, требующие исправления, выделены жёлтым.',
        bold: true)))
    ..write(_p(_run(r.summary)))
    ..write(r.findings.isEmpty ? _p(_run('Замечаний не выявлено.', bold: true)) : table);
  if (r.notes.isNotEmpty) {
    body.write(_p(_run('Ограничения проверки', bold: true)));
    for (final n in r.notes) {
      body.write(_p(_run('• $n')));
    }
  }
  body.write(_p(_run(
      'Отчёт сформирован автоматически по методике МТ (ред. 15.11.2026), РЭ терминалов и ПУЭ. '
      'Требует проверки инженером РЗА.',
      size: 16,
      color: '7F7F7F')));
  const sect = '<w:sectPr><w:pgSz w:w="16838" w:h="11906" w:orient="landscape"/>'
      '<w:pgMar w:top="850" w:right="850" w:bottom="850" w:left="850" w:header="0" w:footer="0" w:gutter="0"/></w:sectPr>';

  final document = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>$body$sect</w:body></w:document>';
  const styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial" w:eastAsia="Arial"/>'
      '<w:sz w:val="20"/><w:szCs w:val="20"/><w:lang w:val="ru-RU"/></w:rPr></w:rPrDefault>'
      '<w:pPrDefault><w:pPr><w:spacing w:after="60"/></w:pPr></w:pPrDefault></w:docDefaults></w:styles>';
  const contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '</Types>';
  const rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';
  const docRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';

  final a = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    a.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  add('[Content_Types].xml', contentTypes);
  add('_rels/.rels', rels);
  add('word/document.xml', document);
  add('word/_rels/document.xml.rels', docRels);
  add('word/styles.xml', styles);
  return Uint8List.fromList(ZipEncoder().encode(a));
}
