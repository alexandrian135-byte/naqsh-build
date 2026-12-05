# Notes from the FolderCraft side

This copy was compiled and tested on a machine with a Flutter SDK. It is the
delivered copy plus two fixes. Nothing else in `lib/` was changed.

## The two fixes

1. `lib/src/pipeline/mask_source.dart` did not compile:
   `ui.Completer<ui.Image>()`. `Completer` lives in `dart:async`, not `dart:ui`,
   and the file never imported it, so every test file failed to load with
   "Method not found: 'Completer'". Added `import 'dart:async';` and used
   `Completer<ui.Image>()`.
2. `cutoutFromMask` reported `alphaBottom` one row short. `crop.bottom` is
   `y1 + 1` but `alphaBottom` was `y1 - y0`, so a 24-row mask reported 23 and
   the feather would have landed one row above the real bottom edge. Now
   `alphaBottom: (y1 + 1 - y0)`.

With those two, `flutter analyze` has no errors (only the
`package:flutter/material.dart` deprecation notice, which is a Flutter-version
notice, and some unused imports) and the whole suite passes.

## The two shadow paths are verified, and the painter needs no change

Both were measured, not judged by eye, by painting one layer at a time over a
plain white canvas and reading the pixels back.

- Folder shadow (`_shadowOfTemplate`, sigma 6): horizontal profile across the
  shadow edge ramps 255, 254, 253, 252, 250, 248, 245, 241, 236, 231, 225, 218,
  211, 203, 195, 187, 180, 173, 166, 161, 156, 152, 148, 146, 144, 142, 141,
  141, 140... A ~20 pixel ramp into the final value, which is what sigma 6
  should give. The `Paint` carrying `colorFilter` and `imageFilter` together
  over one `drawImageRect` works; the blur is not dropped.
- Inner shadow (`_innerShadow`, even-odd path with `MaskFilter.blur`, sigma
  4.67): vertical profile across the face top reads 12 on the edge row, then
  20, 29, 42, 58, 76, 96, 117, 138, 159, 179, 197, 213, 226, 235, 243, 248,
  252, 254, 255. Darkest exactly on the edge, gone by about 18 pixels below.

A `saveLayer` rewrite of the folder shadow was tried and reverted: it produced a
pixel-identical frame (max channel difference 2, encoding noise), so it was
carrying nothing.

## The probe tests

Three files were added under `test/` and they are worth keeping:

- `painter_render_test.dart` paints `PosterPainter` end to end (a real poster, a
  real folder template, a synthetic cutout) and writes
  `/tmp/pk_paint_mask.png` and `/tmp/pk_paint_popout.png`. It reads the folder
  template from `/home/sandbox/fm/assets/default_folders/leather.png`; change
  that path or the test will not run. That template has real alpha (43.5%
  transparent), which is what makes the shadow and the silhouette meaningful.
- `shadow_probe_test.dart` and `inner_shadow_probe_test.dart` paint a single
  layer over white and print the edge profiles quoted above. If a shadow is
  ever questioned again, these answer it in one run.

What the popout frame showed: the subject stands above the face, the face
carries the poster band, the subject fades into the face top instead of being
sliced, and there is only one copy of the subject. The mask mode and the popout
mode both come from the plan; the painter decides nothing.
