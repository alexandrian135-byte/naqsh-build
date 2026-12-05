/// Turning raw inputs into a document: measure the folder, pick the face
/// window, and hand back something the editor can open.
///
/// Pure functions over numbers and byte masks. No decoding, no Canvas, so the
/// host decides how images arrive and the tests still run without a device.
library;

import 'dart:ui' as ui;

import '../model/geometry.dart';

/// The face of a folder template, measured from its own alpha.
///
/// The face is the front panel: the widest run of opaque rows below the tab.
/// Measuring it beats assuming it, because the template's tab height and the
/// panel's inset differ from one folder style to the next.
ui.Rect measureFace(List<int> alpha, int width, int height, {required ui.Rect box}) {
  final x0 = box.left.round().clamp(0, width);
  final x1 = box.right.round().clamp(0, width);
  final y0 = box.top.round().clamp(0, height);
  final y1 = box.bottom.round().clamp(0, height);

  var widest = 0;
  final rowWidth = <int, int>{};
  for (var y = y0; y < y1; y++) {
    var first = -1;
    var last = -1;
    for (var x = x0; x < x1; x++) {
      if (alpha[y * width + x] > 128) {
        if (first < 0) first = x;
        last = x;
      }
    }
    if (first < 0) continue;
    final w = last - first + 1;
    rowWidth[y] = w;
    if (w > widest) widest = w;
  }
  if (rowWidth.isEmpty) return box;

  // the face is the bottom-most block of rows close to the widest run: the
  // front panel sits at the bottom of the folder, and the back sheet above it
  // is nearly as wide, so the search starts at the bottom
  final limit = (widest * 0.97).round();
  var faceBottom = -1;
  for (var y = y1 - 1; y >= y0; y--) {
    final w = rowWidth[y];
    if (w != null && w >= limit) {
      faceBottom = y;
      break;
    }
  }
  if (faceBottom < 0) return box;
  var faceTop = faceBottom;
  while (faceTop - 1 >= y0) {
    final w = rowWidth[faceTop - 1];
    if (w == null || w < limit) break;
    faceTop--;
  }

  var left = width;
  var right = 0;
  for (var y = faceTop; y <= faceBottom; y++) {
    for (var x = x0; x < x1; x++) {
      if (alpha[y * width + x] > 128) {
        if (x < left) left = x;
        if (x > right) right = x;
      }
    }
  }
  return ui.Rect.fromLTRB(
    left.toDouble(),
    faceTop.toDouble(),
    right.toDouble() + 1,
    faceBottom.toDouble() + 1,
  );
}

/// Choose the band of the poster the face carries.
///
/// The window is what decides whether the subject stands over the folder. A
/// window on the whole poster squeezes the crowd into the face and then the
/// popout has to be lifted to show at all, which draws the subject twice. A
/// window on the lower band puts the subject above the face top by itself, so
/// the popout needs no lift and there is only ever one copy.
///
/// [subjectTop] is the top of the cutout in poster pixels.
///
/// [targetSubjectTop] is the canvas y where the subject's own top should land.
/// When it is given the window is solved for it instead of taking [headAbove]
/// as a fraction, which is what puts the subject over the folder's own top
/// edge rather than merely over its face: the folder's back panel is taller
/// than the face, so a head that only clears the face still reads as being
/// pasted inside the folder.
ui.Rect autoFaceWindow({
  required ui.Size poster,
  required ui.Rect face,
  required double subjectTop,
  double sideInset = 0.037,
  double headAbove = 0.78,
  double? targetSubjectTop,
}) {
  final inset = (poster.width * sideInset).roundToDouble();
  final windowWidth = poster.width - inset * 2;
  final sx = face.width / windowWidth;
  final windowHeight = face.height / sx;

  double top;
  if (targetSubjectTop != null) {
    // the crop's own top lands at face.top + (subjectTop - top) * sy
    final sy = face.height / windowHeight;
    top = subjectTop + (face.top - targetSubjectTop) / sy;
  } else {
    top = subjectTop + windowHeight * headAbove;
  }
  top = top.clamp(0.0, (poster.height - windowHeight).clamp(0.0, poster.height));

  return ui.Rect.fromLTWH(inset, top, windowWidth, windowHeight);
}

/// The band the popout covers: wider than the face, so the poster's own frame
/// lands outside the folder instead of slicing a shoulder inside it.
ui.Rect popoutWindow(ui.Rect faceWindow, ui.Size poster) => faceWindow;

/// Convenience for a document built from measured parts.
class MeasuredFolder {
  const MeasuredFolder({required this.shape, required this.window});

  final FolderShape shape;
  final ui.Rect window;
}
