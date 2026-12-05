/// Pure geometry for the poster-to-icon composition.
///
/// Everything here is arithmetic over rectangles: no Canvas, no images, no
/// platform channels. That is deliberate. The two defects that cost the most
/// time were both geometry mistakes, a stretched popout and a feather that
/// landed on the folder's shape instead of its face, so the numbers live in
/// one testable place and the painter only draws what this returns.
library;

import 'dart:math' as math;
import 'dart:ui' show Rect, Size, Offset;

/// The folder's own measurements, read once from the template image.
class FolderShape {
  const FolderShape({
    required this.box,
    required this.face,
    required this.tab,
    required this.canvas,
  });

  /// The folder's outer bounds on the canvas.
  final Rect box;

  /// The front panel: the window the poster is fitted into. The face top is
  /// where the feather has to land, not the folder's top edge.
  final Rect face;

  /// The back sheet's tab, drawn behind the face.
  final Rect tab;

  final Size canvas;

  double get faceTop => face.top;
}

/// How the poster is mapped into the folder's face.
class FaceFit {
  const FaceFit({
    required this.window,
    required this.face,
    required this.posterSize,
  });

  /// The band of the poster the face carries, in poster pixels.
  final Rect window;
  final Rect face;
  final Size posterSize;

  double get sx => face.width / window.width;
  double get sy => face.height / window.height;

  /// Where a crop of the poster lands on the canvas.
  Rect dstFor(Rect srcCrop) => Rect.fromLTWH(
        face.left + (srcCrop.left - window.left) * sx,
        face.top + (srcCrop.top - window.top) * sy,
        srcCrop.width * sx,
        srcCrop.height * sy,
      );

  /// The same transform carried out to the whole canvas, for the back sheet:
  /// the art that would sit behind the panel if the folder had been cut out
  /// of the poster.
  Rect plateSrcFor(Size canvas) => Rect.fromLTWH(
        window.left - face.left / sx,
        window.top - face.top / sy,
        canvas.width / sx,
        canvas.height / sy,
      );
}

/// The lifted cutout's placement and the band where it fades into the folder.
class PopoutGeometry {
  const PopoutGeometry({
    required this.dst,
    required this.lift,
    required this.featherTop,
    required this.featherBottom,
    required this.alphaTop,
    required this.margins,
  });

  /// Where the cutout's own crop lands on the canvas.
  final Rect dst;

  /// How far the cutout was raised, in canvas pixels.
  final double lift;

  /// The soft erase runs from featherTop down to featherBottom, reaching zero
  /// at featherBottom. featherBottom must sit at or below the face top.
  final double featherTop;
  final double featherBottom;

  /// The tallest point of the cutout on the canvas.
  final double alphaTop;

  /// Transparent space on each side of the cutout: left, top, right, bottom.
  final EdgeInsetsMargins margins;

  bool get hasHeadroom => margins.top > 0 && margins.left > 0 && margins.right > 0;
}

/// Four numbers, so a test can assert on them without a Flutter widget.
class EdgeInsetsMargins {
  const EdgeInsetsMargins(this.left, this.top, this.right, this.bottom);
  final double left, top, right, bottom;

  @override
  String toString() =>
      'left ${left.toStringAsFixed(1)} top ${top.toStringAsFixed(1)} '
      'right ${right.toStringAsFixed(1)} bottom ${bottom.toStringAsFixed(1)}';
}

/// Compute the popout placement.
///
/// [cutoutCrop] is the cutout's own bounding box in poster pixels.
/// [alphaTopInCrop] is the first row of the crop that actually carries alpha,
/// so a model that returns a box taller than its subject does not fake
/// headroom.
///
/// With [lift] null the popout is not moved at all: the face window is chosen
/// so the subject already stands over the folder. That is the honest
/// placement, because a lift duplicates the subject inside the folder.
PopoutGeometry popoutGeometry({
  required FaceFit fit,
  required Rect cutoutCrop,
  required double alphaTopInCrop,
  required double alphaBottomInCrop,
  required FolderShape folder,
  double? lift,
  double rise = 0.09,
  double headroom = 0.035,
  double featherDepth = 0.10,
}) {
  final natural = fit.dstFor(cutoutCrop);
  var useLift = lift ?? 0.0;

  final tallest = natural.top + alphaTopInCrop * fit.sy;

  if (lift == null) {
    // only ever lift upward, and never past the headroom floor. The target is
    // the folder's own top edge, not the face top: the back panel sits above
    // the face, so a subject that only clears the face is still inside the
    // folder and reads as pasted on rather than coming out of it.
    final want = folder.box.top - folder.canvas.height * rise;
    final floor = folder.canvas.height * headroom;
    final target = math.max(want, floor);
    useLift = tallest > target ? tallest - target : 0.0;
  }

  final dst = natural.translate(0, -useLift);
  final alphaTop = tallest - useLift;
  final alphaBottom = dst.top + alphaBottomInCrop * fit.sy;

  // the fade has to finish at the face top, so the folder's panel reads as
  // the thing the subject is coming out of
  final featherBottom = folder.faceTop;
  final featherTop = featherBottom - featherDepth * folder.canvas.height;

  return PopoutGeometry(
    dst: dst,
    lift: useLift,
    featherTop: featherTop,
    featherBottom: featherBottom,
    alphaTop: alphaTop,
    margins: EdgeInsetsMargins(
      dst.left,
      alphaTop,
      folder.canvas.width - dst.right,
      folder.canvas.height - alphaBottom,
    ),
  );
}

/// Coverage of the soft erase at a given canvas y: 1 above the band, 0 at or
/// below featherBottom, smoothstep in between. Exposed because the painter and
/// the tests must agree on it exactly.
double featherCoverage(double y, double featherTop, double featherBottom) {
  if (featherBottom <= featherTop) return y < featherTop ? 1 : 0;
  if (y <= featherTop) return 1;
  if (y >= featherBottom) return 0;
  final t = (y - featherTop) / (featherBottom - featherTop);
  return 1 - (t * t * (3 - 2 * t));
}

/// The soft fade at the poster's own left and right frame, so a shoulder that
/// the photograph itself cut does not read as a straight slice.
double edgeCoverage(double x, double left, double right, double soft) {
  if (soft <= 0) return 1;
  if (x < left + soft) {
    final t = ((x - left) / soft).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
  if (x > right - soft) {
    final t = ((right - x) / soft).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }
  return 1;
}

/// Pick the mode when the caller asked for auto.
///
/// auto never guesses a cutout per person. On a crowd poster the model
/// returns one shape for the whole crowd, so the honest choice is the mask
/// with the feathered popout of that single shape.
PopoutMode chooseMode({
  required double foregroundFraction,
  required bool cutoutIsOneShape,
}) {
  if (foregroundFraction >= 0.92) return PopoutMode.mask;
  if (cutoutIsOneShape) return PopoutMode.popoutFeather;
  return PopoutMode.popoutCutout;
}

enum PopoutMode {
  /// The poster clipped to the folder, nothing lifted.
  mask,

  /// The cutout raised over the folder and feathered into the face.
  popoutFeather,

  /// The cutout raised and cut hard at its own silhouette, no feather.
  popoutCutout,
}

/// True when the cutout's own alpha stops inside the band the folder's face
/// carries, which is what a title crossing the subject does: the model treats
/// the lettering as the bottom of the subject and stops there. The part of the
/// subject under the title is then missing from the popout, and no mode can
/// bring it back, because the title has to stay in the folder.
bool isCutoutLimitedByTitle({
  required double alphaBottomPoster,
  required Rect faceWindow,
  double slack = 0.02,
}) {
  return alphaBottomPoster < faceWindow.bottom - faceWindow.height * slack;
}

/// Convenience: the offset a shadow throws for an angle and distance.
Offset shadowOffset(double angleDegrees, double distance) {
  final a = angleDegrees * math.pi / 180.0;
  return Offset(math.cos(a) * distance, math.sin(a) * distance);
}
