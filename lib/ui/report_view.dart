import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/findings.dart';

const _docxMime = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

String reportFileName(Report r) {
  final base = r.fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
  return 'Замечания_$base.docx';
}

Future<void> saveReport(BuildContext context, Report r) async {
  final bytes = buildDocx(r);
  final name = reportFileName(r);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final uri = await FilePicker.saveFile(
      fileName: name,
      bytes: bytes,
      mimeType: _docxMime,
      dialogTitle: 'Сохранить отчёт Word',
    );
    if (uri != null) {
      messenger.showSnackBar(SnackBar(content: Text('Сохранено: $name')));
    }
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Не удалось сохранить: $e')));
  }
}

Future<void> shareReport(BuildContext context, Report r) async {
  final bytes = buildDocx(r);
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/${reportFileName(r)}');
  await f.writeAsBytes(bytes);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(f.path, mimeType: _docxMime)],
    subject: r.title,
  ));
}

/// Список замечаний на экране: текст замечания выделен жёлтым, как в Word.
class ReportView extends StatelessWidget {
  final Report report;
  const ReportView(this.report, {super.key});

  Color _sevColor(BuildContext c, Severity s) => switch (s) {
        Severity.error => Theme.of(c).colorScheme.error,
        Severity.warning => Colors.orange.shade800,
        Severity.note => Colors.blue.shade700,
      };

  @override
  Widget build(BuildContext context) {
    final r = report;
    final mobile = Platform.isAndroid || Platform.isIOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
              onPressed: () => saveReport(context, r),
              icon: const Icon(Icons.save_alt),
              label: const Text('Сохранить Word')),
          if (mobile)
            OutlinedButton.icon(
                onPressed: () => shareReport(context, r),
                icon: const Icon(Icons.share),
                label: const Text('Отправить')),
          OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: r.toText()));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Текст отчёта скопирован')));
              },
              icon: const Icon(Icons.copy),
              label: const Text('Копировать')),
        ]),
        const SizedBox(height: 12),
        Text(
            'Ошибок: ${r.count(Severity.error)} · замечаний: ${r.count(Severity.warning)} · рекомендаций: ${r.count(Severity.note)}',
            style: Theme.of(context).textTheme.titleMedium),
        if (r.summary.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(r.summary)),
        for (var i = 0; i < r.findings.length; i++)
          Card(
            margin: const EdgeInsets.only(top: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text('${i + 1}. ${r.findings[i].severity.label}',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _sevColor(context, r.findings[i].severity))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(r.findings[i].location,
                            style: const TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                  const SizedBox(height: 6),
                  Text(r.findings[i].problem,
                      style: const TextStyle(
                          backgroundColor: Color(0xFFFFF176), color: Colors.black)),
                  const SizedBox(height: 6),
                  Text('Исправить: ${r.findings[i].fix}'),
                  const SizedBox(height: 4),
                  Text('Обоснование: ${r.findings[i].basis}',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        if (r.notes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Ограничения проверки', style: Theme.of(context).textTheme.titleSmall),
          for (final n in r.notes) Text('• $n'),
        ],
      ],
    );
  }
}
