import 'package:dtv_flutter/main.dart';
import 'package:dtv_flutter/widgets/floating_dock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('DTV Flutter app boots and renders floating navigation dock',
      (tester) async {
    await tester.pumpWidget(const DtvApp());
    await tester.pump(const Duration(milliseconds: 300));

    final dock = find.byType(FloatingNavDock);
    expect(dock, findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('关注')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('斗鱼')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('虎牙')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('抖音')), findsOneWidget);
    expect(find.descendant(of: dock, matching: find.text('B站')), findsOneWidget);
  });
}
