import 'package:flutter/material.dart';

import '../core/cables.dart';
import '../core/result.dart';
import '../state.dart';

/// База кабелей: типовые значения + свои марки.
class CablesScreen extends StatefulWidget {
  final AppState app;
  const CablesScreen({super.key, required this.app});
  @override
  State<CablesScreen> createState() => _CablesScreenState();
}

class _CablesScreenState extends State<CablesScreen> {
  double? ukv;
  Insulation? ins;

  Future<void> _add() async {
    final c = await showDialog<CableType>(context: context, builder: (_) => const _CableDialog());
    if (c != null) {
      widget.app.addCable(c);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.app.cables
        .where((c) => (ukv == null || c.ukv == ukv) && (ins == null || c.insulation == ins))
        .toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _add, icon: const Icon(Icons.add), label: const Text('Своя марка')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final u in [null, 6.0, 10.0, 20.0, 35.0])
                ChoiceChip(
                  label: Text(u == null ? 'Все U' : '${fmt(u)} кВ'),
                  selected: ukv == u,
                  onSelected: (_) => setState(() => ukv = u),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              ChoiceChip(
                  label: const Text('Все типы'),
                  selected: ins == null,
                  onSelected: (_) => setState(() => ins = null)),
              for (final i in Insulation.values)
                ChoiceChip(
                    label: Text(i.label),
                    selected: ins == i,
                    onSelected: (_) => setState(() => ins = i)),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
                'Типовые значения по каталогам и справочникам; для проекта уточняйте по паспорту кабеля. '
                'Ток ОЗЗ на км: I = √3·ω·C0·Uном (C0 — ёмкость фазы на землю).',
                style: TextStyle(fontSize: 12)),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 80),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final c = list[i];
                return ListTile(
                  dense: true,
                  title: Text(c.title),
                  subtitle: Text([
                    c.insulation.label,
                    if (c.c0 != null) 'C0 = ${fmt(c.c0!, 3)} мкФ/км',
                    'IC = ${fmt(c.ic0, 3)} А/км',
                  ].join(' · ')),
                  trailing: c.custom
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            widget.app.removeCable(c.id);
                            setState(() {});
                          })
                      : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CableDialog extends StatefulWidget {
  const _CableDialog();
  @override
  State<_CableDialog> createState() => _CableDialogState();
}

class _CableDialogState extends State<_CableDialog> {
  final mark = TextEditingController();
  final sec = TextEditingController();
  final val = TextEditingController();
  Insulation ins = Insulation.xlpe;
  double ukv = 10;
  String cores = '1';
  bool byC0 = true;

  @override
  void dispose() {
    mark.dispose();
    sec.dispose();
    val.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Своя марка кабеля'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: mark, decoration: const InputDecoration(labelText: 'Марка (напр. АПвПу2г)')),
          DropdownButtonFormField<Insulation>(
            initialValue: ins,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Изоляция'),
            items: [for (final i in Insulation.values) DropdownMenuItem(value: i, child: Text(i.label))],
            onChanged: (v) => setState(() => ins = v ?? ins),
          ),
          DropdownButtonFormField<double>(
            initialValue: ukv,
            decoration: const InputDecoration(labelText: 'Uном'),
            items: [
              for (final u in [6.0, 10.0, 20.0, 35.0, 110.0])
                DropdownMenuItem(value: u, child: Text('${fmt(u)} кВ')),
            ],
            onChanged: (v) => setState(() => ukv = v ?? ukv),
          ),
          DropdownButtonFormField<String>(
            initialValue: cores,
            decoration: const InputDecoration(labelText: 'Жильность'),
            items: const [
              DropdownMenuItem(value: '1', child: Text('Одножильный (3 шт. на линию)')),
              DropdownMenuItem(value: '3', child: Text('Трёхжильный')),
            ],
            onChanged: (v) => setState(() => cores = v ?? cores),
          ),
          TextField(
              controller: sec,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Сечение, мм²')),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(byC0 ? 'Задаю C0, мкФ/км' : 'Задаю ток ОЗЗ, А/км'),
            value: byC0,
            onChanged: (v) => setState(() => byC0 = v),
          ),
          TextField(
              controller: val,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: byC0 ? 'C0 фазы на землю, мкФ/км' : 'IC, А/км')),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
        FilledButton(
          onPressed: () {
            final s = parseNum(sec.text);
            final v = parseNum(val.text);
            if (mark.text.trim().isEmpty || s == null || v == null || v <= 0) return;
            Navigator.pop(
                context,
                CableType(
                  id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
                  mark: mark.text.trim(),
                  insulation: ins,
                  ukv: ukv,
                  section: s,
                  cores: cores,
                  c0: byC0 ? v : null,
                  ic0Table: byC0 ? null : v,
                  custom: true,
                ));
          },
          child: const Text('Сохранить'),
        ),
      ],
    );
  }
}
