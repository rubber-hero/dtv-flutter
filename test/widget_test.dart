import 'package:dtv_flutter/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DTV Flutter app boots and renders floating navigation dock',
      (tester) async {
    await tester.pumpWidget(const DtvApp());
    await tester.pumpAndSettle();

    expect(find.text('关注'), findsWidgets);
    expect(find.text('斗鱼'), findsOneWidget);
    expect(find.text('虎牙'), findsOneWidget);
    expect(find.text('抖音'), findsOneWidget);
    expect(find.text('B站'), findsOneWidget);
  });
}
