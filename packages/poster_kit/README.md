# poster_kit

Poster to folder icon: the engine, the six editing tools, and one editor
screen. A self-contained Flutter package with no host-app dependencies and no
third-party editor code.

## Drop it in

```yaml
dependencies:
  poster_kit:
    path: ../poster_kit
```

```dart
import 'package:poster_kit/poster_kit.dart';

final doc = PosterDocument(
  poster: posterImage,             // ui.Image, the raw poster
  folderTemplate: folderImage,     // ui.Image, the folder with real alpha
  folder: FolderShape(
    box: const Rect.fromLTRB(139, 416, 878, 928),
    face: const Rect.fromLTRB(142, 454, 876, 929),  // the front panel
    tab: const Rect.fromLTRB(139, 416, 878, 454),
    canvas: const Size(1024, 1024),
  ),
  faceWindow: const Rect.fromLTRB(40, 640, 1040, 1340), // poster band in the face
  canvas: const Size(1024, 1024),
  cutout: cutoutData,              // see below
);

final mask = MaskEditorController(
  width: cutoutData.width,
  height: cutoutData.height,
  baseAlpha: Uint8List.fromList(cutoutData.alpha),
);

final controller = PosterEditorController(
  document: doc,
  mask: mask,
  cutoutImage: cutoutImage,
);

PosterEditor(controller: controller)   // the screen
await controller.exportPng(size: 1024) // PNG bytes, same pixels as the screen
```

That is the whole surface: one document, one mask controller, one editor
controller, one widget.

## The cutout

The package does not run a segmentation model. It takes the alpha the pipeline
produced and edits on top of it, which keeps the real edge restorable.

`CutoutData` carries two facts the UI must respect:

- `foregroundFraction`: above 0.92 the model isolated nothing, and
  `chooseMode` falls back to `mask`.
- `isOneShape`: true on a crowd poster, where the model returns the whole
  crowd as one shape. The UI says so, in Arabic, before he tries it:
  `Ar.cutoutOneShape`. It never promises a cutout per person on a crowd.

## The three modes

| mode | what it does |
| --- | --- |
| `mask` | the poster clipped to the folder, nothing lifted |
| `popoutFeather` | the cutout raised over the folder, feathered into the face |
| `popoutCutout` | the cutout raised, cut hard at its own silhouette |

`mode: null` is auto and picks between them from the cutout.

The popout is never a lifted rectangle of poster art. It is the cutout, placed
at the poster's exact transform, with its own alpha deciding where it ends.
The face window is chosen so the subject already stands over the folder, so
the popout usually needs no lift at all; a lift duplicates the subject inside
the folder, which is why it defaults to zero.

## The six tools

1. `BrushMaskEditor` soft brush: erase, restore, size, hardness, undo/redo.
2. `ShadowSpec` drop shadow, separate specs for the folder and the lifted part.
3. `InnerShadowSpec` inner shadow at the folder edge, clipped to the silhouette.
4. `GradientFadeSpec` two-stop linear fade drawn into the mask with `dstIn`.
5. `BlendSpec` four modes and an opacity.
6. `ColorAdjustSpec` brightness, contrast, saturation as one colour matrix.

`ToolPanels` binds all six to the controller and switches with the tool bar.

Performance rule: a blur is never recomputed per pointer event. The brush
flushes its mask once per frame, and the shadow and inner-shadow blurs only
change when a slider is released.

## Tests

```
flutter test
```

No device, no golden files, no network. The geometry tests assert the numbers
the Python reference run printed for the Raja Shivaji poster, so a regression
is a changed number:

- face `x 142..876  y 454..929`
- popout `x 112.6..905.4` (wider than the face on both sides, never clipped to it)
- headroom at the top, nothing touching the canvas
- feather reaching zero exactly at the face top, not at the folder's top edge

## Layout

```
lib/poster_kit.dart              the public surface
lib/src/model/geometry.dart      face fit, popout placement, feather, edge fade
lib/src/model/tools.dart         the six tools' settings and their arithmetic
lib/src/model/document.dart      the document and the cutout
lib/src/pipeline/compose_plan.dart  document -> ordered draw operations
lib/src/editor/brush_mask.dart   the soft brush
lib/src/ui/poster_painter.dart   draws a plan, decides nothing
lib/src/ui/poster_editor.dart    the screen and its controller
lib/src/ui/tool_panels.dart      the panels for all six tools, RTL
lib/src/ui/l10n_ar.dart          all interface text, Arabic, RTL
```
