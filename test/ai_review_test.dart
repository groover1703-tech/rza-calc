import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rza_calc/core/ai_review.dart';
import 'package:rza_calc/core/findings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('запрос и разбор потокового ответа', () async {
    late Map<String, dynamic> sent;
    late Map<String, String> headers;
    final answer = jsonEncode({
      'summary': 'Схема ячейки ввода, Алтей-01.',
      'findings': [
        {'severity': 'note', 'location': 'Штамп', 'problem': 'Нет даты', 'fix': 'Заполнить', 'basis': 'ГОСТ 21.101'},
        {'severity': 'error', 'location': 'Лист 3, X10', 'problem': 'A/B перепутаны', 'fix': 'G,B,A,R', 'basis': 'РЭ рис. Б.1'},
      ],
      'notes': ['Лист 5 нечитаем'],
    });
    final half = answer.length ~/ 2;
    String ev(Map<String, dynamic> m) => 'event: ${m['type']}\ndata: ${jsonEncode(m)}\n\n';
    final sse = ev({'type': 'message_start', 'message': {}}) +
        ev({'type': 'content_block_delta', 'index': 0, 'delta': {'type': 'text_delta', 'text': answer.substring(0, half)}}) +
        ev({'type': 'content_block_delta', 'index': 0, 'delta': {'type': 'text_delta', 'text': answer.substring(half)}}) +
        ev({'type': 'message_delta', 'delta': {'stop_reason': 'end_turn'}}) +
        ev({'type': 'message_stop'});
    final client = MockClient.streaming((req, body) async {
      headers = req.headers;
      sent = jsonDecode(await body.bytesToString()) as Map<String, dynamic>;
      return http.StreamedResponse(Stream.value(utf8.encode(sse)), 200);
    });
    final r = await reviewPdf(
        apiKey: 'k', pdfBytes: [1, 2, 3], fileName: 'x.pdf', kind: ReviewKind.scheme, client: client);
    expect(headers['x-api-key'], 'k');
    expect(headers['anthropic-version'], apiVersion);
    expect(sent['model'], 'claude-opus-5-5');
    expect(sent['stream'], true);
    final content = (sent['messages'] as List).first['content'] as List;
    expect(content.first['type'], 'document');
    expect((sent['system'] as List).last['cache_control'], isNotNull);
    expect(r.findings.first.severity, Severity.error); // отсортировано
    expect(r.notes.single, 'Лист 5 нечитаем');
  });

  test('ошибка 401', () async {
    final client = MockClient((_) async => http.Response('{"error":{"message":"bad"}}', 401));
    expect(
        () => reviewPdf(apiKey: 'k', pdfBytes: [1], fileName: 'x.pdf', kind: ReviewKind.settings, client: client),
        throwsA(isA<ReviewException>()));
  });
}
