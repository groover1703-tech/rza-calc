import 'package:flutter/material.dart';

import '../core/cables.dart';
import '../core/calc_ozz.dart';
import '../core/result.dart';
import '../core/terminals.dart';
import '../state.dart';
import 'segments_editor.dart';
import 'widgets.dart';

/// Расчёт ОЗЗ присоединения: собственный ёмкостный ток по участкам кабеля, уставка, kч.
class OzzScreen extends StatefulWidget {
  final AppState app;
  const OzzScreen({super.key, required this.app});
  @override
  State<OzzScreen> createState() => _OzzScreenState();
}

class _OzzScreenState extends State<OzzScreen> {
  final f = Fields();
  String term = terminals.first.id;
  Neutral neutral = Neutral.isolated;
  bool withDelay = true, toSignal = true;
  Zctype zct = Zctype.ttnp;
  LineKind kind = LineKind.cable;
  double ukv = 10;
  final segs = <Segment>[];
  List<CalcResult> res = [];

  @override
  void initState() {
    super.initState();
    ukv = widget.app.networkUkv;
  }

  @override
  void dispose() {
    f.dispose();
    super.dispose();
  }

  double get icPrisCalc =>
      segs.fold(0.0, (a, s) => a + s.current(widget.app.cables)) +
      (f.opt('extra') ?? 0);

  void _calc() {
    try {
      final ic = f.opt('icpris') ?? icPrisCalc;
      if (ic <= 0) throw const FormatException('Задайте участки кабеля или ICприс');
      final icSum = f.req('icsum', 'ICΣ мин');
      final input = OzzInput(
        terminal: terminalById(term),
        neutral: neutral,
        icPris: ic,
        icSumMin: icSum,
        kttnp: f.req('kttnp', 'kТТНП'),
        withDelay: withDelay,
        toSignal: toSignal,
        kots: f.opt('kots') ?? 1.2,
        kbr: f.opt('kbr'),
        inbMax: f.opt('inb') ?? 0,
        zct: zct,
        lineKind: kind,
        ir: f.opt('ir') ?? 0,
        rn: f.opt('rn'),
        unomKv: ukv,
        nu: f.opt('nu') ?? 0.05,
        d: f.opt('d') ?? 0.05,
      );
      final r = calcOzz(input);
      final head = CalcResult('Ёмкостные токи');
      if (f.opt('icpris') == null) {
        for (final s in segs) {
          final c = widget.app.cable(s.cableId);
          head.add(CalcLine(c?.title ?? s.cableId, '${fmt(s.current(widget.app.cables), 3)} А',
              formula: c?.c0 != null
                  ? 'I = √3·ω·C0·Uном·L·n = √3·314·${fmt(c!.c0!, 3)}·10⁻⁶·${fmt(c.ukv * 1000, 0)}·${fmt(s.lengthKm, 3)}·${s.parallel}'
                  : 'I = IC0·L·n = ${fmt(c?.ic0 ?? 0, 3)}·${fmt(s.lengthKm, 3)}·${s.parallel}',
              source: 'МУ (3.221)/(3.222), с множителем 3'));
        }
        if ((f.opt('extra') ?? 0) > 0) {
          head.add(CalcLine('Доп. ёмкостный ток (ЭД, тр-ры)', '${fmt(f.opt('extra')!, 3)} А'));
        }
      }
      head.add(CalcLine('ICприс', '${fmt(ic, 3)} А'));
      head.add(CalcLine('ICΣ мин', '${fmt(icSum, 3)} А'));
      head.warn('В формулах (3.221), (3.223) МУ нет множителя 3; здесь ток считается как 3·ω·C0·Uф (= √3·ω·C0·Uном).');
      setState(() => res = [head, r]);
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = terminalById(term);
    final probe = OzzInput(
        terminal: t, neutral: neutral, icPris: 0, icSumMin: 0, kttnp: 1, withDelay: withDelay);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TerminalPicker(term, (v) => setState(() => term = v)),
        DropdownButtonFormField<Neutral>(
          initialValue: neutral,
          isExpanded: true,
          decoration: const InputDecoration(
              labelText: 'Режим нейтрали', border: OutlineInputBorder(), isDense: true),
          items: [
            for (final n in Neutral.values) DropdownMenuItem(value: n, child: Text(n.label)),
          ],
          onChanged: (v) => setState(() => neutral = v ?? neutral),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<double>(
          initialValue: ukv,
          decoration: const InputDecoration(
              labelText: 'Uном сети', border: OutlineInputBorder(), isDense: true),
          items: [
            for (final u in [6.0, 10.0, 20.0, 35.0])
              DropdownMenuItem(value: u, child: Text('${fmt(u)} кВ')),
          ],
          onChanged: (v) => setState(() {
            ukv = v ?? ukv;
            segs.clear();
          }),
        ),
        const SectionTitle('Собственный ёмкостный ток присоединения'),
        SegmentsEditor(
            app: widget.app, segments: segs, ukv: ukv, onChanged: () => setState(() {})),
        Text('По участкам: ${fmt(icPrisCalc, 3)} А',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        FieldGrid([
          NumField(f, 'extra', 'Доп. ёмкостный ток (ЭД, тр-ры)', suffix: 'А', init: '0'),
          NumField(f, 'icpris', 'ICприс вручную (вместо участков)', suffix: 'А'),
        ]),
        const SectionTitle('Сеть и ТТНП'),
        FieldGrid([
          NumField(f, 'icsum', 'ICΣ мин (сеть, мин. режим)', suffix: 'А',
              init: widget.app.feeders.isEmpty ? '' : widget.app.icSum.toStringAsFixed(2),
              hint: 'можно рассчитать во вкладке «Сеть»'),
          NumField(f, 'kttnp', 'kТТНП (Iперв/Iвтор)', init: '30',
              hint: 'для Лютика втор. ток ТТНП = 1 А'),
          NumField(f, 'kots', 'kотс', init: '1.2', hint: '1,2–1,3'),
          NumField(f, 'kbr', 'kбр (пусто — ${fmt(probe.kbrDefault)})', hint: probe.kbrHint),
          NumField(f, 'inb', 'Iнб макс (первичный)', suffix: 'А', init: '0',
              hint: 'ФТНП: 0,05–0,1·Iф.макс'),
        ]),
        if (neutral == Neutral.highR || neutral == Neutral.combined || neutral == Neutral.lowR)
          FieldGrid([
            NumField(f, 'ir', 'IR резистора', suffix: 'А'),
            if (neutral == Neutral.lowR)
              NumField(f, 'rn', 'RN (если IR не задан)', suffix: 'Ом'),
          ]),
        if (neutral == Neutral.compensated || neutral == Neutral.combined)
          FieldGrid([
            NumField(f, 'nu', 'ν — степень расстройки', init: '0.05'),
            NumField(f, 'd', 'd — коэф. успокоения', init: '0.05'),
          ]),
        DropdownButtonFormField<Zctype>(
          initialValue: zct,
          decoration: const InputDecoration(
              labelText: 'Фильтр 3I0', border: OutlineInputBorder(), isDense: true),
          items: [
            for (final z in Zctype.values) DropdownMenuItem(value: z, child: Text(z.label)),
          ],
          onChanged: (v) => setState(() => zct = v ?? zct),
        ),
        SegmentedButton<LineKind>(
          segments: const [
            ButtonSegment(value: LineKind.cable, label: Text('КЛ (kч 1,25)')),
            ButtonSegment(value: LineKind.overhead, label: Text('ВЛ (kч 1,5)')),
          ],
          selected: {kind},
          onSelectionChanged: (s) => setState(() => kind = s.first),
        ),
        SwitchRow('Ступень с выдержкой времени', withDelay, (v) => setState(() => withDelay = v)),
        SwitchRow('Действие на сигнал', toSignal, (v) => setState(() => toSignal = v)),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: _calc, icon: const Icon(Icons.calculate), label: const Text('Рассчитать ОЗЗ')),
        ResultView(res),
      ],
    );
  }
}
