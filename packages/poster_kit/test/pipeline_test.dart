import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

void main() {
  test('the face is measured from the template alpha, not assumed', () {
    const w = 200, h = 200;
    final alpha = List<int>.filled(w * h, 0);
    void fill(int x0, int y0, int x1, int y1) {
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          alpha[y * w + x] = 255;
        }
      }
    }

    fill(10, 20, 60, 60); // the tab, narrower and to one side
    fill(20, 60, 180, 180); // the front panel

    final face = measureFace(
      alpha,
      w,
      h,
      box: const ui.Rect.fromLTRB(0, 0, 200, 200),
    );
    expect(face.top, 60);
    expect(face.bottom, 180);
    expect(face.left, 20);
    expect(face.right, 180);
  });

  test('the window puts the subject above the face so no lift is needed', () {
    final window = autoFaceWindow(
      poster: const ui.Size(1080, 1600),
      face: const ui.Rect.fromLTRB(142, 454, 876, 929),
      subjectTop: 90,
    );
    // the reference run used 40..1040 x 640..1340
    expect(window.left, closeTo(40, 1));
    expect(window.width, closeTo(1000, 1));
    expect(window.top, closeTo(594.7, 2));
    expect(window.height, closeTo(647.1, 2));
  });

  test('a window that high leaves the subject standing over the folder', () {
    final window = autoFaceWindow(
      poster: const ui.Size(1080, 1600),
      face: const ui.Rect.fromLTRB(142, 454, 876, 929),
      subjectTop: 90,
    );
    final fit = FaceFit(
      window: window,
      face: const ui.Rect.fromLTRB(142, 454, 876, 929),
      posterSize: const ui.Size(1080, 1600),
    );
    final dst = fit.dstFor(const ui.Rect.fromLTRB(0, 85, 1080, 1600));
    expect(dst.top, lessThan(454)); // the cutout starts above the face
    expect(dst.left, lessThan(142)); // and overhangs the folder
  });
}
