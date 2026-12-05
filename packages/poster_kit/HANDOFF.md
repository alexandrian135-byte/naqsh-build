# Handoff

For the agent who owns the FolderCraft repo. This package has never been
compiled: there is no Dart or Flutter SDK where it was written. Treat
`flutter test` as the first thing to run, not as a formality.

## Entry point

```dart
import 'package:poster_kit/poster_kit.dart';

final controller = PosterEditorController(
  document: doc,          // PosterDocument
  mask: maskController,   // MaskEditorController
  cutoutImage: cutout,    // ui.Image
);

PosterEditor(controller: controller);          // the screen
final png = await controller.exportPng(size: 1024);  // Uint8List?
```

`PosterEditor` sets its own RTL directionality. Nothing else in the package
touches the host: no singletons, no globals, no platform channels, no
navigation, no theming beyond `Theme.of(context).textTheme`.

## What the host must provide

1. `poster`: `ui.Image`, the raw poster.
2. `folderTemplate`: `ui.Image` of the folder with a real alpha channel. The
   silhouette comes from that alpha; the package never guesses the shape.
3. `FolderShape`: `box`, `face`, `tab`, `canvas`. `face` is the front panel,
   not the folder's outer top. `measureFace()` in `pipeline.dart` can measure
   it from the template's alpha if the style varies.
4. `faceWindow`: the band of the poster the face carries. `autoFaceWindow()`
   picks it from the cutout's top edge. This is the setting that decides
   whether the subject stands over the folder; a window on the whole poster
   squeezes it into the face and then the popout has to be lifted, which draws
   the subject twice.
5. `CutoutData`: alpha bytes at the poster's size, the crop rect, `alphaTop`
   and `alphaBottom` inside that crop, `foregroundFraction`, and `isOneShape`.
   The last two are what stop the app promising a cutout per person on a crowd.
6. `cutoutImage`: `ui.Image` of the cutout, used for the popout layer. If the
   app supplies a mask, `prepareCutout` builds this; see the next section.

The segmentation model is not in this package. Alpha arrives from the
pipeline; the brush edits a keep-mask on top of it so the real edge is always
restorable.


## Taking a mask from outside

The engine does not have to be the thing that decides what is foreground. An
app can run its own segmentation and hand the mask in; the engine places,
feathers and edits it exactly as it places its own. With no mask, the existing
heuristic stays in charge.

Mask contract:

- one channel, 8 bit, row major
- the poster's own pixel size, no scaling, no padding
- 0 is background, 255 is subject, values between are soft edges
- straight alpha, not premultiplied

One call:

```dart
final cut = await prepareCutout(
  poster: poster,          // ui.Image
  mask: maskBytes,         // Uint8List or List<int>, poster size
);

final doc = PosterDocument(
  ...,
  cutout: cut.data,        // crop, alphaTop/Bottom, foregroundFraction, isOneShape
);
final controller = PosterEditorController(
  document: doc,
  mask: MaskEditorController(
    width: cut.data.width,
    height: cut.data.height,
    baseAlpha: Uint8List.fromList(cut.data.alpha),
  ),
  cutoutImage: cut.image,  // poster with the mask applied
);
```

`prepareCutout` returns `EngineCutout{data, image, mask}`. The pieces are also
public if the host wants them separately: `cutoutFromMask`, `maskImage`,
`cutoutImageFrom`, and `countShapes` (which decides `isOneShape`, so the UI
keeps its honest line about a crowd being one shape).

Nothing in this path runs a model, so it is the same code on every platform,
and the app can swap its segmentation without touching the engine.

The Python reference tool takes an external mask the same way:
`popout_feather.build(alpha=<poster-sized 0..1 array>, ...)` skips the model
and uses the array.

## The three things I am least sure compile

1. `lib/src/editor/brush_mask.dart`, `flush()`: `ui.decodeImageFromPixels` with
   a `Completer` and a callback that disposes the previous image. It is the
   older callback API and it is the most likely first error. If it is gone in
   the SDK you have, `ui.ImmutableBuffer.fromUint8List` +
   `ui.ImageDescriptor.raw` is the replacement, and only this method changes.
2. `lib/src/ui/poster_painter.dart`: the shadow draws put `colorFilter` and
   `imageFilter` on the same `Paint` over one `drawImageRect`, and
   `_innerShadow` fills an even-odd `Path` with a `MaskFilter.blur`. Both are
   the kind of thing that compiles fine but may need `ImageFilter.blur` used
   through `saveLayer` instead of on the paint, depending on the engine
   version. Visual check, not just a green build.
3. `lib/src/model/tools.dart`, `ColorAdjustSpec.matrix`: it must be exactly 20
   doubles for `ColorFilter.matrix`, and the last column carries the offsets.
   `Gradient.linear` in the painter also requires stops that are
   non-decreasing and the same length as the colours. Both are arithmetic I
   tested in isolation but never through the engine.

Also: `test/compose_plan_test.dart` builds `ui.Image`s with `picture.toImage`
in a headless test. It should work under `flutter test`, but if the binding
complains, replace `_solid()` with a 4x4 PNG decoded through
`instantiateImageCodec`.

## What is not here

Tools 2 to 6 have their settings, arithmetic and painting path, and
`lib/src/ui/tool_panels.dart` binds their panels. That file was written just
before a hold instruction arrived, so treat it as unproven: if the core has to
change, delete it, its one export line in `poster_kit.dart` and its one line in
`PosterEditor`, and nothing else moves.

Not in this package and not mine: the app shell, presets, batch over folders,
the Arabic screen set, and any ICO handling.
