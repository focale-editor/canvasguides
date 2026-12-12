import 'dart:ui';

import 'package:meta/meta.dart';

/// The source of one axis-aligned snapping line.
enum AlignmentSnapKind {
  /// An authored document guide.
  guide,

  /// An edge or centre exposed by another layer.
  layer,

  /// A persistent slice boundary.
  slice,

  /// A document edge or centre.
  document,

  /// A subdivision of the configurable grid.
  grid,
}

/// One vertical or horizontal line that a gesture may capture.
@immutable
final class AlignmentSnapLine {
  /// Coordinate of this line in document pixels.
  final double position;

  /// Feature that contributed this line.
  final AlignmentSnapKind kind;

  /// Creates one snap line.
  const AlignmentSnapLine({required this.position, required this.kind});
}

/// Axis-aligned targets captured at the start of one pointer gesture.
@immutable
final class AlignmentSnapTargets {
  /// Lines that capture horizontal coordinates and paint vertically.
  final List<AlignmentSnapLine> vertical;

  /// Lines that capture vertical coordinates and paint horizontally.
  final List<AlignmentSnapLine> horizontal;

  /// Visible stationary object bounds used by spacing guides during moves.
  final List<Rect> neighbours;

  /// Distance between grid subdivisions, or `null` when grid snapping is off.
  final double? gridStep;

  /// Document-space point from which regular grid subdivisions are measured.
  final Offset gridOrigin;

  /// Creates an immutable set of gesture targets.
  ///
  /// Lists must remain unchanged throughout the gesture. Their positional
  /// indices are built lazily and released with the captured lists.
  const AlignmentSnapTargets({
    this.vertical = const [],
    this.horizontal = const [],
    this.neighbours = const [],
    this.gridStep,
    this.gridOrigin = Offset.zero,
  });

  /// Whether this target set cannot affect a gesture.
  bool get isEmpty => vertical.isEmpty && horizontal.isEmpty && neighbours.isEmpty && gridStep == null;
}

/// A snapped point and the lines that should be displayed for it.
@immutable
final class PointSnapResult {
  /// Effective point after independent axis snapping.
  final Offset point;

  /// Captured vertical line, if any.
  final AlignmentSnapLine? verticalLine;

  /// Captured horizontal line, if any.
  final AlignmentSnapLine? horizontalLine;

  /// Creates one point-snapping result.
  const PointSnapResult({
    required this.point,
    this.verticalLine,
    this.horizontalLine,
  });
}

/// A snapped rectangle translation and its visible alignment lines.
@immutable
final class TranslationSnapResult {
  /// Effective translation from the fixed gesture origin.
  final Offset delta;

  /// Captured vertical line, if any.
  final AlignmentSnapLine? verticalLine;

  /// Captured horizontal line, if any.
  final AlignmentSnapLine? horizontalLine;

  /// Creates one translation-snapping result.
  const TranslationSnapResult({
    required this.delta,
    this.verticalLine,
    this.horizontalLine,
  });
}

/// Resolves snapping without depending on widgets or mutable state.
abstract final class AlignmentSnapResolver {
  /// Distance, in screen pixels, within which a dragged point or edge is drawn to a snapping line.
  ///
  /// Divided by the zoom, it gives the same reach on screen at every magnification.
  static const double screenThreshold = 8;

  /// Weakly retains one position index per immutable captured axis.
  static final Expando<_SnapLineIndex> _indices = Expando<_SnapLineIndex>();

  /// Snaps [rawPoint] independently to the nearest x and y targets.
  static PointSnapResult snapPoint({
    required Offset rawPoint,
    required AlignmentSnapTargets targets,
    required double threshold,
    bool horizontalEnabled = true,
    bool verticalEnabled = true,
  }) {
    final _AxisSnap horizontal = horizontalEnabled
        ? _snapCoordinate(
            rawValue: rawPoint.dx,
            movingValues: [rawPoint.dx],
            lines: targets.vertical,
            gridStep: targets.gridStep,
            gridOrigin: targets.gridOrigin.dx,
            threshold: threshold,
          )
        : _AxisSnap(value: rawPoint.dx);
    final _AxisSnap vertical = verticalEnabled
        ? _snapCoordinate(
            rawValue: rawPoint.dy,
            movingValues: [rawPoint.dy],
            lines: targets.horizontal,
            gridStep: targets.gridStep,
            gridOrigin: targets.gridOrigin.dy,
            threshold: threshold,
          )
        : _AxisSnap(value: rawPoint.dy);
    return PointSnapResult(
      point: Offset(horizontal.value, vertical.value),
      verticalLine: horizontal.line,
      horizontalLine: vertical.line,
    );
  }

  /// Snaps a translated [startBounds] by comparing its edges and centre.
  ///
  /// [additionalPoint] participates as another moving candidate, allowing a
  /// user-positioned transform reference point to capture the same targets.
  static TranslationSnapResult snapTranslation({
    required Offset rawDelta,
    required Rect startBounds,
    required AlignmentSnapTargets targets,
    required double threshold,
    bool horizontalEnabled = true,
    bool verticalEnabled = true,
    Offset? additionalPoint,
  }) {
    final _AxisSnap horizontal = horizontalEnabled
        ? _snapCoordinate(
            rawValue: rawDelta.dx,
            movingValues: [
              startBounds.left + rawDelta.dx,
              startBounds.center.dx + rawDelta.dx,
              startBounds.right + rawDelta.dx,
              if (additionalPoint != null) additionalPoint.dx + rawDelta.dx,
            ],
            lines: targets.vertical,
            gridStep: targets.gridStep,
            gridOrigin: targets.gridOrigin.dx,
            threshold: threshold,
          )
        : _AxisSnap(value: rawDelta.dx);
    final _AxisSnap vertical = verticalEnabled
        ? _snapCoordinate(
            rawValue: rawDelta.dy,
            movingValues: [
              startBounds.top + rawDelta.dy,
              startBounds.center.dy + rawDelta.dy,
              startBounds.bottom + rawDelta.dy,
              if (additionalPoint != null) additionalPoint.dy + rawDelta.dy,
            ],
            lines: targets.horizontal,
            gridStep: targets.gridStep,
            gridOrigin: targets.gridOrigin.dy,
            threshold: threshold,
          )
        : _AxisSnap(value: rawDelta.dy);
    return TranslationSnapResult(
      delta: Offset(horizontal.value, vertical.value),
      verticalLine: horizontal.line,
      horizontalLine: vertical.line,
    );
  }

  /// Chooses the nearest target for one coordinate or translation delta.
  static _AxisSnap _snapCoordinate({
    required double rawValue,
    required List<double> movingValues,
    required List<AlignmentSnapLine> lines,
    required double? gridStep,
    required double gridOrigin,
    required double threshold,
  }) {
    double bestValue = rawValue;
    double bestDistance = double.infinity;
    AlignmentSnapLine? bestLine;

    /// Keeps [line] if it is the closest, or highest-priority, line within reach.
    void consider(double movingValue, AlignmentSnapLine line) {
      final double correction = line.position - movingValue;
      final double distance = correction.abs();
      if (distance > threshold) {
        return;
      }
      final bool sameDistance = (distance - bestDistance).abs() <= 1e-9;
      final bool higherPriority = sameDistance && line.kind.index < (bestLine?.kind.index ?? AlignmentSnapKind.values.length);
      if (distance < bestDistance || higherPriority) {
        bestValue = rawValue + correction;
        bestDistance = distance;
        bestLine = line;
      }
    }

    for (final double movingValue in movingValues) {
      final Iterable<AlignmentSnapLine> candidates = lines.length < 32 || !movingValue.isFinite || !threshold.isFinite
          ? lines
          : (_indices[lines] ??= _SnapLineIndex(lines)).near(movingValue, threshold, lines);
      for (final AlignmentSnapLine line in candidates) {
        consider(movingValue, line);
      }
      if (gridStep != null && gridStep.isFinite && gridStep > 0) {
        final double gridPosition = gridOrigin + ((movingValue - gridOrigin) / gridStep).roundToDouble() * gridStep;
        consider(
          movingValue,
          AlignmentSnapLine(position: gridPosition, kind: AlignmentSnapKind.grid),
        );
      }
    }
    return _AxisSnap(value: bestValue, line: bestLine);
  }
}

/// Sorted positions with the original order retained for stable tie breaking.
final class _SnapLineIndex {
  /// Finite target positions and their original list indices.
  final List<({double position, int index})> _sorted;

  /// Builds a positional index once when a gesture first needs this axis.
  _SnapLineIndex(List<AlignmentSnapLine> lines)
    : _sorted = [
        for (int index = 0; index < lines.length; index++)
          if (lines[index].position.isFinite) (position: lines[index].position, index: index),
      ]..sort((first, second) => first.position.compareTo(second.position));

  /// Returns a conservative candidate range in the original traversal order.
  Iterable<AlignmentSnapLine> near(double value, double threshold, List<AlignmentSnapLine> lines) {
    if (threshold < 0) {
      return const [];
    }
    // Widen only the lookup; the resolver still applies the exact threshold.
    // This prevents subtraction rounding at an inclusive boundary from
    // excluding a line that the original distance calculation would accept.
    final double margin = 1e-9 + (value.abs() + threshold) * 1e-15;
    final int start = _lowerBound(value - threshold - margin);
    final int end = _lowerBound(value + threshold + margin);
    if ((end - start) * 4 > lines.length) {
      return lines;
    }
    final List<int> indices = [for (int index = start; index < end; index++) _sorted[index].index]..sort();
    return indices.map((index) => lines[index]);
  }

  /// Finds the first position at or beyond the supplied coordinate.
  int _lowerBound(double value) {
    int low = 0;
    int high = _sorted.length;
    while (low < high) {
      final int middle = (low + high) ~/ 2;
      if (_sorted[middle].position < value) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }
}

/// Internal result for a single independently snapped axis.
final class _AxisSnap {
  /// Effective coordinate or translation delta.
  final double value;

  /// Target responsible for [value], when it changed.
  final AlignmentSnapLine? line;

  /// Creates one axis result.
  const _AxisSnap({required this.value, this.line});
}
