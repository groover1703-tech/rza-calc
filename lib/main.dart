import 'package:flutter/material.dart';

import 'core/ai_review.dart';
import 'state.dart';
import 'ui/ai_check_screen.dart';

const appVersion = '0.2.0';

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
      title: 'Проверка РЗиА',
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

class HomePage extends StatefulWidget {
  final AppState app;
  const HomePage({super.key, required this.app});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    widget.app.addListener(_changed);
  }

  @override
  void dispose() {
    widget.app.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  Future<void> _keyDialog() async {
    final ctl = TextEditingController(text: widget.app.apiKey);
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('API-ключ Claude'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Ключ создаётся на console.anthropic.com → API Keys. '
              'Хранится только на этом устройстве. Оплата — по факту проверок в вашем аккаунте Anthropic.'),
          const SizedBox(height: 12),
          TextField(
            controller: ctl,
            obscureText: true,
            decoration: const InputDecoration(
                labelText: 'sk-ant-...', border: OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Сохранить')),
        ],
      ),
    );
    ctl.dispose();
    if (res != null) widget.app.setApiKey(res);
  }

  void _about() {
    showAboutDialog(
      context: context,
      applicationName: 'Проверка схем и уставок РЗиА',
      applicationVersion: appVersion,
      children: const [
        Text('Терминалы НПП «Микропроцессорные технологии»: Алтей-01, Лютик, Лютик-плюс и др.\n\n'
            'Проверка выполняется ИИ Claude по базе знаний: методика МТ (ред. 15.11.2026), РЭ терминалов, карты клемм, ПУЭ, ГОСТ. '
            'Нужен интернет и API-ключ.\n\n'
            'Результат — отчёт Word, где места для исправления выделены жёлтым. Замечания требуют проверки инженером РЗА.'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasKey = widget.app.apiKey.isNotEmpty;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Проверка РЗиА'),
          actions: [
            IconButton(
              tooltip: 'API-ключ',
              onPressed: _keyDialog,
              icon: Icon(hasKey ? Icons.key : Icons.key_off,
                  color: hasKey ? null : Theme.of(context).colorScheme.error),
            ),
            IconButton(onPressed: _about, icon: const Icon(Icons.info_outline)),
          ],
          bottom: const TabBar(tabs: [
            Tab(icon: Icon(Icons.schema), text: 'Проверка схем'),
            Tab(icon: Icon(Icons.tune), text: 'Проверка уставок'),
          ]),
        ),
        body: TabBarView(children: [
          _page(AiCheckPanel(app: widget.app, kind: ReviewKind.scheme)),
          _page(AiCheckPanel(app: widget.app, kind: ReviewKind.settings)),
        ]),
      ),
    );
  }

  Widget _page(Widget child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(padding: const EdgeInsets.all(16), children: [child]),
        ),
      );
}
