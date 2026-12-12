import 'dart:math' as math;
import 'dart:ui';

import 'package:canvasguides/canvasguides.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exercises alignment, grid and neighbour snapping.
void main() {
  test('indexed capture preserves original tie order and grid decisions', () {
    final math.Random random = math.Random(20260908);
    final List<AlignmentSnapLine> lines = List.unmodifiable([
      const AlignmentSnapLine(position: 99, kind: AlignmentSnapKind.guide),
      const AlignmentSnapLine(position: 101, kind: AlignmentSnapKind.guide),
      const AlignmentSnapLine(position: 99 + 5e-10, kind: AlignmentSnapKind.layer),
      for (int index = 0; index < 3000; index++) AlignmentSnapLine(position: random.nextInt(100000) / 7, kind: AlignmentSnapKind.values[index % 4]),
    ]);
    final AlignmentSnapTargets targets = AlignmentSnapTargets(vertical: lines, horizontal: lines.reversed.toList(), gridStep: 13, gridOrigin: const Offset(3, -4));
    for (int index = 0; index < 150; index++) {
      final Offset delta = index == 0 ? const Offset(100, 100) : Offset(random.nextDouble() * 20000, random.nextDouble() * 20000);
      final double threshold = switch (index % 5) {
        0 => 0,
        1 => 1,
        2 => 7,
        3 => 100000,
        _ => -1,
      };
      const Rect bounds = Rect.fromLTWH(-3, 5, 23, 47);
      final TranslationSnapResult actual = AlignmentSnapResolver.snapTranslation(rawDelta: delta, startBounds: bounds, targets: targets, threshold: threshold, additionalPoint: const Offset(17, 31));
      final ({double value, AlignmentSnapLine? line}) x = _linearSnap(
        delta.dx,
        [bounds.left + delta.dx, bounds.center.dx + delta.dx, bounds.right + delta.dx, 17 + delta.dx],
        targets.vertical,
        13,
        3,
        threshold,
      );
      final ({double value, AlignmentSnapLine? line}) y = _linearSnap(
        delta.dy,
        [bounds.top + delta.dy, bounds.center.dy + delta.dy, bounds.bottom + delta.dy, 31 + delta.dy],
        targets.horizontal,
        13,
        -4,
        threshold,
      );
      check(actual.delta).equals(Offset(x.value, y.value));
      check(actual.verticalLine?.position).equals(x.line?.position);
      check(actual.verticalLine?.kind).equals(x.line?.kind);
      check(actual.horizontalLine?.position).equals(y.line?.position);
      check(actual.horizontalLine?.kind).equals(y.line?.kind);
    }
  });

  group('AlignmentSnapResolver.snapPoint', () {
    test('snaps each coordinate independently inside the threshold', () {
      final PointSnapResult result = AlignmentSnapResolver.snapPoint(
        rawPoint: const Offset(19, 42),
        targets: const AlignmentSnapTargets(
          vertical: [
            AlignmentSnapLine(
              position: 20,
              kind: AlignmentSnapKind.guide,
            ),
          ],
          horizontal: [
            AlignmentSnapLine(
              position: 40,
              kind: AlignmentSnapKind.layer,
            ),
          ],
        ),
        threshold: 2,
      );

      check(result.point).equals(const Offset(20, 40));
      check(result.verticalLine?.kind).equals(AlignmentSnapKind.guide);
      check(result.horizontalLine?.kind).equals(AlignmentSnapKind.layer);
    });

    test('leaves coordinates outside the threshold untouched', () {
      final PointSnapResult result = AlignmentSnapResolver.snapPoint(
        rawPoint: const Offset(16, 36),
        targets: const AlignmentSnapTargets(
          vertical: [
            AlignmentSnapLine(
              position: 20,
              kind: AlignmentSnapKind.guide,
            ),
          ],
          horizontal: [
            AlignmentSnapLine(
              position: 40,
              kind: AlignmentSnapKind.layer,
            ),
          ],
        ),
        threshold: 3,
      );

      check(result.point).equals(const Offset(16, 36));
      check(result.verticalLine).isNull;
      check(result.horizontalLine).isNull;
    });

    test('prefers an authored guide over an equally close grid line', () {
      final PointSnapResult result = AlignmentSnapResolver.snapPoint(
        rawPoint: const Offset(9.5, 0),
        targets: const AlignmentSnapTargets(
          vertical: [
            AlignmentSnapLine(
              position: 10,
              kind: AlignmentSnapKind.guide,
            ),
          ],
          gridStep: 10,
        ),
        threshold: 1,
      );

      check(result.point.dx).equals(10);
      check(result.verticalLine?.kind).equals(AlignmentSnapKind.guide);
    });

    test('measures grid subdivisions from the configured ruler origin', () {
      final PointSnapResult result = AlignmentSnapResolver.snapPoint(
        rawPoint: const Offset(14, 33),
        targets: const AlignmentSnapTargets(
          gridStep: 10,
          gridOrigin: Offset(5, 2),
        ),
        threshold: 2,
      );

      check(result.point).equals(const Offset(15, 32));
      check(result.verticalLine?.kind).equals(AlignmentSnapKind.grid);
      check(result.horizontalLine?.kind).equals(AlignmentSnapKind.grid);
    });

    test('does not alter an axis disabled by a one-dimensional handle', () {
      final PointSnapResult result = AlignmentSnapResolver.snapPoint(
        rawPoint: const Offset(9, 9),
        targets: const AlignmentSnapTargets(
          vertical: [
            AlignmentSnapLine(
              position: 10,
              kind: AlignmentSnapKind.guide,
            ),
          ],
          horizontal: [
            AlignmentSnapLine(
              position: 10,
              kind: AlignmentSnapKind.guide,
            ),
          ],
        ),
        threshold: 2,
        verticalEnabled: false,
      );

      check(result.point).equals(const Offset(10, 9));
      check(result.verticalLine?.position).equals(10);
      check(result.horizontalLine).isNull;
    });
  });

  group('AlignmentSnapResolver.snapTranslation', () {
    test('compares both rectangle edges and its centre', () {
      final TranslationSnapResult result = AlignmentSnapResolver.snapTranslation(
        rawDelta: const Offset(14, 7),
        startBounds: const Rect.fromLTWH(0, 0, 10, 10),
        targets: const AlignmentSnapTargets(
          vertical: [
            AlignmentSnapLine(
              position: 20,
              kind: AlignmentSnapKind.layer,
            ),
          ],
        ),
        threshold: 2,
      );

      check(result.delta).equals(const Offset(15, 7));
      check(result.verticalLine?.position).equals(20);
    });

    test('also compares a movable transform reference point', () {
      final TranslationSnapResult result = AlignmentSnapResolver.snapTranslation(
        rawDelta: const Offset(18, 0),
        startBounds: const Rect.fromLTWH(20, 0, 10, 10),
        additionalPoint: Offset.zero,
        targets: const AlignmentSnapTargets(
          vertical: [
            AlignmentSnapLine(
              position: 20,
              kind: AlignmentSnapKind.document,
            ),
          ],
        ),
        threshold: 2,
      );

      check(result.delta).equals(const Offset(20, 0));
      check(result.verticalLine?.position).equals(20);
    });

    test('does not alter an axis disabled by a constrained gesture', () {
      final TranslationSnapResult result = AlignmentSnapResolver.snapTranslation(
        rawDelta: const Offset(9, 9),
        startBounds: const Rect.fromLTWH(0, 0, 10, 10),
        targets: const AlignmentSnapTargets(
          vertical: [
            AlignmentSnapLine(
              position: 10,
              kind: AlignmentSnapKind.guide,
            ),
          ],
          horizontal: [
            AlignmentSnapLine(
              position: 10,
              kind: AlignmentSnapKind.guide,
            ),
          ],
        ),
        threshold: 2,
        horizontalEnabled: false,
      );

      check(result.delta).equals(const Offset(9, 10));
      check(result.verticalLine).isNull;
      check(result.horizontalLine?.position).equals(10);
    });
  });
}

/// Pre-indexing linear reference, preserving distance and priority semantics.
({double value, AlignmentSnapLine? line}) _linearSnap(double raw, List<double> moving, List<AlignmentSnapLine> lines, double step, double origin, double threshold) {
  double value = raw;
  double distance = double.infinity;
  AlignmentSnapLine? chosen;
  for (final double coordinate in moving) {
    for (final AlignmentSnapLine line in [...lines, AlignmentSnapLine(position: origin + ((coordinate - origin) / step).roundToDouble() * step, kind: AlignmentSnapKind.grid)]) {
      final double correction = line.position - coordinate;
      final double candidate = correction.abs();
      if (candidate <= threshold && (candidate < distance || (candidate - distance).abs() <= 1e-9 && line.kind.index < (chosen?.kind.index ?? 5))) {
        value = raw + correction;
        distance = candidate;
        chosen = line;
      }
    }
  }
  return (value: value, line: chosen);
}
