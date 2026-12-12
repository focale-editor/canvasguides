import 'package:canvasguides/canvasguides.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Exercises ruler gestures, keyboard guides and displayed units.
void main() {
  testWidgets('rulers map scaled positions and release one edit on drop', (tester) async {
    List<CanvasGuide> guides = [];
    int count = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => GuideCanvas(
              zoom: 2,
              origin: const Offset(5, 10),
              guides: guides,
              onChanged: (value) => update(() {
                count++;
                guides = value;
              }),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    final TestGesture drag = await tester.startGesture(const Offset(90, 15));
    await drag.moveTo(const Offset(90, 80));
    await tester.pump();
    await drag.moveTo(const Offset(90, 140));
    expect(count, 0);
    await drag.up();
    await tester.pump();
    expect(count, 1);
    expect(guides.single.axis, Axis.horizontal);
    expect(guides.single.position, 50);
    await tester.dragFrom(const Offset(90, 140), const Offset(0, -130));
    await tester.pump();
    expect(guides, isEmpty);
  });
  testWidgets('pointer cancellation and Escape both abandon a draft guide', (tester) async {
    int commits = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GuideCanvas(
            guides: const [],
            onChanged: (_) => commits++,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    for (final bool escape in [true, false]) {
      final TestGesture drag = await tester.startGesture(const Offset(90, 15));
      await drag.moveTo(const Offset(90, 80));
      await tester.pump();
      if (escape) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await drag.moveTo(const Offset(90, 120));
        await drag.up();
      } else {
        await drag.cancel();
      }
      await tester.pump();
      expect(commits, 0);
    }
  });

  testWidgets('keyboard can add, move and delete guides', (tester) async {
    List<CanvasGuide> guides = [const CanvasGuide(Axis.vertical, 100)];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => GuideCanvas(guides: guides, onChanged: (value) => update(() => guides = value), child: const SizedBox.expand()),
          ),
        ),
      ),
    );
    final Focus line = tester.widget<Focus>(find.descendant(of: _guide('100.00'), matching: find.byType(Focus)).first);
    final BuildContext focusContext = tester.element(find.descendant(of: _guide('100.00'), matching: find.byType(MouseRegion)).first);
    expect(line.canRequestFocus, isTrue);
    Focus.of(focusContext).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(guides.single.position, 101);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(guides, isEmpty);
    Focus.of(tester.element(find.descendant(of: find.byKey(const ValueKey(Axis.vertical)), matching: find.byType(MouseRegion)).first)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(guides.single.axis, Axis.vertical);
  });

  testWidgets('deleting a focused guide does not move focus to its neighbour', (tester) async {
    List<CanvasGuide> guides = [const CanvasGuide(Axis.vertical, 100), const CanvasGuide(Axis.vertical, 200)];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => GuideCanvas(guides: guides, onChanged: (value) => update(() => guides = value), child: const SizedBox.expand()),
          ),
        ),
      ),
    );
    Focus.of(tester.element(find.descendant(of: _guide('100.00'), matching: find.byType(MouseRegion)).first)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(guides.single.position, 200);
  });

  testWidgets('guide values and spacing labels use displayed units', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GuideCanvas(unitsPerTick: 10, guides: const [CanvasGuide(Axis.vertical, 100)], onChanged: (_) {}, child: const SizedBox.expand()),
        ),
      ),
    );
    expect(_guide('10.00'), findsOneWidget);
  });
}

/// Finds the semantics node announcing a guide at [value].
Finder _guide(String value) => find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.value == value);
