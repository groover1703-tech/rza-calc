import 'package:flutter/material.dart';

import '../core/calc_currents.dart';
import '../core/result.dart';
import '../core/terminals.dart';
import 'widgets.dart';

enum _Mode { to1, to2, mtz, vth }

/// Расчёт ТО1, ТО2, МТЗ и ВТХ.
class CurrentsScreen extends StatefulWidget {
  const CurrentsScreen({super.key});
  @override
  State<CurrentsScreen> createState() => _CurrentsScreenState();
}

class _CurrentsScreenState extends State<CurrentsScreen> {
  final f = Fields();
  String term = terminals.first.id;
  _Mode mode = _Mode.mtz;
  BtnMode btn = BtnMode.rmsFast;
  bool harm = false, btnTime = false, dir = false;
  bool reserveStage = false, vmb = false;
  String kszpPreset = kszpPresets.keys.first;
  Vth vth = Vth.ni;
  List<CalcResult> res = [];

  Terminal get t => terminalById(term);

  @override
  void dispose() {
    f.dispose();
    super.dispose();
  }

  double get ktt =>
      f.req('i1', 'Iперв ТТ') / f.req('i2', 'Iвтор ТТ');

  void _calc() {
    try {
      final CalcResult r;
      switch (mode) {
        case _Mode.to1:
          r = calcTo1(To1Input(
            terminal: t,
            ktt: ktt,
            ikz3MaxPoint: f.req('to1_kz', 'I(3)кз.макс в расчётной точке'),
            sumItr: f.opt('to1_tr') ?? 0,
            ikz3Install: f.req('to1_kzu', 'I(3)кз в месте установки'),
            kots: f.opt('to1_kots') ?? 1.2,
            btnMode: btn,
            kbtn: f.opt('to1_kbtn'),
            harmonicBlock: harm,
            btnByTime: btnTime,
            directional: dir,
          ));
        case _Mode.to2:
          r = calcTo2(To2Input(
            terminal: t,
            ktt: ktt,
            kns: f.opt('kns') ?? 1.1,
            kr: f.opt('kr') ?? 1,
            sumItoPrev: f.req('to2_prev', 'ΣIто.пред'),
            sumIworkOther: f.opt('to2_work') ?? 0,
            ikz3BehindTr: f.opt('to2_kztr'),
            kotsTr: f.opt('to2_kots') ?? 1.1,
            tPrev: f.opt('to2_tprev') ?? 0,
            dt: f.opt('dt') ?? 0.3,
            ikz2MinEnd: f.req('kz2end', 'I(2)кз.мин в конце линии'),
            ikz2MinReserve: f.opt('kz2res'),
            hasReserveStage: reserveStage,
            directional: dir,
          ));
        case _Mode.mtz:
          final preset = kszpPresets[kszpPreset]!;
          r = calcMtz(MtzInput(
            terminal: t,
            ktt: ktt,
            iworkMax: f.req('mtz_work', 'Iраб.макс'),
            kszp: preset > 0 ? (f.opt('mtz_kszp') ?? preset) : f.req('mtz_kszp', 'kсзп'),
            kots: f.opt('mtz_kots') ?? 1.1,
            vmb: vmb,
            iworkConst: f.opt('mtz_const'),
            iSzpSum: f.opt('mtz_szp'),
            kns: f.opt('kns') ?? 1.1,
            kr: f.opt('kr') ?? 1,
            sumImtzPrev: f.opt('mtz_prev') ?? 0,
            sumIworkOther: f.opt('mtz_other') ?? 0,
            tPrev: f.opt('mtz_tprev') ?? 0,
            dt: f.opt('dt') ?? 0.3,
            ikz2MinEnd: f.req('kz2end', 'I(2)кз.мин в конце линии'),
            ikz2MinReserve: f.opt('kz2res'),
            hasReserveStage: reserveStage,
          ));
        case _Mode.vth:
          r = _calcVth();
      }
      setState(() => res = [r]);
    } catch (e) {
      showError(context, e);
    }
  }

  CalcResult _calcVth() {
    final r = CalcResult('ВТХ МТЗ: ${vth.label} (${t.name})');
    if (vth.code > t.vthMax) {
      r.add(CalcLine('Тип ВТХ', 'недоступен в ${t.name}',
          formula: 'тип 5 (RI) есть только в Алтей-01 и Лютик-плюс', status: Status.error));
      return r;
    }
    final iset = f.req('v_iset', 'Iмтз (вторичный)');
    final ikz = f.req('v_i', 'Ток КЗ (вторичный)');
    final tadd = f.opt('v_tadd') ?? 0;
    final m = ikz / iset;
    r.add(CalcLine('Кратность I/Iмтз', fmt(m, 3)));
    final treq = f.opt('v_treq');
    double k = f.opt('v_k') ?? 1;
    if (treq != null && vth.hasK) {
      final kk = vthK(vth, m, treq, tadd);
      if (kk != null) {
        k = t.kvth.roundNearest(kk);
        r.add(CalcLine('kвтх по требуемому времени', fmt(k, 3),
            formula: 'T = ${fmt(treq)} с при I = ${fmt(ikz, 2)} А; расчётно ${fmt(kk, 4)}',
            source: 'МУ табл. 3.11'));
        r.add(t.kvth.check(k));
      }
    }
    final tt = vthTime(vth, m, k, tadd);
    r.add(CalcLine('Время срабатывания', '${fmt(tt, 3)} с',
        formula: vth.hasK ? 'kвтх = ${fmt(k, 3)}, Твтх = ${fmt(tadd)}' : 'фиксированная кривая, Твтх = ${fmt(tadd)}',
        source: 'МУ табл. 3.10'));
    r.add(const CalcLine('Точки ВТХ', ''));
    for (final mm in [1.5, 2.0, 3.0, 5.0, 10.0, 20.0]) {
      r.add(CalcLine('  I = ${fmt(mm, 1)}·Iмтз (${fmt(mm * iset, 2)} А)',
          '${fmt(vthTime(vth, mm, k, tadd), 3)} с'));
    }
    if (vth == Vth.ri) {
      r.warn('RI считается по стандартной форме T = k/(0,339 − 0,236/(I/Iмтз)). В МУ (3.46) напечатано 0,236·I/Iмтз — вероятная опечатка, сверьте с РЭ.');
    }
    if (vth == Vth.rtv || vth == Vth.rt80) {
      r.warn('Для кривых 3 и 4 kвтх не применяется.');
    }
    if (t.id == 'lyutik') {
      r.warn('В Лютике при ВТХ пуск МТЗ происходит при 1,1·Iмтз (РЭ с. 87).');
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<_Mode>(
          segments: const [
            ButtonSegment(value: _Mode.to1, label: Text('ТО1')),
            ButtonSegment(value: _Mode.to2, label: Text('ТО2')),
            ButtonSegment(value: _Mode.mtz, label: Text('МТЗ')),
            ButtonSegment(value: _Mode.vth, label: Text('ВТХ')),
          ],
          selected: {mode},
          onSelectionChanged: (s) => setState(() {
            mode = s.first;
            res = [];
          }),
        ),
        const SizedBox(height: 8),
        TerminalPicker(term, (v) => setState(() => term = v)),
        if (mode != _Mode.vth) ...[
          const SectionTitle('Трансформатор тока'),
          FieldGrid([
            NumField(f, 'i1', 'Iперв ТТ', init: '300', suffix: 'А'),
            NumField(f, 'i2', 'Iвтор ТТ', init: '5', suffix: 'А'),
          ]),
        ],
        ..._modeFields(),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _calc,
          icon: const Icon(Icons.calculate),
          label: const Text('Рассчитать'),
        ),
        ResultView(res),
        const SizedBox(height: 24),
        Text('Токи КЗ и рабочие токи — первичные, А. Уставки выдаются во вторичных величинах. '
            'Методика: «Методические указания по расчёту уставок Алтей и Лютик 6–35 кВ», МТ, ред. 15.11.2026.',
            style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  List<Widget> _modeFields() {
    switch (mode) {
      case _Mode.to1:
        return [
          const SectionTitle('Токи КЗ (первичные)'),
          FieldGrid([
            NumField(f, 'to1_kz', 'I(3)кз.макс в расчётной точке', suffix: 'А',
                hint: 'конец линии / ближайшая отпайка / за тр-рами отпаек'),
            NumField(f, 'to1_kzu', 'I(3)кз в месте установки', suffix: 'А',
                hint: 'для проверки kч'),
            NumField(f, 'to1_tr', 'ΣIном трансформаторов линии', suffix: 'А',
                hint: 'для отстройки от БТН'),
            NumField(f, 'to1_kots', 'kотс', init: '1.2', hint: '1,2–1,3 (1,1 с обоснованием)'),
          ]),
          const SectionTitle('Отстройка от БТН'),
          DropdownButtonFormField<BtnMode>(
            initialValue: btn,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Режим (выбор kбтн)', border: OutlineInputBorder(), isDense: true),
            items: [
              for (final b in BtnMode.values)
                DropdownMenuItem(
                    value: b,
                    child: Text('${b.label} (kбтн ≈ ${fmt(b.kbtnDefault, 1)})',
                        overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => btn = v ?? btn),
          ),
          NumField(f, 'to1_kbtn', 'kбтн (пусто — по режиму)',
              hint: '5–6 мгнов.; 3–4 действ.; 2–3 при tсумм ≥ 0,1 с'),
          SwitchRow('Блокировка по 2-й гармонике', harm, (v) => setState(() => harm = v)),
          if (t.tto1 != null)
            SwitchRow('Отстройка от БТН временем (Тто1 ≥ 0,1 с)', btnTime,
                (v) => setState(() => btnTime = v)),
          if (t.id != 'lyutik')
            SwitchRow('Контроль направления', dir, (v) => setState(() => dir = v)),
        ];
      case _Mode.to2:
        return [
          const SectionTitle('Согласование'),
          FieldGrid([
            NumField(f, 'to2_prev', 'ΣIто предыдущих элементов', suffix: 'А',
                hint: 'первичный, наибольшая сумма'),
            NumField(f, 'to2_work', 'ΣIраб.макс остальных (N−n)', suffix: 'А', init: '0'),
            NumField(f, 'kns', 'kнс', init: '1.1', hint: '1,1 МП-терминалы; 1,3–1,4 РТВ, 0,4 кВ'),
            NumField(f, 'kr', 'kр (токораспределения)', init: '1'),
            NumField(f, 'to2_kztr', 'I(3)кз.макс за трансформатором', suffix: 'А',
                hint: 'если у тр-ра быстродействующая защита'),
            NumField(f, 'to2_kots', 'kотс (КЗ за тр-ром)', init: '1.1', hint: '1,1–1,15'),
            NumField(f, 'to2_tprev', 'tто.пред', init: '0', suffix: 'с'),
            NumField(f, 'dt', 'Δt', init: '0.3', suffix: 'с'),
          ]),
          ..._kzFields(),
          if (t.id != 'lyutik')
            SwitchRow('Контроль направления', dir, (v) => setState(() => dir = v)),
        ];
      case _Mode.mtz:
        final preset = kszpPresets[kszpPreset]!;
        return [
          const SectionTitle('Нагрузка'),
          DropdownButtonFormField<String>(
            initialValue: kszpPreset,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Характер нагрузки (kсзп)', border: OutlineInputBorder(), isDense: true),
            items: [
              for (final k in kszpPresets.keys)
                DropdownMenuItem(value: k, child: Text(k, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => kszpPreset = v ?? kszpPreset),
          ),
          FieldGrid([
            NumField(f, 'mtz_work', 'Iраб.макс', suffix: 'А',
                hint: 'с учётом послеаварийных режимов'),
            NumField(f, 'mtz_kszp', preset > 0 ? 'kсзп (пусто — ${fmt(preset)})' : 'kсзп'),
            NumField(f, 'mtz_kots', 'kотс', init: '1.1'),
            NumField(f, 'mtz_const', 'Iраб.пост (без ЭД)', suffix: 'А',
                hint: 'для (3.28), при ВВ двигателях'),
            NumField(f, 'mtz_szp', 'IΣсзп пуска/самозапуска ЭД', suffix: 'А'),
          ]),
          if (t.hasVmb)
            SwitchRow('Пуск по напряжению (ВМБ)', vmb, (v) => setState(() => vmb = v),
                subtitle: 'kсзп не учитывается, (3.35)'),
          const SectionTitle('Согласование с предыдущими'),
          FieldGrid([
            NumField(f, 'mtz_prev', 'ΣIмтз предыдущих', suffix: 'А', init: '0'),
            NumField(f, 'mtz_other', 'ΣIраб.макс остальных (N−n)', suffix: 'А', init: '0'),
            NumField(f, 'kns', 'kнс', init: '1.1'),
            NumField(f, 'kr', 'kр', init: '1'),
            NumField(f, 'mtz_tprev', 'tмтз.пред (наибольшая)', suffix: 'с', init: '0'),
            NumField(f, 'dt', 'Δt', init: '0.3', suffix: 'с'),
          ]),
          ..._kzFields(),
        ];
      case _Mode.vth:
        return [
          const SectionTitle('Зависимая характеристика'),
          DropdownButtonFormField<Vth>(
            initialValue: vth,
            isExpanded: true,
            decoration: const InputDecoration(
                labelText: 'Тип ВТХ', border: OutlineInputBorder(), isDense: true),
            items: [
              for (final v in Vth.values)
                DropdownMenuItem(value: v, child: Text('${v.code} — ${v.label}')),
            ],
            onChanged: (v) => setState(() => vth = v ?? vth),
          ),
          FieldGrid([
            NumField(f, 'v_iset', 'Iмтз (вторичный)', suffix: 'А'),
            NumField(f, 'v_i', 'Расчётный ток (вторичный)', suffix: 'А'),
            NumField(f, 'v_k', 'kвтх', init: '1'),
            NumField(f, 'v_tadd', 'Твтх', init: '0', suffix: 'с'),
            NumField(f, 'v_treq', 'Требуемое T при расчётном токе', suffix: 'с',
                hint: 'если задано — kвтх будет подобран'),
          ]),
        ];
    }
  }

  List<Widget> _kzFields() => [
        const SectionTitle('Проверка чувствительности'),
        FieldGrid([
          NumField(f, 'kz2end', 'I(2)кз.мин в конце линии', suffix: 'А'),
          NumField(f, 'kz2res', 'I(2)кз.мин в конце зоны резерва', suffix: 'А',
              hint: 'за тр-ром / шины следующей ПС'),
        ]),
        SwitchRow('Есть резервная ступень с kч ≥ 1,5', reserveStage,
            (v) => setState(() => reserveStage = v),
            subtitle: 'требуемый kч основной зоны 1,3 вместо 1,5'),
      ];
}
