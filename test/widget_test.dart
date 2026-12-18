import 'package:flutter_test/flutter_test.dart';
import 'package:rza_calc/main.dart';
import 'package:rza_calc/state.dart';

void main() {
  testWidgets('Две вкладки и выбор PDF', (tester) async {
    await tester.pumpWidget(RzaApp(app: AppState()));
    expect(find.text('Проверка схем'), findsOneWidget);
    expect(find.text('Проверка уставок'), findsOneWidget);
    expect(find.text('Выбрать PDF'), findsOneWidget);
    await tester.tap(find.text('Проверка уставок'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
