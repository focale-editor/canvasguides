import 'dart:ui';

import 'package:canvasguides/src/alignment_snap_resolver.dart';
import 'package:canvasguides/src/object_spacing.dart';
import 'package:meta/meta.dart';

/// The document-space movement and guides produced by move snapping.
@immutable
final class MoveSnapResult {
  /// Translation to apply from the drag's fixed starting state.
  final Offset documentDelta;

  /// Vertical line captured by the horizontal movement axis.
  final AlignmentSnapLine? verticalLine;

  /// Horizontal line captured by the vertical movement axis.
  final AlignmentSnapLine? horizontalLine;

  /// Distances to stationary neighbours at the resolved position.
  final List<SpacingMeasure> spacing;

  /// Whether the horizontal gaps are equal after pixel rounding.
  final bool balancedX;

  /// Whether the vertical gaps are equal.
  final bool balancedY;

  /// Initializes a move-snapping result.
  const MoveSnapResult({
    required this.documentDelta,
    this.verticalLine,
    this.horizontalLine,
    this.spacing = const [],
    this.balancedX = false,
    this.balancedY = false,
  });
}

/// Resolves translations against guides and adjacent objects.
abstract final class MoveSnapResolver {
  /// Resolves shared alignment-target attraction for a move drag.
  ///
  /// Axis locking is applied first. Each active axis then compares the moving
  /// rectangle's leading edge, centre and trailing edge against the targets
  /// captured at pointer-down, including the regular grid when enabled.
  /// [snapToPixels] finally keeps the moved bounds on document-pixel
  /// boundaries when the automatic high-zoom pixel grid is visible.
  /// [additionalSnapPoint] adds a movable reference point without replacing
  /// the rectangle's leading edge, centre, and trailing edge candidates.
  static MoveSnapResult snapMove({
    required Offset documentDelta,
    required Rect startDocumentBounds,
    required double snapThreshold,
    required AlignmentSnapTargets targets,
    bool constrainToAxis = false,
    bool snapToPixels = false,
    Offset? additionalSnapPoint,
  }) {
    final bool horizontalMovement = !constrainToAxis || documentDelta.dx.abs() >= documentDelta.dy.abs();
    final bool verticalMovement = !constrainToAxis || documentDelta.dy.abs() > documentDelta.dx.abs();
    final Offset constrainedDelta = constrainToAxis
        ? horizontalMovement
              ? Offset(documentDelta.dx, 0)
              : Offset(0, documentDelta.dy)
        : documentDelta;
    final TranslationSnapResult snapped = AlignmentSnapResolver.snapTranslation(
      rawDelta: constrainedDelta,
      startBounds: startDocumentBounds,
      targets: targets,
      threshold: snapThreshold,
      horizontalEnabled: horizontalMovement,
      verticalEnabled: verticalMovement,
      additionalPoint: additionalSnapPoint,
    );
    final ObjectSpacing neighbours = ObjectSpacing.around(startDocumentBounds.shift(snapped.delta), targets.neighbours);

    /// Centres the box between [edges] when that is within the threshold.
    ///
    /// An authored guide wins ties. Otherwise the closest alignment is kept.
    double space(double raw, double aligned, double centre, SpacingEdges? edges, AlignmentSnapLine? line) {
      if (edges == null) {
        return aligned;
      }
      final double balanced = (edges.before + edges.after) / 2 - centre;
      final double correction = (balanced - raw).abs();
      return correction <= snapThreshold && (line == null || correction < (aligned - raw).abs()) ? balanced : aligned;
    }

    final Offset spaced = Offset(
      horizontalMovement ? space(constrainedDelta.dx, snapped.delta.dx, startDocumentBounds.center.dx, neighbours.horizontal, snapped.verticalLine) : snapped.delta.dx,
      verticalMovement ? space(constrainedDelta.dy, snapped.delta.dy, startDocumentBounds.center.dy, neighbours.vertical, snapped.horizontalLine) : snapped.delta.dy,
    );
    final Offset resolvedDelta = snapToPixels
        ? Offset(
            horizontalMovement ? (startDocumentBounds.left + spaced.dx).roundToDouble() - startDocumentBounds.left : snapped.delta.dx,
            verticalMovement ? (startDocumentBounds.top + spaced.dy).roundToDouble() - startDocumentBounds.top : snapped.delta.dy,
          )
        : spaced;
    final Rect finalBounds = startDocumentBounds.shift(resolvedDelta);
    final ObjectSpacing measured = resolvedDelta == snapped.delta ? neighbours : ObjectSpacing.around(finalBounds, targets.neighbours);

    /// Whether [centre] lies exactly halfway between [edges].
    bool balanced(SpacingEdges? edges, double centre) => edges != null && ((edges.before + edges.after) / 2 - centre).abs() <= 1e-9;
    return MoveSnapResult(
      balancedX: balanced(measured.horizontal, finalBounds.center.dx),
      balancedY: balanced(measured.vertical, finalBounds.center.dy),
      documentDelta: resolvedDelta,
      spacing: measured.horizontal == null && measured.vertical == null ? const [] : measured.measures(finalBounds),
      verticalLine: resolvedDelta.dx == snapped.delta.dx ? snapped.verticalLine : null,
      horizontalLine: resolvedDelta.dy == snapped.delta.dy ? snapped.horizontalLine : null,
    );
  }
}
