import 'package:flutter/material.dart';

import '../core/calc_ozz.dart';
import '../core/result.dart';
import '../core/terminals.dart';
import '../core/verify.dart';
import 'widgets.dart';

/// Проверка готовых уставок чужого проекта.
class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key});
  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final f = Fields();
  String term = terminals.first.id;
  bool vmb = false, ozzDelay = true;
  Neutral neutral = Neutral.isolated;
  List<CalcResult> res = [];

  @override
  void dispose() {
    f.dispose();
    super.dispose();
  }

  void _run() {
    try {
      final ktt = f.req('i1', 'Iперв ТТ') / f.req('i2', 'Iвтор ТТ');
      final r = verify(VerifyInput(
        terminal: terminalById(term),
        ktt: ktt,
        ito1: f.opt('ito1'),
        ikz3MaxEnd: f.opt('kz3end'),
        ikz3Install: f.opt('kz3inst'),
        imtz: f.opt('imtz'),
        tmtz: f.opt('tmtz'),
        iworkMax: f.opt('iwork'),
        kszp: f.opt('kszp') ?? 1.3,
        vmb: vmb,
        ikz2MinEnd: f.opt('kz2end'),
        ikz2MinReserve: f.opt('kz2res'),
        tPrev: f.opt('tprev'),
        tNext: f.opt('tnext'),
        dt: f.opt('dt') ?? 0.3,
        iozz: f.opt('iozz'),
        kttnp: f.opt('kttnp'),
        icPris: f.opt('icpris'),
        icSumMin: f.opt('icsum'),
        neutral: neutral,
        ozzWithDelay: ozzDelay,
      ));
      final errs = r.lines.where((l) => l.status == Status.error).length;
      final warns = r.lines.where((l) => l.status == Status.warn).length;
      r.warn('Итог: ошибок — $errs, замечаний — $warns.');
      setState(() => res = [r]);
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Введите уставки из проекта (вторичные) и исходные данные. Пустые поля не проверяются.',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 8),
        TerminalPicker(term, (v) => setState(() => term = v)),
        FieldGrid([
          NumField(f, 'i1', 'Iперв ТТ', init: '300', suffix: 'А'),
          NumField(f, 'i2', 'Iвтор ТТ', init: '5', suffix: 'А'),
        ]),
        const SectionTitle('ТО1'),
        FieldGrid([
          NumField(f, 'ito1', 'Iто 1 (уставка)', suffix: 'А'),
          NumField(f, 'kz3end', 'I(3)кз.макс в конце линии (перв.)', suffix: 'А'),
          NumField(f, 'kz3inst', 'I(3)кз в месте установки (перв.)', suffix: 'А'),
        ]),
        const SectionTitle('МТЗ'),
        FieldGrid([
          NumField(f, 'imtz', 'Iмтз (уставка)', suffix: 'А'),
          NumField(f, 'tmtz', 'Тмтз (уставка)', suffix: 'с'),
          NumField(f, 'iwork', 'Iраб.макс (перв.)', suffix: 'А'),
          NumField(f, 'kszp', 'kсзп', init: '1.3'),
          NumField(f, 'kz2end', 'I(2)кз.мин в конце линии (перв.)', suffix: 'А'),
          NumField(f, 'kz2res', 'I(2)кз.мин в зоне резерва (перв.)', suffix: 'А'),
          NumField(f, 'tprev', 'Наибольшая выдержка нижестоящих', suffix: 'с'),
          NumField(f, 'tnext', 'Выдержка вышестоящей защиты', suffix: 'с'),
          NumField(f, 'dt', 'Δt', init: '0.3', suffix: 'с'),
        ]),
        SwitchRow('МТЗ с пуском по напряжению (ВМБ)', vmb, (v) => setState(() => vmb = v)),
        const SectionTitle('ОЗЗ'),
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
        FieldGrid([
          NumField(f, 'iozz', 'Iозз 1 (уставка)', suffix: 'А'),
          NumField(f, 'kttnp', 'kТТНП', init: '30'),
          NumField(f, 'icpris', 'ICприс', suffix: 'А'),
          NumField(f, 'icsum', 'ICΣ мин', suffix: 'А'),
        ]),
        SwitchRow('ОЗЗ с выдержкой времени', ozzDelay, (v) => setState(() => ozzDelay = v)),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: _run, icon: const Icon(Icons.fact_check), label: const Text('Проверить')),
        ResultView(res),
      ],
    );
  }
}
