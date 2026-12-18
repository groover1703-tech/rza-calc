/// Проверка PDF (схемы или уставок) через Claude API: PDF + база знаний МТ → список замечаний (JSON).
/// Dart не имеет официального SDK Anthropic, поэтому используется прямой HTTP-запрос к Messages API
/// со стримингом (SSE), чтобы длинные ответы не упирались в таймауты.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import 'findings.dart';

const apiUrl = 'https://api.anthropic.com/v1/messages';
const apiVersion = '2026-10-21';
const defaultModel = 'claude-opus-5-5';

enum ReviewKind { scheme, settings }

// База знаний подобрана так, чтобы запрос не превышал лимиты токенов в минуту у новых аккаунтов API.
const _kbScheme = [
  'klemmy.md',
  'obzor_shem.md',
  '00_README.md',
];

const _kbSettings = [
  '00_README.md',
  '01_metodika_obshie_TO_MTZ_napravl.md',
  '02_metodika_LZSh_ZDZ_TT_ZOF_OZZ_napryazh.md',
  '05_ustavki_Lyutik_LyutikPlus_GARA.md',
  '06_ustavki_Altey01_BZP_KSZ.md',
];

Future<String> loadKnowledge(ReviewKind kind) async {
  final files = kind == ReviewKind.scheme ? _kbScheme : _kbSettings;
  final b = StringBuffer();
  for (final f in files) {
    final t = await rootBundle.loadString('assets/kb/$f');
    b.writeln('<document name="$f">\n$t\n</document>');
  }
  return b.toString();
}

const _role = '''
Ты — опытный инженер-наладчик РЗА, проверяющий проектную документацию 6–35 кВ на терминалах НПП «Микропроцессорные технологии» (Алтей-01, Лютик, Лютик-плюс, а также Алтей-БЗП/КСЗ/ОЗТ/УЗТ, ИРИС).
Ниже база знаний: свод правил по «Методическим указаниям по расчёту и выбору уставок Алтей и Лютик 6–35 кВ» (МТ, ред. 15.11.2026, далее МУ) и руководствам по эксплуатации (РЭ) терминалов, карты клемм по РЭ и разбор типового оформления схем.
Правила работы:
- Опирайся на базу знаний, ПУЭ, Приказ Минэнерго № 546, ГОСТ 2.702, ГОСТ 2.710, ГОСТ 21.101, ГОСТ 21.613. В обосновании указывай конкретный источник: номер формулы или пункта МУ, раздел/таблицу/страницу РЭ, пункт ПУЭ или ГОСТ.
- В базе знаний отмечены известные опечатки источников (множитель 3 в ёмкостном токе, характеристика RI и др.) — учитывай их как там описано.
- Не выдумывай: если значение на листе не читается или данных недостаточно для вывода, не делай замечание, а добавь пункт в notes.
- Каждое замечание должно быть конкретным: где именно (лист, позиционное обозначение, клемма, цепь, уставка) и что именно не так. Не пиши общих советов.
- severity: error — приведёт к неправильной работе, отказу или ложному срабатыванию, нарушает РЭ/ПУЭ; warning — расхождение, неточность или риск, требующий проверки; note — улучшение оформления или рекомендация.
- Пиши по-русски, кратко и по делу.
''';

const _schemeTask = '''
Проверь приложенную схему (PDF). Что проверять:
1. Подключение терминалов по РЭ: номера разъёмов и клемм токовых цепей, цепей напряжения, дискретных входов (полярность, общие точки), выходных реле, питания, RS-485 (порядок G/B/A/R для Алтей-01 и R/A/B/G для Лютика), ВОД, дешунтирования. Соответствие кода исполнения терминала задействованным модулям.
2. Цепи ТТ и ТН: полярность (начала обмоток), заземление вторичных цепей в одной точке, отсутствие разрыва токовых цепей (испытательные блоки, закорачивание), схема соединения ТТ и ТТНП, защита цепей ТН автоматами, соответствие номиналов.
3. Логика управления: цепи включения/отключения, блокировки, РПО/РПВ, контроль цепей управления, ЛЗШ, ЗДЗ, УРОВ, АПВ/АВР — соответствие назначению входов/выходов терминала и друг другу.
4. Согласованность листов: одни и те же обозначения, номера проводов и клемм на разных листах, перечень элементов, ссылки между листами.
5. Оформление по ГОСТ: основная надпись (штамп), обозначения элементов, маркировка цепей. Оформление — только как note, если не влияет на работу.
''';

const _settingsTask = '''
Проверь приложенный документ с уставками (PDF: бланк/карта уставок, расчёт уставок или таблица). Что проверять:
1. Для каждой уставки: попадание в диапазон и кратность шагу по таблицам РЭ соответствующего терминала; единицы (первичные/вторичные), коэффициенты трансформации ТТ/ТТНП/ТН.
2. Расчёт по МУ, если в документе есть исходные данные (токи КЗ, рабочие токи, ёмкостные токи, параметры трансформаторов, двигателей): отстройка (kотс, kсзп, kв, kбтн, kбр и т.д.), чувствительность (kч по ПУЭ и Приказу 546), ступени селективности Δt, выдержки времени. Пересчитай и покажи в обосновании формулу и числа.
3. Согласованность между ступенями и смежными защитами, программные ключи (В...), логика АПВ/АВР/ЛЗШ/УРОВ.
4. Явные противоречия и пропуски (защита введена без уставки, уставка введённой защиты по умолчанию и т.п.).
В поле location укажи присоединение, функцию и уставку (например «Ф-5, МТЗ 1, Iмтз 1»).
''';

Map<String, dynamic> get _schema => {
      'type': 'object',
      'additionalProperties': false,
      'required': ['summary', 'findings', 'notes'],
      'properties': {
        'summary': {
          'type': 'string',
          'description': 'Кратко: что за документ, какие терминалы и присоединения, общий вывод (2–4 предложения).'
        },
        'findings': {
          'type': 'array',
          'items': {
            'type': 'object',
            'additionalProperties': false,
            'required': ['severity', 'location', 'problem', 'fix', 'basis'],
            'properties': {
              'severity': {
                'type': 'string',
                'enum': ['error', 'warning', 'note']
              },
              'location': {'type': 'string'},
              'problem': {'type': 'string'},
              'fix': {'type': 'string'},
              'basis': {'type': 'string'},
            },
          },
        },
        'notes': {
          'type': 'array',
          'items': {'type': 'string'},
          'description': 'Что не удалось проверить или прочитать, какие данные нужны.'
        },
      },
    };

class ReviewException implements Exception {
  final String message;
  ReviewException(this.message);
  @override
  String toString() => message;
}

/// Ход проверки для индикатора: сколько символов ответа получено.
typedef Progress = void Function(String stage, int chars);

Future<Report> reviewPdf({
  required String apiKey,
  required List<int> pdfBytes,
  required String fileName,
  required ReviewKind kind,
  String extra = '',
  String model = defaultModel,
  Progress? onProgress,
  http.Client? client,
}) async {
  if (apiKey.trim().isEmpty) {
    throw ReviewException('Не задан API-ключ Claude (кнопка «Ключ API» вверху).');
  }
  if (pdfBytes.length > 30 * 1024 * 1024) {
    throw ReviewException('PDF больше 30 МБ — разделите файл на части.');
  }
  onProgress?.call('Подготовка базы знаний', 0);
  final kb = await loadKnowledge(kind);
  final task = kind == ReviewKind.scheme ? _schemeTask : _settingsTask;
  final body = {
    'model': model,
    'max_tokens': 64000,
    'stream': true,
    'fallbacks': 'default',
    'output_config': {
      'effort': 'high',
      'format': {'type': 'json_schema', 'schema': _schema},
    },
    'system': [
      {'type': 'text', 'text': _role},
      {
        'type': 'text',
        'text': kb,
        'cache_control': {'type': 'ephemeral'},
      },
    ],
    'messages': [
      {
        'role': 'user',
        'content': [
          {
            'type': 'document',
            'source': {
              'type': 'base64',
              'media_type': 'application/pdf',
              'data': base64Encode(pdfBytes),
            },
            'title': fileName,
          },
          {
            'type': 'text',
            'text': task +
                (extra.trim().isEmpty
                    ? ''
                    : '\nДополнительные сведения от инженера:\n${extra.trim()}'),
          },
        ],
      },
    ],
  };

  final c = client ?? http.Client();
  try {
    final req = http.Request('POST', Uri.parse(apiUrl))
      ..headers.addAll({
        'content-type': 'application/json',
        'x-api-key': apiKey.trim(),
        'anthropic-version': apiVersion,
        'anthropic-beta': 'server-side-fallback-2026-07-01',
      })
      ..body = jsonEncode(body);
    onProgress?.call('Отправка PDF', 0);
    final resp = await c.send(req).timeout(const Duration(minutes: 3));
    if (resp.statusCode != 200) {
      final text = await resp.stream.bytesToString();
      throw ReviewException(_httpError(resp.statusCode, text));
    }
    final out = StringBuffer();
    String? stopReason;
    String? streamError;
    await for (final line in resp.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(const Duration(minutes: 5))) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data.isEmpty) continue;
      final Map<String, dynamic> ev;
      try {
        ev = jsonDecode(data) as Map<String, dynamic>;
      } catch (_) {
        continue;
      }
      switch (ev['type']) {
        case 'content_block_delta':
          final d = ev['delta'] as Map<String, dynamic>?;
          if (d?['type'] == 'text_delta') {
            out.write(d!['text'] as String);
            onProgress?.call('Анализ', out.length);
          }
        case 'message_start':
          onProgress?.call('Анализ', 0);
        case 'message_delta':
          final d = ev['delta'] as Map<String, dynamic>?;
          stopReason = (d?['stop_reason'] as String?) ?? stopReason;
        case 'error':
          final e = ev['error'] as Map<String, dynamic>?;
          streamError = (e?['message'] as String?) ?? 'ошибка сервера';
      }
    }
    if (streamError != null) {
      throw ReviewException('Сервер Claude вернул ошибку: $streamError. Повторите позже.');
    }
    if (stopReason == 'refusal') {
      throw ReviewException('Модель отказалась обрабатывать документ. Попробуйте другой файл или часть листов.');
    }
    if (stopReason == 'max_tokens') {
      throw ReviewException('Ответ слишком длинный — разделите PDF на части и проверьте по отдельности.');
    }
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(out.toString()) as Map<String, dynamic>;
    } catch (_) {
      throw ReviewException('Не удалось разобрать ответ модели. Повторите проверку.');
    }
    final findings = ((j['findings'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(Finding.fromJson)
        .toList()
      ..sort((a, b) => a.severity.index.compareTo(b.severity.index));
    return Report(
      title: kind == ReviewKind.scheme ? 'Отчёт о проверке схемы' : 'Отчёт о проверке уставок',
      fileName: fileName,
      summary: (j['summary'] ?? '') as String,
      findings: findings,
      notes: ((j['notes'] as List?) ?? const []).map((e) => '$e').toList(),
    );
  } on TimeoutException {
    throw ReviewException('Превышено время ожидания ответа. Проверьте интернет и повторите.');
  } on http.ClientException catch (e) {
    throw ReviewException('Нет связи с сервером Claude: ${e.message}');
  } finally {
    if (client == null) c.close();
  }
}

String _httpError(int code, String body) {
  String msg = body;
  try {
    final j = jsonDecode(body) as Map<String, dynamic>;
    msg = ((j['error'] as Map<String, dynamic>?)?['message'] as String?) ?? body;
  } catch (_) {}
  return switch (code) {
    401 => 'Неверный API-ключ (401). Проверьте ключ в настройках.',
    403 => 'Доступ запрещён (403): $msg',
    413 => 'Файл слишком большой для отправки (413). Разделите PDF.',
    429 => 'Превышен лимит токенов в минуту для вашего аккаунта API (429). Подождите минуту и повторите; '
        'при повторении пополните баланс на console.anthropic.com — лимиты растут с уровнем аккаунта.',
    529 || 503 => 'Сервис Claude перегружен ($code). Повторите позже.',
    _ => 'Ошибка API ($code): $msg',
  };
}
