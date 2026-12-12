import 'dart:ui';

import 'package:canvasguides/canvasguides.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercises equal-spacing detection between neighbouring objects.
void main() {
  const Rect moving = Rect.fromLTWH(0, 0, 10, 10);
  const List<Rect> neighbours = [
    Rect.fromLTWH(0, 0, 10, 10),
    Rect.fromLTWH(70, 0, 20, 10),
    Rect.fromLTWH(20, 100, 10, 10),
    Rect.fromLTWH(57, 100, 10, 10),
  ];

  test('measures facing gaps and attracts only within the gesture tolerance', () {
    /// Snaps a horizontal move of [x] against the neighbours and [vertical] guides.
    MoveSnapResult move(double x, {List<AlignmentSnapLine> vertical = const []}) => MoveSnapResolver.snapMove(
      documentDelta: Offset(x, 0),
      startDocumentBounds: moving,
      targets: AlignmentSnapTargets(neighbours: neighbours, vertical: vertical),
      snapThreshold: 3,
    );
    check(move(23).documentDelta.dx).equals(23);
    check(move(23).spacing.map((item) => item.distance).toList()).deepEquals([13.0, 37.0]);
    check(move(37).documentDelta.dx).equals(35);
    check(move(37).spacing.map((item) => item.distance).toList()).deepEquals([25.0, 25.0]);
    final MoveSnapResult guide = move(37, vertical: [const AlignmentSnapLine(position: 38, kind: AlignmentSnapKind.guide)]);
    check(guide.documentDelta.dx).equals(38);
    check(guide.spacing.map((item) => item.distance).toList()).deepEquals([28.0, 22.0]);
  });

  test('vertical gaps follow axis locks and are recalculated after pixel snapping', () {
    final MoveSnapResult result = MoveSnapResolver.snapMove(
      documentDelta: const Offset(0.1, 19.9),
      startDocumentBounds: moving,
      targets: const AlignmentSnapTargets(neighbours: [Rect.fromLTWH(0, 0, 10, 10), Rect.fromLTWH(0, 41, 10, 10)]),
      snapThreshold: 2,
      snapToPixels: true,
      constrainToAxis: true,
    );
    check(result.documentDelta).equals(const Offset(0, 21));
    check(result.spacing.map((item) => item.distance).toList()).deepEquals([11.0, 10.0]);
  });
}
