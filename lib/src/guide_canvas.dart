import 'package:canvasguides/src/alignment_snap_resolver.dart';
import 'package:canvasguides/src/move_snap_resolver.dart';
import 'package:canvasguides/src/object_spacing.dart';
import 'package:canvasguides/src/ruler_scale.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One guide identified by its direction and its perpendicular coordinate.
@immutable
final class CanvasGuide {
  /// Direction in which the guide extends.
  final Axis axis;

  /// X for vertical lines, Y for horizontal lines.
  final double position;

  /// Creates a line in document units.
  const CanvasGuide(this.axis, this.position) : assert(position > double.negativeInfinity && position < double.infinity, 'Expected a finite guide position.');

  /// Captures a fixed target list for an entire move gesture.
  static AlignmentSnapTargets targets(Iterable<CanvasGuide> guides, {List<Rect> neighbours = const [], double? gridStep, Offset gridOrigin = Offset.zero}) {
    /// Collects the guides that run along [axis].
    List<AlignmentSnapLine> lines(Axis axis) => [
      for (final CanvasGuide guide in guides)
        if (guide.axis == axis) AlignmentSnapLine(position: guide.position, kind: .guide),
    ];
    return AlignmentSnapTargets(vertical: lines(.vertical), horizontal: lines(.horizontal), neighbours: neighbours, gridStep: gridStep, gridOrigin: gridOrigin);
  }
}

/// Adds rulers around a bounded child without changing its coordinate system.
///
/// Drag from either ruler to create a parallel guide. Drag back onto a ruler
/// to remove it. Enter adds a guide, arrows nudge and Delete removes it.
/// The child is responsible for matching [zoom] and [origin].
class GuideCanvas extends StatefulWidget {
  /// Width and height reserved for the rulers.
  static const double thickness = 30;

  /// Host artwork, clipped to the area inside the rulers.
  final Widget child;

  /// Immutable guide list supplied by the editor.
  final List<CanvasGuide> guides;

  /// Called once per completed edit with a fresh list.
  final ValueChanged<List<CanvasGuide>> onChanged;

  /// Logical pixels per document unit.
  final double zoom;

  /// Position of document zero relative to the child's top left.
  final Offset origin;

  /// Document units per displayed unit, e.g. 96 for inches at 96 dpi.
  final double unitsPerTick;

  /// Optional override for the guide color.
  final Color? color;

  /// Active snap lines and distances to draw above the artwork.
  final MoveSnapResult? feedback;

  /// Accessible name of the horizontal guide controls.
  final String horizontalLabel;

  /// Accessible name of the vertical guide controls.
  final String verticalLabel;

  /// Frames [child] with interactive rulers.
  const GuideCanvas({
    super.key,
    required this.child,
    required this.guides,
    required this.onChanged,
    this.zoom = 1,
    this.origin = Offset.zero,
    this.unitsPerTick = 1,
    this.color,
    this.feedback,
    this.horizontalLabel = 'Horizontal guide',
    this.verticalLabel = 'Vertical guide',
  }) : assert(zoom > 0 && zoom < double.infinity, 'Zoom must be positive and finite.'),
       assert(unitsPerTick > 0 && unitsPerTick < double.infinity, 'Unit length must be positive and finite.');

  @override
  State<GuideCanvas> createState() => _GuideCanvasState();
}

/// Keeps tentative drag coordinates out of the committed guide list.
class _GuideCanvasState extends State<GuideCanvas> {
  /// Line being created or replaced.
  CanvasGuide? _draft;

  /// Index of the line being replaced, or null during creation.
  int? _index;

  /// Stable identity of each guide control, parallel to [GuideCanvas.guides].
  ///
  /// Keying controls by list index would move keyboard focus to a neighbour
  /// when a guide is removed.
  late List<LocalKey> _keys = [for (int index = 0; index < widget.guides.length; index++) UniqueKey()];

  /// List most recently reported through [_edit], paired with its keys.
  ({List<CanvasGuide> guides, List<LocalKey> keys})? _pending;

  @override
  void didUpdateWidget(GuideCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ({List<CanvasGuide> guides, List<LocalKey> keys})? pending = _pending;
    _pending = null;
    if (pending != null && _same(pending.guides, widget.guides)) {
      _keys = pending.keys;
    } else if (_keys.length != widget.guides.length) {
      _keys = [..._keys.take(widget.guides.length), for (int index = _keys.length; index < widget.guides.length; index++) UniqueKey()];
    }
  }

  /// Replaces, removes or adds exactly one line.
  void _edit(int? index, CanvasGuide? line) {
    final List<CanvasGuide> next = List.of(widget.guides);
    final List<LocalKey> keys = List.of(_keys);
    if (index == null) {
      if (line == null) {
        return;
      }
      next.add(line);
      keys.add(UniqueKey());
    } else if (index >= next.length) {
      return;
    } else if (line == null) {
      next.removeAt(index);
      keys.removeAt(index);
    } else {
      next[index] = line;
    }
    final List<CanvasGuide> reported = List.unmodifiable(next);
    _pending = (guides: reported, keys: keys);
    widget.onChanged(reported);
  }

  /// Whether [first] and [second] hold equal guides in the same order.
  ///
  /// Compares values, so a host that copies the reported guides still keeps
  /// stable keys.
  static bool _same(List<CanvasGuide> first, List<CanvasGuide> second) {
    if (first.length != second.length) {
      return false;
    }
    for (int index = 0; index < first.length; index++) {
      if (first[index].axis != second[index].axis || first[index].position != second[index].position) {
        return false;
      }
    }
    return true;
  }

  /// Tracks an absolute pointer position even when the hit target moves.
  void _track(Axis axis, int? index, Offset global) {
    final RenderBox box = context.findRenderObject()! as RenderBox;
    final Offset point = (box.globalToLocal(global) - const Offset(GuideCanvas.thickness, GuideCanvas.thickness) - widget.origin) / widget.zoom;
    setState(() {
      _index = index;
      _draft = CanvasGuide(axis, axis == Axis.horizontal ? point.dy : point.dx);
    });
  }

  /// Clears the transient line before notifying the owner.
  void _finish({bool cancel = false}) {
    final CanvasGuide? line = _draft;
    if (line == null) {
      return;
    }
    final int? index = _index;
    setState(() {
      _draft = null;
      _index = null;
    });
    if (cancel) {
      return;
    }
    final bool horizontal = line.axis == Axis.horizontal;
    final double position = line.position * widget.zoom + (horizontal ? widget.origin.dy : widget.origin.dx);
    final Size size = context.size!;
    _edit(index, position < 0 || position > (horizontal ? size.height : size.width) - GuideCanvas.thickness ? null : line);
  }

  @override
  Widget build(BuildContext context) {
    const double thickness = GuideCanvas.thickness;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color color = widget.color ?? colors.primary;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedHeight || !constraints.hasBoundedWidth) {
          throw FlutterError('GuideCanvas needs bounded width and height.');
        }
        if (constraints.maxWidth <= thickness || constraints.maxHeight <= thickness) {
          return const SizedBox.shrink();
        }
        return ColoredBox(
          color: colors.surfaceContainerHigh,
          child: Stack(
            children: [
              Positioned.fill(
                left: thickness,
                top: thickness,
                child: ClipRect(
                  child: Stack(
                    fit: .expand,
                    children: [
                      widget.child,
                      IgnorePointer(child: CustomPaint(painter: _GuidePainter(widget.guides, _draft, _index, widget.origin, widget.zoom, widget.unitsPerTick, color, widget.feedback))),
                      for (int index = 0; index < widget.guides.length; index++)
                        _GuideControl(
                          key: _keys[index],
                          axis: widget.guides[index].axis,
                          guide: widget.guides[index],
                          canvas: widget,
                          index: index,
                          onEdit: _edit,
                          onTrack: _track,
                          onFinish: _finish,
                        ),
                    ],
                  ),
                ),
              ),
              for (final Axis axis in Axis.values) _GuideControl(key: ValueKey(axis), axis: axis, canvas: widget, onEdit: _edit, onTrack: _track, onFinish: _finish),
              Positioned(
                left: 0,
                top: 0,
                width: thickness,
                height: thickness,
                child: Icon(Icons.add, size: 16, color: colors.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Keyboard and pointer surface for one guide or its ruler.
class _GuideControl extends StatefulWidget {
  /// Direction of the line.
  final Axis axis;

  /// Owner configuration.
  final GuideCanvas canvas;

  /// Existing guide, when present.
  final CanvasGuide? guide;

  /// Guide list slot.
  final int? index;

  /// Keyboard commit.
  final void Function(int?, CanvasGuide?) onEdit;

  /// Pointer preview.
  final void Function(Axis, int?, Offset) onTrack;

  /// Gesture completion or rollback.
  final void Function({bool cancel}) onFinish;

  /// Binds a ruler or guide to the containing canvas.
  const _GuideControl({
    super.key,
    required this.axis,
    required this.canvas,
    required this.onEdit,
    required this.onTrack,
    required this.onFinish,
    this.index,
    this.guide,
  });

  @override
  State<_GuideControl> createState() => _GuideControlState();
}

/// Shows a focus indicator for keyboard access to thin lines.
class _GuideControlState extends State<_GuideControl> {
  /// Whether this target receives key events.
  bool _focused = false;

  /// Ignores remaining drag updates after the user presses Escape.
  bool _cancelled = false;

  @override
  Widget build(BuildContext context) {
    final GuideCanvas config = widget.canvas;
    final bool horizontal = widget.axis == Axis.horizontal;
    final bool ruler = widget.guide == null;
    const double thickness = GuideCanvas.thickness;
    final double offset = horizontal ? config.origin.dy : config.origin.dx;
    final double position = ruler ? 0 : offset + widget.guide!.position * config.zoom - 6;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String name = horizontal ? config.horizontalLabel : config.verticalLabel;

    /// Nudges the guide by [delta] document units, or adds one mid-canvas.
    void change(double delta) {
      final Size size = context.findAncestorStateOfType<_GuideCanvasState>()!.context.size!;
      final double middle = ((horizontal ? size.height : size.width) - thickness) / 2;
      widget.onEdit(widget.index, CanvasGuide(widget.axis, (widget.guide?.position ?? ((middle - offset) / config.zoom)) + delta));
    }

    return Positioned(
      left: horizontal ? (ruler ? thickness : 0) : position,
      top: horizontal ? position : (ruler ? thickness : 0),
      right: horizontal ? 0 : null,
      bottom: horizontal ? null : 0,
      height: horizontal ? (ruler ? thickness : 12) : null,
      width: horizontal ? null : (ruler ? thickness : 12),
      child: Semantics(
        label: name,
        button: ruler,
        value: ruler ? null : (widget.guide!.position / config.unitsPerTick).toStringAsFixed(2),
        increasedValue: ruler ? null : ((widget.guide!.position + 1) / config.unitsPerTick).toStringAsFixed(2),
        decreasedValue: ruler ? null : ((widget.guide!.position - 1) / config.unitsPerTick).toStringAsFixed(2),
        onTap: ruler ? () => change(0) : null,
        onIncrease: ruler ? null : () => change(1),
        onDecrease: ruler ? null : () => change(-1),
        child: Focus(
          onFocusChange: (focused) => setState(() => _focused = focused),
          onKeyEvent: (node, event) {
            if (event is KeyUpEvent) {
              return KeyEventResult.ignored;
            }
            final LogicalKeyboardKey key = event.logicalKey;
            if (key == LogicalKeyboardKey.escape) {
              _cancelled = true;
              widget.onFinish(cancel: true);
            } else if (ruler && (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space)) {
              change(0);
            } else if (!ruler && (key == LogicalKeyboardKey.delete || key == LogicalKeyboardKey.backspace)) {
              widget.onEdit(widget.index, null);
            } else if (!ruler && key == (horizontal ? LogicalKeyboardKey.arrowDown : LogicalKeyboardKey.arrowRight)) {
              change(1);
            } else if (!ruler && key == (horizontal ? LogicalKeyboardKey.arrowUp : LogicalKeyboardKey.arrowLeft)) {
              change(-1);
            } else {
              return KeyEventResult.ignored;
            }
            return KeyEventResult.handled;
          },
          child: Builder(
            builder: (focusContext) => MouseRegion(
              cursor: horizontal ? SystemMouseCursors.resizeUpDown : SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                behavior: .opaque,
                excludeFromSemantics: true,
                onPanStart: (event) {
                  _cancelled = false;
                  Focus.of(focusContext).requestFocus();
                  widget.onTrack(widget.axis, widget.index, event.globalPosition);
                },
                onPanUpdate: (event) {
                  if (!_cancelled) {
                    widget.onTrack(widget.axis, widget.index, event.globalPosition);
                  }
                },
                onPanEnd: (_) => widget.onFinish(),
                onPanCancel: () => widget.onFinish(cancel: true),
                child: Listener(
                  behavior: .opaque,
                  onPointerCancel: (_) => widget.onFinish(cancel: true),
                  child: DecoratedBox(
                    decoration: BoxDecoration(border: _focused ? Border.all(width: 2, color: colors.primary) : null),
                    child: ruler
                        ? CustomPaint(
                            painter: _Ticks(
                              horizontal,
                              horizontal ? config.origin.dx : config.origin.dy,
                              config.zoom * config.unitsPerTick,
                              DefaultTextStyle.of(context).style.copyWith(color: colors.onSurface, fontSize: 11, height: 1.1),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws visible ruler marks with a bounded tick count.
class _Ticks extends CustomPainter {
  /// Whether labels run left to right.
  final bool horizontal;

  /// Visible zero.
  final double origin;

  /// Logical pixels per displayed unit.
  final double scale;

  /// Label style inherited from the host, also used to color ticks.
  final TextStyle style;

  /// Describes the changing ruler inputs.
  _Ticks(this.horizontal, this.origin, this.scale, this.style);

  @override
  void paint(Canvas canvas, Size size) {
    if (!scale.isFinite || scale <= 0 || !origin.isFinite) {
      return;
    }
    final double length = horizontal ? size.width : size.height;
    final double major = RulerScale.niceStep(RulerScale.minimumMajorScreenInterval / scale);
    final double step = major * scale;
    if (!step.isFinite || step < 1) {
      return;
    }
    final int subdivisions = RulerScale.subdivisions(step);
    final double minor = step / subdivisions;
    final int first = (-origin / minor).floor();
    final Paint paint = Paint()..color = style.color!;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (!horizontal) {
      canvas.translate(size.width, 0);
      canvas.rotate(1.5707963267948966);
    }
    for (int offset = 0; offset <= length / minor + 2; offset++) {
      final int index = first + offset;
      final double x = origin + index * minor;
      final bool labelled = index % subdivisions == 0;
      final double edge = horizontal ? size.height : 0;
      canvas.drawLine(Offset(x, edge), Offset(x, edge + (horizontal ? -1 : 1) * (labelled ? 10 : 4)), paint);
      if (labelled) {
        final TextPainter text = TextPainter(
          text: TextSpan(
            text: RulerScale.format(index * major / subdivisions, major),
            style: style,
          ),
          textDirection: .ltr,
        )..layout();
        text.paint(canvas, Offset(x + 3, horizontal ? 1 : 13));
        text.dispose();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Ticks old) => old.horizontal != horizontal || old.origin != origin || old.scale != scale || old.style != style;
}

/// Paints all alignment feedback in one hit-transparent layer.
class _GuidePainter extends CustomPainter {
  /// Persistent guide lines.
  final List<CanvasGuide> guides;

  /// Preview being dragged.
  final CanvasGuide? draft;

  /// Guide temporarily replaced by the preview.
  final int? index;

  /// Position of document zero.
  final Offset origin;

  /// Current scale.
  final double zoom;

  /// Document units per displayed unit, used by distance labels.
  final double unitsPerTick;

  /// Guide ink.
  final Color color;

  /// Snap and spacing feedback.
  final MoveSnapResult? feedback;

  /// Captures the host's immutable guide and snapping state.
  _GuidePainter(this.guides, this.draft, this.index, this.origin, this.zoom, this.unitsPerTick, this.color, this.feedback);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint ink = Paint()..color = color;

    /// Draws a full-length line at [position] document units along [axis].
    void draw(Axis axis, double position) {
      final bool horizontal = axis == Axis.horizontal;
      final double screen = position * zoom + (horizontal ? origin.dy : origin.dx);
      canvas.drawLine(horizontal ? Offset(0, screen) : Offset(screen, 0), horizontal ? Offset(size.width, screen) : Offset(screen, size.height), ink);
    }

    for (int guide = 0; guide < guides.length; guide++) {
      if (guide != index) {
        draw(guides[guide].axis, guides[guide].position);
      }
    }
    if (draft case final CanvasGuide line) {
      draw(line.axis, line.position);
    }
    ink.strokeWidth = 2;
    if (feedback?.horizontalLine case final AlignmentSnapLine line) {
      draw(.horizontal, line.position);
    }
    if (feedback?.verticalLine case final AlignmentSnapLine line) {
      draw(.vertical, line.position);
    }
    for (final SpacingMeasure gap in feedback?.spacing ?? const <SpacingMeasure>[]) {
      final Offset start = origin + gap.start * zoom;
      final Offset end = origin + gap.end * zoom;
      canvas.drawLine(start, end, ink);
      final TextPainter label = TextPainter(
        text: TextSpan(
          text: (gap.distance / unitsPerTick).toStringAsFixed(1),
          style: TextStyle(fontSize: 11, color: color),
        ),
        textDirection: .ltr,
      )..layout();
      label.paint(canvas, (start + end) / 2 - Offset(label.width / 2, label.height));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_GuidePainter old) =>
      old.guides != guides ||
      old.draft != draft ||
      old.index != index ||
      old.origin != origin ||
      old.zoom != zoom ||
      old.unitsPerTick != unitsPerTick ||
      old.color != color ||
      old.feedback != feedback;
}
