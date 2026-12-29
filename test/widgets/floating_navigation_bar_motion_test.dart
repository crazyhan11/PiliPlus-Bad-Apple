import 'dart:ui' show PointerDeviceKind;

import 'package:PiliPlus/common/widgets/apple_dock_motion.dart';
import 'package:PiliPlus/common/widgets/floating_navigation_bar.dart';
import 'package:flutter/material.dart' hide NavigationIndicator;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('pointer capsule follows touch across FloatingNavigationBar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AppleDockMotion(
              child: FloatingNavigationBar(
                selectedIndex: 0,
                destinations: const [
                  FloatingNavigationDestination(
                    label: 'A',
                    icon: AppleDockMotionItem(child: Icon(Icons.home)),
                  ),
                  FloatingNavigationDestination(
                    label: 'B',
                    icon: AppleDockMotionItem(child: Icon(Icons.search)),
                  ),
                  FloatingNavigationDestination(
                    label: 'C',
                    icon: AppleDockMotionItem(child: Icon(Icons.person)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    const capsuleKey = ValueKey('floating-dock-pointer-capsule');
    expect(find.byKey(capsuleKey), findsNothing);
    expect(
      tester
          .widgetList<NavigationIndicator>(find.byType(NavigationIndicator))
          .any((indicator) => indicator.color != Colors.transparent),
      isTrue,
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('A')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 100));
    final anythingScaled = tester
        .widgetList<AnimatedScale>(find.byType(AnimatedScale))
        .any((widget) => widget.scale > 1.05);
    expect(anythingScaled, isTrue, reason: 'touch must reach AppleDockMotion');
    expect(find.byKey(capsuleKey), findsOneWidget);
    expect(
      tester
          .widgetList<NavigationIndicator>(find.byType(NavigationIndicator))
          .every((indicator) => indicator.color == Colors.transparent),
      isTrue,
    );
    final before = tester.getRect(find.byKey(capsuleKey));

    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    final after = tester.getRect(find.byKey(capsuleKey));
    expect(after.left, greaterThan(before.left));

    await gesture.up();
    await tester.pump();
    expect(find.byKey(capsuleKey), findsNothing);
  });
}
