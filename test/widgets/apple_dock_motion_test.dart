import 'dart:ui' show PointerDeviceKind;

import 'package:PiliPlus/common/widgets/apple_dock_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('touch swipe still switches a scrollable TabBar', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: _TabHost()));
    await tester.pumpAndSettle();
    final before = tester
        .state<_TabHostState>(find.byType(_TabHost))
        .controller;
    expect(before.index, 0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('T1')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(-55, 0));
    await tester.pump(const Duration(milliseconds: 60));
    final scales = tester
        .widgetList<AnimatedScale>(find.byType(AnimatedScale))
        .map((widget) => widget.scale)
        .toList();
    expect(scales.any((scale) => scale > 1.05), isTrue);
    await tester.pumpAndSettle();
    expect(before.index, 1);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(before.index, 1);
  });

  testWidgets('touch drag invokes swipe and magnifies dock items', (
    tester,
  ) async {
    final swipes = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              height: 60,
              child: AppleDockMotion(
                onSwipe: swipes.add,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final label in ['A', 'B', 'C'])
                      AppleDockMotionItem(child: Text(label)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('B')),
      kind: PointerDeviceKind.touch,
    );
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(-70, 0));
    await tester.pump(const Duration(milliseconds: 100));

    final scales = tester
        .widgetList<AnimatedScale>(find.byType(AnimatedScale))
        .map((widget) => widget.scale)
        .toList();
    expect(scales.any((scale) => scale > 1.05), isTrue);

    await gesture.up();
    await tester.pump();
    expect(swipes, [1]);
  });
}

class _TabHost extends StatefulWidget {
  const _TabHost();

  @override
  State<_TabHost> createState() => _TabHostState();
}

class _TabHostState extends State<_TabHost>
    with SingleTickerProviderStateMixin {
  late final controller = TabController(length: 3, vsync: this);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          AppleDockMotion(
            onSwipe: (direction) {
              final next = (controller.index + direction).clamp(0, 2);
              if (next != controller.index) controller.animateTo(next);
            },
            child: TabBar(
              controller: controller,
              isScrollable: true,
              tabs: [
                for (final label in ['T0', 'T1', 'T2'])
                  Tab(child: AppleDockMotionItem(child: Text(label))),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: controller,
              children: const [
                Center(child: Text('P0')),
                Center(child: Text('P1')),
                Center(child: Text('P2')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
