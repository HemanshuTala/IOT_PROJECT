import 'package:flutter_test/flutter_test.dart';
import 'package:smart_vision_goggles/main.dart';

void main() {
  testWidgets('Smart Vision Goggles smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartVisionGogglesApp());
    expect(find.textContaining('THIRDEYE AI'), findsOneWidget);
  });
}
