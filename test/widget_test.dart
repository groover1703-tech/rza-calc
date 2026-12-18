import 'package:flutter_test/flutter_test.dart';
import 'package:rza_calc/main.dart';
import 'package:rza_calc/state.dart';

void main() {
  testWidgets('Приложение запускается и показывает вкладки', (tester) async {
    await tester.pumpWidget(RzaApp(app: AppState()));
    expect(find.text('Уставки'), findsWidgets);
    expect(find.text('ОЗЗ'), findsWidgets);
    expect(find.text('Терминал'), findsOneWidget);
    for (final tab in ['ОЗЗ', 'Сеть', 'Проверка', 'База']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.textContaining('АПвП'), findsWidgets);
  });
}
