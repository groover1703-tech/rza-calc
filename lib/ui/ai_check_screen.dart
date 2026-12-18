import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'dart:typed_data';

import '../core/ai_review.dart';
import '../core/findings.dart';
import '../core/offline_check.dart';
import '../core/pdf_text.dart';
import '../core/terminals.dart';
import '../state.dart';
import 'report_view.dart';

/// Проверка PDF через Claude: выбор файла → проверка → отчёт с жёлтыми выделениями.
class AiCheckPanel extends StatefulWidget {
  final AppState app;
  final ReviewKind kind;
  const AiCheckPanel({super.key, required this.app, required this.kind});
  @override
  State<AiCheckPanel> createState() => _AiCheckPanelState();
}

class _AiCheckPanelState extends State<AiCheckPanel> {
  String? fileName;
  List<int>? bytes;
  final extra = TextEditingController();
  bool busy = false;
  String stage = '';
  int chars = 0;
  Report? report;
  String? error;
  String termId = 'auto';

  @override
  void dispose() {
    extra.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final f = await FilePicker.pickFile(
        type: FileType.custom, allowedExtensions: ['pdf'], dialogTitle: 'Выберите PDF');
    if (f == null) return;
    final b = await f.xFile.readAsBytes();
    setState(() {
      fileName = f.name;
      bytes = b;
      report = null;
      error = null;
    });
  }

  Future<void> _run() async {
    if (bytes == null) return;
    setState(() {
      busy = true;
      error = null;
      report = null;
      chars = 0;
      stage = 'Отправка';
    });
    try {
      final r = await reviewPdf(
        apiKey: widget.app.apiKey,
        pdfBytes: bytes!,
        fileName: fileName ?? 'документ.pdf',
        kind: widget.kind,
        extra: extra.text,
        onProgress: (s, c) {
          if (mounted) {
            setState(() {
              stage = s;
              chars = c;
            });
          }
        },
      );
      if (mounted) setState(() => report = r);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _runOffline() async {
    if (bytes == null) return;
    setState(() {
      busy = true;
      error = null;
      report = null;
      chars = 0;
      stage = 'Чтение текста PDF';
    });
    try {
      final pages = await extractPdfText(Uint8List.fromList(bytes!), fileName ?? 'doc.pdf');
      final t = termId == 'auto' ? null : terminalById(termId);
      final name = fileName ?? 'документ.pdf';
      final r = widget.kind == ReviewKind.scheme
          ? offlineScheme(pages, name, terminal: t)
          : offlineSettings(pages, name, terminal: t);
      if (mounted) setState(() => report = r);
    } catch (e) {
      if (mounted) setState(() => error = 'Не удалось прочитать PDF: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = widget.kind == ReviewKind.scheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
            scheme
                ? 'Загрузите PDF схемы. Проверяются подключение терминалов по РЭ, цепи ТТ/ТН, логика, согласованность листов и оформление.'
                : 'Загрузите PDF с уставками (бланк, карта или расчёт). Проверяются диапазоны и шаги по РЭ, расчёт по методике МТ, kч, Δt и ключи.',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: busy ? null : _pick,
          icon: const Icon(Icons.picture_as_pdf),
          label: Text(fileName ?? 'Выбрать PDF'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: extra,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Пояснения (необязательно)',
            hintText: scheme
                ? 'например: ячейка ввода 10 кВ, Алтей-01, ТТ 600/5'
                : 'например: токи КЗ, Iраб.макс, режим нейтрали, ICΣ',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: termId,
          decoration: const InputDecoration(
              labelText: 'Терминал (для офлайн-проверки)', border: OutlineInputBorder(), isDense: true),
          items: [
            const DropdownMenuItem(value: 'auto', child: Text('Определить по тексту')),
            for (final t in terminals) DropdownMenuItem(value: t.id, child: Text(t.name)),
          ],
          onChanged: (v) => setState(() => termId = v ?? termId),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            onPressed: busy || bytes == null ? null : _run,
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Проверить с ИИ'),
          ),
          OutlinedButton.icon(
            onPressed: busy || bytes == null ? null : _runOffline,
            icon: const Icon(Icons.wifi_off),
            label: const Text('Без интернета'),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              'С ИИ — полная проверка (нужен интернет и ключ). Без интернета — только сверка клемм/уставок с РЭ и только для PDF с текстом.',
              style: Theme.of(context).textTheme.bodySmall),
        ),
        if (widget.app.apiKey.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Нужен API-ключ Claude: нажмите на ключ вверху экрана.',
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        if (busy) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(),
          const SizedBox(height: 6),
          Text(chars > 0 ? '$stage… получено $chars символов' : '$stage… обычно 1–4 минуты'),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        if (report != null) ReportView(report!),
      ],
    );
  }
}
