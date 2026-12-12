# Using CanvasGuides

## Coordinates

Give `GuideCanvas` a bounded size. Its child starts just inside the two rulers. A document point appears at `origin + point * zoom` in that child. Transform the artwork in the host using the same mapping. A vertical guide stores an X coordinate. The ruler parallel to a guide creates it.

For a document at 300 pixels per inch, use `unitsPerTick: 300` to label inches. The guide positions stay in document pixels. Spacing labels and the values announced for guides use the displayed unit. Tick intervals follow a 1, 2, 5 progression.

## Gesture lifecycle

Capture `CanvasGuide.targets(guides, neighbours: stationaryRects)` at pointer down. Leave the lists unchanged during the drag. Reusing them lets the resolver reuse its positional indexes. Supply the original rectangle and the total movement in document coordinates to `MoveSnapResolver.snapMove`. Divide a screen-space tolerance by the current zoom. The default screen threshold is available as `AlignmentSnapResolver.screenThreshold`.

Use `result.documentDelta` for the translation and pass `result` to the canvas as `feedback`. Clear it on release. Use `AlignmentSnapResolver.snapPoint` for isolated handles. A ruler accepts Enter or Space to add a central guide. Focus a guide and use arrows or Delete to edit it.
