import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

/// The numbers here are the ones the Python reference run printed for the
/// Raja Shivaji poster, so a Dart regression shows up as a changed number
/// rather than as a picture someone has to squint at.
void main() {
  const canvas = ui.Size(1024, 1024);
  const folder = FolderShape(
    box: ui.Rect.fromLTRB(139, 416, 878, 928),
    face: ui.Rect.fromLTRB(142, 454, 876, 929),
    tab: ui.Rect.fromLTRB(139, 416, 878, 454),
    canvas: canvas,
  );

  final fit = FaceFit(
    window: const ui.Rect.fromLTRB(40, 640, 1040, 1340),
    face: folder.face,
    posterSize: const ui.Size(1080, 1600),
  );

  test('the face maps the window onto the face rect exactly', () {
    final dst = fit.dstFor(fit.window);
    expect(dst.left, closeTo(folder.face.left, 0.001));
    expect(dst.top, closeTo(folder.face.top, 0.001));
    expect(dst.width, closeTo(folder.face.width, 0.001));
    expect(dst.height, closeTo(folder.face.height, 0.001));
  });

  test('the popout overhangs the folder instead of being clipped to it', () {
    final g = popoutGeometry(
      fit: fit,
      cutoutCrop: const ui.Rect.fromLTRB(0, 85, 1080, 1600),
      alphaTopInCrop: 5,
      alphaBottomInCrop: 1429,
      folder: folder,
    );

    // wider than the face on both sides: 112.6 .. 905.3 against 142 .. 876
    expect(g.dst.left, closeTo(112.64, 0.5));
    expect(g.dst.right, closeTo(905.36, 0.5));
    expect(g.dst.left, lessThan(folder.face.left));
    expect(g.dst.right, greaterThan(folder.face.right));
  });

  test('nothing touches the canvas and the headroom is real', () {
    final g = popoutGeometry(
      fit: fit,
      cutoutCrop: const ui.Rect.fromLTRB(0, 85, 1080, 1600),
      alphaTopInCrop: 5,
      alphaBottomInCrop: 1429,
      folder: folder,
    );
    expect(g.margins.top, greaterThan(canvas.height * 0.03));
    expect(g.margins.left, greaterThan(0));
    expect(g.margins.right, greaterThan(0));
    expect(g.hasHeadroom, isTrue);
    expect(g.lift, 0);
  });

  test('a subject that starts inside the folder is lifted, never pushed down', () {
    final g = popoutGeometry(
      fit: fit,
      cutoutCrop: const ui.Rect.fromLTRB(0, 1200, 1080, 1600),
      alphaTopInCrop: 10,
      alphaBottomInCrop: 390,
      folder: folder,
    );
    expect(g.lift, greaterThan(0));
    expect(g.alphaTop, lessThan(folder.faceTop));
  });

  test('the feather reaches zero exactly at the face top', () {
    final g = popoutGeometry(
      fit: fit,
      cutoutCrop: const ui.Rect.fromLTRB(0, 85, 1080, 1600),
      alphaTopInCrop: 5,
      alphaBottomInCrop: 1429,
      folder: folder,
    );
    expect(g.featherBottom, folder.faceTop);
    expect(featherCoverage(g.featherTop, g.featherTop, g.featherBottom), 1);
    expect(featherCoverage(g.featherBottom, g.featherTop, g.featherBottom), 0);
    final mid = (g.featherTop + g.featherBottom) / 2;
    expect(featherCoverage(mid, g.featherTop, g.featherBottom), closeTo(0.5, 0.02));
  });

  test('the frame fade only touches the outer band', () {
    expect(edgeCoverage(50, 0, 100, 10), 1);
    expect(edgeCoverage(0, 0, 100, 10), 0);
    expect(edgeCoverage(100, 0, 100, 10), 0);
    expect(edgeCoverage(5, 0, 100, 10), closeTo(0.5, 0.01));
  });

  test('auto refuses to promise a person when the model saw one shape', () {
    expect(chooseMode(foregroundFraction: 0.99, cutoutIsOneShape: true), PopoutMode.mask);
    expect(chooseMode(foregroundFraction: 0.50, cutoutIsOneShape: true),
        PopoutMode.popoutFeather);
    expect(chooseMode(foregroundFraction: 0.20, cutoutIsOneShape: false),
        PopoutMode.popoutCutout);
  });
}
