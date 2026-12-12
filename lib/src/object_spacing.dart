import 'dart:ui';

/// Facing edges of the two nearest objects bracketing a moving object.
typedef SpacingEdges = ({double before, double after});

/// Document-space segment and measured length displayed beside a moving object.
typedef SpacingMeasure = ({Offset start, Offset end, double distance});

/// Pairs neighbouring edges only where their projections overlap the moving box.
final class ObjectSpacing {
  /// Edges to the left and right of the moving bounds.
  final SpacingEdges? horizontal;

  /// Edges above and below the moving bounds.
  final SpacingEdges? vertical;

  /// Keeps four sorted views only for the lifetime of a captured gesture.
  static final Expando<_SpacingIndex> _indices = Expando();

  /// Keeps neighbour coordinates independent of snapping or pixel rounding.
  const ObjectSpacing({this.horizontal, this.vertical});

  /// Looks outward from the moving edges and stops at the first overlapping neighbour.
  factory ObjectSpacing.around(Rect moving, List<Rect> neighbours) {
    if (neighbours.length < 2) {
      return const ObjectSpacing();
    }
    final _SpacingIndex index = _indices[neighbours] ??= _SpacingIndex(neighbours);
    return ObjectSpacing(horizontal: index.horizontal.pair(moving), vertical: index.vertical.pair(moving));
  }

  /// Measures both actual gaps after all placement constraints have been applied.
  List<SpacingMeasure> measures(Rect box) => [
    if (horizontal case final SpacingEdges edges?) ...[
      (start: Offset(edges.before, box.center.dy), end: box.centerLeft, distance: box.left - edges.before),
      (start: box.centerRight, end: Offset(edges.after, box.center.dy), distance: edges.after - box.right),
    ],
    if (vertical case final SpacingEdges edges?) ...[
      (start: Offset(box.center.dx, edges.before), end: box.topCenter, distance: box.top - edges.before),
      (start: box.bottomCenter, end: Offset(box.center.dx, edges.after), distance: edges.after - box.bottom),
    ],
  ];
}

/// Sorted bounds from pointer-down, shared by every sample of a move.
final class _SpacingIndex {
  /// Neighbours facing the left and right sides.
  final _SpacingAxis horizontal;

  /// Neighbours facing the upper and lower sides.
  final _SpacingAxis vertical;

  /// Captures immutable bounds independently on the two axes.
  _SpacingIndex(List<Rect> bounds) : horizontal = _SpacingAxis(bounds, horizontal: true), vertical = _SpacingAxis(bounds, horizontal: false);
}

/// Projects rectangles to one axis and searches nearest facing edges first.
final class _SpacingAxis {
  /// Whether this axis measures horizontal distances.
  final bool horizontal;

  /// Rectangles sorted by descending trailing edge, nearest first going back.
  final List<Rect> before;

  /// Rectangles sorted by ascending leading edge, nearest first going forward.
  final List<Rect> after;

  /// Sorts each facing edge once per capture.
  _SpacingAxis(List<Rect> bounds, {required this.horizontal}) : before = [...bounds], after = [...bounds] {
    before.sort((first, second) => _end(second).compareTo(_end(first)));
    after.sort((first, second) => _start(first).compareTo(_start(second)));
  }

  /// Leading coordinate along the measured axis.
  double _start(Rect rect) => horizontal ? rect.left : rect.top;

  /// Trailing coordinate along the measured axis.
  double _end(Rect rect) => horizontal ? rect.right : rect.bottom;

  /// Returns the nearest edges with a common perpendicular extent.
  SpacingEdges? pair(Rect box) {
    /// Finds the first rectangle of [sorted] beyond the box that overlaps it across the axis.
    double? nearest(List<Rect> sorted, {required bool leading}) {
      int low = 0;
      int high = sorted.length;
      while (low < high) {
        final int middle = (low + high) ~/ 2;
        final Rect candidate = sorted[middle];
        if (leading ? _end(candidate) > _start(box) : _start(candidate) < _end(box)) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      for (int index = low; index < sorted.length; index++) {
        final Rect rect = sorted[index];
        if (horizontal ? rect.bottom > box.top && rect.top < box.bottom : rect.right > box.left && rect.left < box.right) {
          return leading ? _end(rect) : _start(rect);
        }
      }
      return null;
    }

    final double? first = nearest(before, leading: true);
    if (first == null) {
      return null;
    }
    final double? last = nearest(after, leading: false);
    return last == null ? null : (before: first, after: last);
  }
}
