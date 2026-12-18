import 'package:flutter/material.dart';

import 'state.dart';
import 'ui/cables_screen.dart';
import 'ui/currents_screen.dart';
import 'ui/network_screen.dart';
import 'ui/ozz_screen.dart';
import 'ui/verify_screen.dart';

const appVersion = '0.1.0';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final app = AppState();
  app.load();
  runApp(RzaApp(app: app));
}

class RzaApp extends StatelessWidget {
  final AppState app;
  const RzaApp({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Калькулятор уставок РЗиА',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1F5FA8), useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF1F5FA8),
          brightness: Brightness.dark,
          useMaterial3: true),
      home: HomePage(app: app),
    );
  }
}

class _Tab {
  final String label;
  final IconData icon;
  final Widget Function() build;
  const _Tab(this.label, this.icon, this.build);
}

class HomePage extends StatefulWidget {
  final AppState app;
  const HomePage({super.key, required this.app});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int idx = 0;
  late final List<_Tab> tabs = [
    _Tab('Уставки', Icons.bolt, () => const CurrentsScreen()),
    _Tab('ОЗЗ', Icons.electrical_services, () => OzzScreen(app: widget.app)),
    _Tab('Сеть', Icons.hub, () => NetworkScreen(app: widget.app)),
    _Tab('Проверка', Icons.fact_check, () => const VerifyScreen()),
    _Tab('База', Icons.cable, () => CablesScreen(app: widget.app)),
  ];
  late final List<Widget> pages = [for (final t in tabs) t.build()];

  void _about() {
    showAboutDialog(
      context: context,
      applicationName: 'Калькулятор уставок РЗиА',
      applicationVersion: appVersion,
      children: const [
        Text('Терминалы НПП «Микропроцессорные технологии»: Алтей-01, Лютик, Лютик-плюс.\n\n'
            'Методика: «Методические указания по расчёту и выбору уставок цифровых устройств РЗ 6–35 кВ "Алтей" и "Лютик"», ред. 15.11.2026, и РЭ терминалов.\n\n'
            'В следующих версиях: БМРЗ (НТЦ Механотроника), Проектировщик (схемы и спецификация в PDF), Конфигуратор (файлы конфигурации терминалов).\n\n'
            'Результаты расчёта требуют проверки инженером РЗА.'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 900;
    final body = IndexedStack(index: idx, children: pages);
    return Scaffold(
      appBar: AppBar(
        title: Text(tabs[idx].label == 'Уставки' ? 'Калькулятор уставок РЗиА' : tabs[idx].label),
        actions: [IconButton(onPressed: _about, icon: const Icon(Icons.info_outline))],
      ),
      body: wide
          ? Row(children: [
              NavigationRail(
                selectedIndex: idx,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: (i) => setState(() => idx = i),
                destinations: [
                  for (final t in tabs)
                    NavigationRailDestination(icon: Icon(t.icon), label: Text(t.label)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1100), child: body))),
            ])
          : body,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: idx,
              onDestinationSelected: (i) => setState(() => idx = i),
              destinations: [
                for (final t in tabs) NavigationDestination(icon: Icon(t.icon), label: t.label),
              ],
            ),
    );
  }
}
