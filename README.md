<p align="center">
  <img src="screenshots/overview.png" alt="CanvasGuides package illustration" width="180">
</p>

# CanvasGuides

CanvasGuides adds draggable rulers and snapping to a Flutter canvas. Use the geometry helpers alone, or wrap existing artwork in `GuideCanvas` to show guides without drawing them into exported content.

![A draggable shape with two guides and pixel rulers.](screenshots/example.png)

## Supported features

- Adaptive ticks with a movable origin and independent display units.
- Draggable horizontal and vertical guides with keyboard editing.
- Indexed targets for guide, edge, center, grid and reference-point alignment.
- Equal spacing, axis constraints, pixel rounding and visible distances.

## Getting started

```sh
flutter pub add canvasguides material_ui
```

```dart
import 'package:canvasguides/canvasguides.dart';
import 'package:material_ui/material_ui.dart';
```

In a stateful widget, place the following members in the `State` class. The example uses a `MaterialApp` and a `Scaffold`.

```dart
// Inside a State object. Keep the list unchanged until onChanged.
List<CanvasGuide> guides = const [CanvasGuide(Axis.vertical, 100)];

@override
Widget build(BuildContext context) => GuideCanvas(
  guides: guides,
  onChanged: (next) => setState(() => guides = next),
  child: const ColoredBox(color: Color(0xfffafafa)),
);
```

See the [usage guide](docs/usage.md) for details and limits.

## Example

Run the [example](example/lib/main.dart) from a local checkout.

```sh
cd example
flutter pub get
flutter run -d linux
```

See the [contributing guidelines](CONTRIBUTING.md) for development setup and checks.

---

Built for **[Focale](https://focale-editor.app)**, an advanced local image editor. Discover what these packages make possible in a real creative workflow.
