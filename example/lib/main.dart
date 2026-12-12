import 'package:canvasguides/canvasguides.dart';
import 'package:material_ui/material_ui.dart';

/// Starts the standalone CanvasGuides playground.
void main() => runApp(const DemoApp());

/// Demonstrates a host application with an independent layout and theme.
class DemoApp extends StatelessWidget {
  /// Creates the sample application.
  const DemoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CanvasGuides',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff315995)),
      scaffoldBackgroundColor: const Color(0xffebeff6),
    ),
    home: const Scaffold(body: SafeArea(child: _Demo())),
  );
}

/// Holds the editable example data.
class _Demo extends StatefulWidget {
  /// Creates the interactive example.
  const _Demo();

  @override
  State<_Demo> createState() => _DemoState();
}

/// Rebuilds the example on each user edit.
class _DemoState extends State<_Demo> {
  /// Ruler guides owned by the page.
  List<CanvasGuide> _guides = const [CanvasGuide(Axis.vertical, 80), CanvasGuide(Axis.horizontal, 220)];

  /// Keeps both the displayed square and the next drag inside the resized canvas.
  static Rect _shapeBounds(Offset point, BoxConstraints limits) {
    const double side = 68;
    final double left = point.dx.clamp(0, (limits.maxWidth - side).clamp(0, double.infinity));
    final double top = point.dy.clamp(0, (limits.maxHeight - side).clamp(0, double.infinity));
    return Rect.fromLTWH(left, top, side, side);
  }

  /// Current shape position in the ruler coordinate system.
  Offset _point = const Offset(114, 89);

  /// Stationary shape rectangle at pointer down.
  Rect _start = Rect.zero;

  /// Accumulated movement before snapping.
  Offset _delta = Offset.zero;

  /// Visible alignment feedback.
  MoveSnapResult? _feedback;

  /// Guide capture shared by every pointer sample of this drag.
  late AlignmentSnapTargets _targets;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 500 ? 14 : 28),
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [
                const Text(
                  'CanvasGuides',
                  style: TextStyle(color: Color(0xff335ca1), fontWeight: .w700, letterSpacing: 1.2),
                ),
                const SizedBox(height: 8),
                Text('Alignment guides', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: .w700)),
                const SizedBox(height: 6),
                const Text('Pull a guide out of a ruler, then drag the shape near it. Drag the guide back onto the ruler to remove it.', style: TextStyle(color: Color(0xff475675), height: 1.5)),
                const SizedBox(height: 22),
                SizedBox(
                  height: 350,
                  child: GuideCanvas(
                    guides: _guides,
                    onChanged: (guides) => setState(() => _guides = guides),
                    feedback: _feedback,
                    child: ColoredBox(
                      color: const Color(0xffebeff7),
                      child: LayoutBuilder(
                        builder: (context, limits) => Stack(
                          children: [
                            Positioned.fromRect(
                              rect: _shapeBounds(_point, limits),
                              child: GestureDetector(
                                onPanStart: (_) {
                                  _start = _shapeBounds(_point, limits);
                                  _delta = Offset.zero;
                                  _targets = CanvasGuide.targets(_guides);
                                },
                                onPanUpdate: (event) => setState(() {
                                  _delta += event.delta;
                                  _feedback = MoveSnapResolver.snapMove(documentDelta: _delta, startDocumentBounds: _start, snapThreshold: 8, targets: _targets);
                                  final Offset target = _start.topLeft + _feedback!.documentDelta;
                                  _point = _shapeBounds(target, limits).topLeft;
                                }),
                                onPanEnd: (_) => setState(() => _feedback = null),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(color: const Color(0xffdf6144), borderRadius: BorderRadius.circular(14)),
                                  child: const Icon(Icons.open_with, color: Colors.white, semanticLabel: 'Move shape'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
