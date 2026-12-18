import 'package:flutter/material.dart';

import '../core/cables.dart';
import '../core/result.dart';
import '../state.dart';

/// Редактор участков линии: марка кабеля из базы + длина + число параллельных.
class SegmentsEditor extends StatefulWidget {
  final AppState app;
  final List<Segment> segments;
  final double ukv;
  final VoidCallback onChanged;
  const SegmentsEditor(
      {super.key,
      required this.app,
      required this.segments,
      required this.ukv,
      required this.onChanged});

  @override
  State<SegmentsEditor> createState() => _SegmentsEditorState();
}

class _SegmentsEditorState extends State<SegmentsEditor> {
  Future<void> _add() async {
    final seg = await showDialog<Segment>(
        context: context,
        builder: (_) => SegmentDialog(app: widget.app, ukv: widget.ukv));
    if (seg != null) {
      widget.segments.add(seg);
      widget.onChanged();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = widget.app.cables;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < widget.segments.length; i++)
          Builder(builder: (_) {
            final s = widget.segments[i];
            final c = widget.app.cable(s.cableId);
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cable),
              title: Text(c?.title ?? 'неизвестный кабель'),
              subtitle: Text(
                  '${fmt(s.lengthKm, 3)} км × ${s.parallel} шт · ${fmt(c?.ic0 ?? 0, 3)} А/км → ${fmt(s.current(db), 3)} А'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  widget.segments.removeAt(i);
                  widget.onChanged();
                  setState(() {});
                },
              ),
            );
          }),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: const Text('Добавить участок')),
        ),
      ],
    );
  }
}

class SegmentDialog extends StatefulWidget {
  final AppState app;
  final double ukv;
  const SegmentDialog({super.key, required this.app, required this.ukv});
  @override
  State<SegmentDialog> createState() => _SegmentDialogState();
}

class _SegmentDialogState extends State<SegmentDialog> {
  Insulation ins = Insulation.xlpe;
  String? cableId;
  final len = TextEditingController(text: '1');
  final par = TextEditingController(text: '1');

  @override
  void dispose() {
    len.dispose();
    par.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.app.cables
        .where((c) => c.insulation == ins && (c.ukv - widget.ukv).abs() < 0.01)
        .toList();
    if (cableId != null && !list.any((c) => c.id == cableId)) cableId = null;
    return AlertDialog(
      title: Text('Участок линии ${fmt(widget.ukv)} кВ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<Insulation>(
              initialValue: ins,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Тип'),
              items: [
                for (final i in Insulation.values)
                  DropdownMenuItem(value: i, child: Text(i.label)),
              ],
              onChanged: (v) => setState(() => ins = v ?? ins),
            ),
            DropdownButtonFormField<String>(
              initialValue: cableId,
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: 'Марка и сечение',
                  helperText: list.isEmpty
                      ? 'Нет записей на ${fmt(widget.ukv)} кВ — добавьте во вкладке «База»'
                      : null),
              items: [
                for (final c in list)
                  DropdownMenuItem(
                      value: c.id,
                      child: Text('${c.title} — ${fmt(c.ic0, 3)} А/км',
                          overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => cableId = v),
            ),
            TextField(
                controller: len,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Длина, км')),
            TextField(
                controller: par,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Параллельных кабелей (цепей)')),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
        FilledButton(
          onPressed: cableId == null
              ? null
              : () {
                  final l = parseNum(len.text) ?? 0;
                  final n = int.tryParse(par.text) ?? 1;
                  Navigator.pop(context, Segment(cableId!, l, n < 1 ? 1 : n));
                },
          child: const Text('Добавить'),
        ),
      ],
    );
  }
}
