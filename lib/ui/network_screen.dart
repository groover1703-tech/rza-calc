import 'package:flutter/material.dart';

import '../core/cables.dart';
import '../core/calc_ozz.dart';
import '../core/result.dart';
import '../state.dart';
import 'segments_editor.dart';

/// Сеть: присоединения секции → суммарный ёмкостный ток → выбор режима нейтрали.
class NetworkScreen extends StatefulWidget {
  final AppState app;
  const NetworkScreen({super.key, required this.app});
  @override
  State<NetworkScreen> createState() => _NetworkScreenState();
}

class _NetworkScreenState extends State<NetworkScreen> {
  bool vlMetal = false, generators = false;

  AppState get app => widget.app;

  Future<void> _addFeeder() async {
    final ctl = TextEditingController(text: 'Ф-${app.feeders.length + 1}');
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Новое присоединение'),
        content: TextField(controller: ctl, decoration: const InputDecoration(labelText: 'Название')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Добавить')),
        ],
      ),
    );
    ctl.dispose();
    if (name != null && name.trim().isNotEmpty) {
      app.feeders.add(Feeder(name.trim()));
      app.save();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = app.cables;
    final sumRaw = app.feeders.fold(0.0, (a, f) => a + f.ic(db));
    final adv = adviseNeutral(app.icSum, app.networkUkv,
        vlOnMetalPoles: vlMetal, generators: generators);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<double>(
              initialValue: app.networkUkv,
              decoration: const InputDecoration(
                  labelText: 'Uном секции', border: OutlineInputBorder(), isDense: true),
              items: [
                for (final u in [6.0, 10.0, 20.0, 35.0])
                  DropdownMenuItem(value: u, child: Text('${fmt(u)} кВ')),
              ],
              onChanged: (v) {
                if (v != null && v != app.networkUkv) {
                  app.networkUkv = v;
                  app.feeders.clear();
                  app.save();
                  setState(() {});
                }
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              initialValue: app.kc.toString().replaceAll('.', ','),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'kC (шины, ошиновка)',
                  helperText: '1,1–1,2',
                  border: OutlineInputBorder(),
                  isDense: true),
              onChanged: (s) {
                final v = parseNum(s);
                if (v != null) {
                  app.kc = v;
                  app.save();
                  setState(() {});
                }
              },
            ),
          ),
        ]),
        const SizedBox(height: 12),
        for (final fd in app.feeders)
          Card(
            child: ExpansionTile(
              title: Text(fd.name),
              subtitle: Text('IC = ${fmt(fd.ic(db), 3)} А'),
              childrenPadding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                SegmentsEditor(
                    app: app,
                    segments: fd.segments,
                    ukv: app.networkUkv,
                    onChanged: () {
                      app.save();
                      setState(() {});
                    }),
                TextFormField(
                  initialValue: fd.extraIc == 0 ? '' : fmt(fd.extraIc, 3),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Доп. ёмкостный ток (ЭД, тр-ры), А', isDense: true),
                  onChanged: (s) {
                    fd.extraIc = parseNum(s) ?? 0;
                    app.save();
                    setState(() {});
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Удалить присоединение'),
                    onPressed: () {
                      app.feeders.remove(fd);
                      app.save();
                      setState(() {});
                    },
                  ),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
              onPressed: _addFeeder,
              icon: const Icon(Icons.add),
              label: const Text('Добавить присоединение')),
        ),
        const Divider(),
        Text('ΣIC присоединений: ${fmt(sumRaw, 3)} А'),
        Text('ICΣ = kC·ΣIC = ${fmt(app.icSum, 2)} А   [МУ (3.220)]',
            style: Theme.of(context).textTheme.titleMedium),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('В сети есть ВЛ на металлических / ж/б опорах'),
          value: vlMetal,
          onChanged: (v) => setState(() => vlMetal = v),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Генераторное напряжение (блоки генератор–трансформатор)'),
          value: generators,
          onChanged: (v) => setState(() => generators = v),
        ),
        Card(
          color: adv.compensationRequired
              ? Theme.of(context).colorScheme.errorContainer
              : Theme.of(context).colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Режим нейтрали', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                for (final n in adv.notes)
                  Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $n')),
                const SizedBox(height: 4),
                Text('Подбор ДГР и резистора — справочно (ПУЭ 1.2.16 и общепринятая практика), не по методике МТ.',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
