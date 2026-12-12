import 'package:canvasguides/canvasguides.dart';
import 'package:canvasguides_example/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;

void main() {
  testWidgets('renders the CanvasGuides controls in desktop and compact windows', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final double width in [1024, 360]) {
      await tester.binding.setSurfaceSize(Size(width, 740));
      await tester.pumpWidget(const DemoApp());
      await tester.pump();
      expect(find.text('Alignment guides'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the shape stays reachable after shrinking the canvas and dragging again', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1024, 740));
    await tester.pumpWidget(const DemoApp());
    final Finder shape = find.byIcon(Icons.open_with);
    final Finder canvas = find.byType(GuideCanvas);
    await tester.drag(shape, const Offset(360, 0));
    await tester.pumpAndSettle();
    final double wideRight = tester.getRect(canvas).right;
    expect(tester.getCenter(shape).dx, greaterThan(wideRight - 68));

    await tester.binding.setSurfaceSize(const Size(320, 740));
    await tester.pumpAndSettle();
    final double start = tester.getCenter(shape).dx;
    expect(start, lessThan(tester.getRect(canvas).right));
    expect(shape.hitTestable(), findsOneWidget);
    await tester.drag(shape, const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(shape).dx, lessThan(start));
  });
}
