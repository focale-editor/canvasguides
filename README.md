<p align="center">
  <img src="screenshots/overview.png" alt="CanvasGuides package illustration" width="180">
</p>

# CanvasGuides

CanvasGuides adds rulers, draggable guides and smart snapping to Flutter canvases. It is meant for design and image editors, where objects need to line up with guides, with the edges and centers of other objects, or at an even distance from their neighbors.

The geometry helpers work on their own, so snapping can be resolved in any coordinate system. `GuideCanvas` draws the rulers, the guides and the snapping feedback over your artwork, which keeps them out of the content you export.

![A draggable shape with two guides and pixel rulers.](screenshots/example.png)

## Supported features

- Rulers adapt their ticks to the zoom level, with a movable origin and display units independent of document pixels.
- Guides are pulled out of a ruler, moved with the pointer or the keyboard, and removed by dropping them back on the ruler.
- Moving objects snap to guides, edges, centers, a grid and reference points, using indexes built once per gesture.
- Equal spacing between neighbors is detected and drawn with its distances. Movement can also be constrained to an axis or rounded to whole pixels.

## Installation

Add CanvasGuides to a Flutter project, together with `material_ui`, which provides the widgets used below:

```sh
flutter pub add canvasguides material_ui
```

## Usage

`GuideCanvas` wraps your artwork. Keep the guides in a `State` object and pass the updated list back from `onChanged`:

```dart
import 'package:canvasguides/canvasguides.dart';
import 'package:material_ui/material_ui.dart';

// Inside a State object. Keep the list unchanged until onChanged.
List<CanvasGuide> guides = const [CanvasGuide(Axis.vertical, 100)];

@override
Widget build(BuildContext context) => GuideCanvas(
  guides: guides,
  onChanged: (next) => setState(() => guides = next),
  child: const ColoredBox(color: Color(0xfffafafa)),
);
```

To snap a dragged object, capture `CanvasGuide.targets` when the pointer goes down and pass the total movement to `MoveSnapResolver.snapMove` on each move. Apply the returned `documentDelta` to the object, and give the result to the canvas as `feedback` so it draws the matching guides and distances.

## More documentation

- [Usage guide](docs/usage.md): coordinates, units, the snapping gesture lifecycle and keyboard controls.
- [API reference](https://pub.dev/documentation/canvasguides/latest/)

## Example and development

The [example](example/lib/main.dart) shows a shape that snaps to guides pulled out of the rulers. Run it from a local checkout:

```sh
cd example
flutter pub get
flutter run -d linux
```

See the [contributing guidelines](CONTRIBUTING.md) for development setup and checks.

---

Built for **[Focale](https://focale-editor.app)**, an advanced local image editor. Discover what these packages make possible in a real creative workflow.
