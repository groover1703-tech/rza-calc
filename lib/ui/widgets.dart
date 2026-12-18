import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/result.dart';
import '../core/terminals.dart';

/// Набор полей ввода с контроллерами по ключу.
class Fields {
  final Map<String, TextEditingController> _c = {};

  TextEditingController ctl(String key, [String init = '']) =>
      _c.putIfAbsent(key, () => TextEditingController(text: init));

  double? opt(String key) => parseNum(_c[key]?.text ?? '');

  double req(String key, String label) {
    final v = opt(key);
    if (v == null) throw FormatException('Не заполнено поле «$label»');
    return v;
  }

  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
  }
}

class NumField extends StatelessWidget {
  final Fields f;
  final String k;
  final String label;
  final String init;
  final String? hint;
  final String? suffix;

  const NumField(this.f, this.k, this.label,
      {super.key, this.init = '', this.hint, this.suffix});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: TextField(
        controller: f.ctl(k, init),
        keyboardType:
            const TextInputType.numberWithOptions(decimal: true, signed: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]')),
        ],
        decoration: InputDecoration(
          labelText: label,
          helperText: hint,
          helperMaxLines: 3,
          suffixText: suffix,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
      ),
    );
  }
}

/// Две колонки полей на широком экране, одна — на телефоне.
class FieldGrid extends StatelessWidget {
  final List<Widget> children;
  const FieldGrid(this.children, {super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      final cols = c.maxWidth > 700 ? 2 : 1;
      if (cols == 1) return Column(children: children);
      final w = (c.maxWidth - 12) / 2;
      return Wrap(
        spacing: 12,
        children: [for (final ch in children) SizedBox(width: w, child: ch)],
      );
    });
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 6),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

class TerminalPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const TerminalPicker(this.value, this.onChanged, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: const InputDecoration(
            labelText: 'Терминал', border: OutlineInputBorder(), isDense: true),
        items: [
          for (final t in terminals)
            DropdownMenuItem(value: t.id, child: Text(t.name)),
        ],
        onChanged: (v) => onChanged(v ?? value),
      ),
    );
  }
}

Color statusColor(BuildContext c, Status s) => switch (s) {
      Status.ok => Colors.green.shade700,
      Status.warn => Colors.orange.shade800,
      Status.error => Theme.of(c).colorScheme.error,
      Status.info => Theme.of(c).colorScheme.onSurface,
    };

IconData statusIcon(Status s) => switch (s) {
      Status.ok => Icons.check_circle,
      Status.warn => Icons.warning_amber,
      Status.error => Icons.error,
      Status.info => Icons.calculate_outlined,
    };

class ResultView extends StatelessWidget {
  final List<CalcResult> results;
  const ResultView(this.results, {super.key});

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) return const SizedBox.shrink();
    final report = results.map((r) => r.toReport()).join('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in results)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.name, style: Theme.of(context).textTheme.titleMedium),
                  const Divider(),
                  for (final l in r.lines) _line(context, l),
                  for (final w in r.warnings)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline,
                              size: 18, color: Colors.orange.shade800),
                          const SizedBox(width: 6),
                          Expanded(child: Text(w)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Скопировать отчёт'),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: report));
            ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Отчёт скопирован в буфер обмена')));
          },
        ),
      ],
    );
  }

  Widget _line(BuildContext context, CalcLine l) {
    final color = statusColor(context, l.status);
    final sub = [l.formula, if (l.source.isNotEmpty) '[${l.source}]']
        .where((e) => e.isNotEmpty)
        .join('  ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(statusIcon(l.status), size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: '${l.title}: '),
                  TextSpan(
                      text: l.value,
                      style: TextStyle(fontWeight: FontWeight.bold, color: color)),
                ])),
                if (sub.isNotEmpty)
                  Text(sub,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void showError(BuildContext context, Object e) {
  final msg = e is FormatException ? e.message : e.toString();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? subtitle;
  const SwitchRow(this.label, this.value, this.onChanged,
      {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label),
        subtitle: subtitle == null ? null : Text(subtitle!),
        value: value,
        onChanged: onChanged,
      );
}
