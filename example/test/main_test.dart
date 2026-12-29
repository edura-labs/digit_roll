import 'package:digit_roll_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() => testWidgets('money that comes in rolls the balance up', (tester) async {
      await tester.pumpWidget(const ExampleApp());
      expect(find.bySemanticsLabel('₦ 987,650.50'), findsOneWidget);
      await tester.tap(find.text('Receive'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('₦ 999,996.25'), findsOneWidget);
      await tester.tap(find.text('Receive'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('₦ 1,012,342.00'), findsOneWidget);
    });
