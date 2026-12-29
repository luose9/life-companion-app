import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_companion_app/widgets/companion_theme.dart';
import 'package:life_companion_app/widgets/first_action.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('小屏大字下可以操作空页面 $brightness', (tester) async {
      var count = 0;
      await tester.pumpWidget(MaterialApp(
        theme: companionTheme(brightness),
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: SizedBox(
              width: 280, height: 200,
              child: FirstAction(Icons.spa_outlined, '现在是什么感受？',
                  '可以点上方表情，也可以慢慢写下来。',
                  label: '详细记录', onTap: () => count++),
            ),
          ),
        ),
      ));
      final button = find.text('详细记录');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      expect(count, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
