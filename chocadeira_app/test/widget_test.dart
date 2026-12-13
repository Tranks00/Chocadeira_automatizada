import 'package:flutter_test/flutter_test.dart';
import 'package:chocadeira_app/app/app.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ChocadeiraApp());
    expect(find.byType(ChocadeiraApp), findsOneWidget);
  });
}
