import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

bool _init = false;

/// Текст всех страниц PDF (пустая строка для страниц без текстового слоя).
Future<List<String>> extractPdfText(Uint8List bytes, String name) async {
  if (!_init) {
    await pdfrxFlutterInitialize();
    _init = true;
  }
  final doc = await PdfDocument.openData(bytes, sourceName: name);
  try {
    final out = <String>[];
    for (final p in doc.pages) {
      final t = await p.loadText();
      out.add(t?.fullText ?? '');
    }
    return out;
  } finally {
    await doc.dispose();
  }
}
