/// Taking an alpha mask from outside.
///
/// The engine does not have to be the thing that decides what is foreground.
/// An app can run its own segmentation, hand the mask in, and the engine will
/// place, feather and edit it exactly as it places its own. With no mask, the
/// pipeline's heuristic stays in charge.
///
/// Mask contract:
///   - one channel, 8 bit, row major
///   - the poster's own pixel size, no scaling, no padding
///   - 0 is background, 255 is subject; anything in between is a soft edge
///   - straight alpha, not premultiplied
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../model/document.dart';

/// Build the cutout data from a raw mask, measuring the facts the engine needs.
///
/// [threshold] is where the mask counts as subject when measuring the bounding
/// box and the shape count. Soft edges are kept as they are; the threshold only
/// decides the measurements.
CutoutData cutoutFromMask({
  required List<int> alpha,
  required int width,
  required int height,
  int threshold = 128,
  int shapeGrid = 4,
  bool harden = true,
}) {
  assert(alpha.length == width * height, 'the mask must be the poster size');
  final a = harden ? hardenAlpha(alpha, width, height) : alpha;

  var x0 = width, y0 = height, x1 = -1, y1 = -1;
  var foreground = 0;
  for (var y = 0; y < height; y++) {
    final row = y * width;
    for (var x = 0; x < width; x++) {
      if (a[row + x] >= threshold) {
        foreground++;
        if (x < x0) x0 = x;
        if (x > x1) x1 = x;
        if (y < y0) y0 = y;
        if (y > y1) y1 = y;
      }
    }
  }
  if (x1 < 0) {
    // an empty mask is a real answer: nothing was found
    return CutoutData(
      alpha: a,
      width: width,
      height: height,
      crop: ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      alphaTop: 0,
      alphaBottom: 0,
      foregroundFraction: 0,
      isOneShape: false,
    );
  }

  final shapes = countShapes(
    alpha: a,
    width: width,
    height: height,
    threshold: threshold,
    grid: shapeGrid,
  );

  return CutoutData(
    alpha: a,
    width: width,
    height: height,
    crop: ui.Rect.fromLTRB(
      x0.toDouble(),
      y0.toDouble(),
      (x1 + 1).toDouble(),
      (y1 + 1).toDouble(),
    ),
    alphaTop: 0,
    // حدّ سفلي بنفس اتفاق الـ crop (y1 + 1): alphaBottom نقطة على الحد،
    // مش آخر صف فيه ألفا. (y1 - y0) كان بيرجّع 23 لمربع 24 صف.
    alphaBottom: (y1 + 1 - y0).toDouble(),
    foregroundFraction: foreground / (width * height),
    isOneShape: shapes <= 1,
  );
}

/// Pull the mask's soft edge in tight, then erode it by a pixel.
///
/// A segmentation model's edge is several pixels of half-transparent pixels,
/// and those pixels carry the background's colour. Lifted over the folder they
/// read as a halo around the hair. A tight ramp around the middle plus a one
/// pixel erosion removes the halo without eating the subject's real edge.
List<int> hardenAlpha(List<int> alpha, int width, int height,
    {double low = 0.30, double high = 0.70, int erode = 1}) {
  final ramp = List<int>.filled(alpha.length, 0);
  for (var i = 0; i < alpha.length; i++) {
    final v = alpha[i] / 255.0;
    if (v <= low) continue;
    if (v >= high) {
      ramp[i] = 255;
      continue;
    }
    final t = (v - low) / (high - low);
    ramp[i] = (255 * (t * t * (3 - 2 * t))).round();
  }
  if (erode <= 0) return ramp;

  // erosion: a pixel survives only if its whole neighbourhood survives, which
  // pulls the edge in by one pixel and keeps the ramp's shape
  final out = List<int>.filled(ramp.length, 0);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var m = 255;
      for (var dy = -erode; dy <= erode && m > 0; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= height) {
          m = 0;
          break;
        }
        final row = yy * width;
        for (var dx = -erode; dx <= erode; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= width) {
            m = 0;
            break;
          }
          final v = ramp[row + xx];
          if (v < m) m = v;
          if (m == 0) break;
        }
      }
      out[y * width + x] = m;
    }
  }
  return out;
}

/// How many separate shapes the mask holds, ignoring specks under 1 percent of
/// the biggest. A crowd poster comes back as one shape; two people apart come
/// back as two.
int countShapes({
  required List<int> alpha,
  required int width,
  required int height,
  int threshold = 128,
  int grid = 4,
}) {
  final gw = (width / grid).ceil();
  final gh = (height / grid).ceil();
  final seen = Uint8List(gw * gh);
  final sizes = <int>[];

  bool on(int gx, int gy) {
    final x = gx * grid;
    final y = gy * grid;
    if (x >= width || y >= height) return false;
    return alpha[y * width + x] >= threshold;
  }

  for (var gy = 0; gy < gh; gy++) {
    for (var gx = 0; gx < gw; gx++) {
      if (!on(gx, gy) || seen[gy * gw + gx] == 1) continue;
      var n = 0;
      final stack = <int>[gy * gw + gx];
      seen[gy * gw + gx] = 1;
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        n++;
        final cy = i ~/ gw;
        final cx = i % gw;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final nx = cx + dx;
            final ny = cy + dy;
            if (nx < 0 || ny < 0 || nx >= gw || ny >= gh) continue;
            final j = ny * gw + nx;
            if (seen[j] == 1 || !on(nx, ny)) continue;
            seen[j] = 1;
            stack.add(j);
          }
        }
      }
      sizes.add(n);
    }
  }

  if (sizes.isEmpty) return 0;
  final biggest = sizes.reduce((a, b) => a > b ? a : b);
  return sizes.where((s) => s >= biggest * 0.01).length;
}

/// The mask as an image the engine can composite with dstIn: white, with the
/// mask in the alpha channel.
Future<ui.Image> maskImage(CutoutData cutout) {
  final n = cutout.width * cutout.height;
  final px = Uint8List(n * 4);
  for (var i = 0; i < n; i++) {
    final a = cutout.alpha[i];
    final o = i * 4;
    px[o] = 255;
    px[o + 1] = 255;
    px[o + 2] = 255;
    px[o + 3] = a;
  }
  return _decode(px, cutout.width, cutout.height);
}

/// The poster with the mask applied: what the popout layer draws.
Future<ui.Image> cutoutImageFrom({
  required ui.Image poster,
  required CutoutData cutout,
}) async {
  final mask = await maskImage(cutout);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final rect = ui.Rect.fromLTWH(
    0,
    0,
    poster.width.toDouble(),
    poster.height.toDouble(),
  );
  canvas.saveLayer(rect, ui.Paint());
  canvas.drawImage(poster, ui.Offset.zero, ui.Paint());
  canvas.drawImage(
    mask,
    ui.Offset.zero,
    ui.Paint()..blendMode = ui.BlendMode.dstIn,
  );
  canvas.restore();
  final picture = recorder.endRecording();
  final image = await picture.toImage(poster.width, poster.height);
  picture.dispose();
  mask.dispose();
  return image;
}

/// Everything the editor needs from one external mask.
class EngineCutout {
  const EngineCutout({required this.data, required this.image, required this.mask});
  final CutoutData data;
  final ui.Image image;
  final ui.Image mask;
}

/// One call for the app: hand in the poster and the mask, get back the cutout.
///
///   final cut = await prepareCutout(poster: poster, mask: mlKitMask);
///   final controller = PosterEditorController(
///     document: doc.copyWith(cutout: cut.data),
///     mask: MaskEditorController(... cut.data.alpha ...),
///     cutoutImage: cut.image,
///   );
Future<EngineCutout> prepareCutout({
  required ui.Image poster,
  required List<int> mask,
  int width = 0,
  int height = 0,
  int threshold = 128,
}) async {
  final w = width == 0 ? poster.width : width;
  final h = height == 0 ? poster.height : height;
  final data = cutoutFromMask(
    alpha: mask,
    width: w,
    height: h,
    threshold: threshold,
  );
  final image = await cutoutImageFrom(poster: poster, cutout: data);
  final maskImg = await maskImage(data);
  return EngineCutout(data: data, image: image, mask: maskImg);
}

Future<ui.Image> _decode(Uint8List px, int w, int h) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(px, w, h, ui.PixelFormat.rgba8888, (img) {
    if (!done.isCompleted) done.complete(img);
  });
  return done.future;
}
