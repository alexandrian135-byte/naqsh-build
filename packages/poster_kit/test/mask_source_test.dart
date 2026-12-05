import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

void main() {
  const w = 40, h = 40;

  List<int> blank() => List<int>.filled(w * h, 0);

  void box(List<int> m, int x0, int y0, int x1, int y1) {
    for (var y = y0; y < y1; y++) {
      for (var x = x0; x < x1; x++) {
        m[y * w + x] = 255;
      }
    }
  }

  test('an external mask becomes cutout data with measured facts', () {
    final m = blank();
    box(m, 10, 8, 30, 32);
    // the measured facts are the mask's own; hardening is checked on its own
    final c = cutoutFromMask(alpha: m, width: w, height: h, harden: false);

    expect(c.crop.left, 10);
    expect(c.crop.top, 8);
    expect(c.crop.right, 30);
    expect(c.crop.bottom, 32);
    expect(c.alphaTop, 0);
    expect(c.alphaBottom, 24);
    expect(c.foregroundFraction, closeTo(20 * 24 / (w * h), 0.001));
    expect(c.isOneShape, isTrue);
  });

  test('hardening pulls a soft edge in a pixel and kills the halo', () {
    const w = 40, h = 40;
    final m = List<int>.filled(w * h, 0);
    // a box with a three pixel soft edge: 90, 150, 210 then solid
    for (var y = 8; y < 32; y++) {
      for (var x = 10; x < 30; x++) {
        m[y * w + x] = 255;
      }
    }
    for (var y = 8; y < 32; y++) {
      m[y * w + 9] = 90;
      m[y * w + 8] = 40;
    }
    final soft = cutoutFromMask(alpha: m, width: w, height: h, harden: false);
    final hard = cutoutFromMask(alpha: m, width: w, height: h);
    // the half-transparent pixel at x=9 was counted as background before and
    // must not come back as a soft fringe after
    expect(hard.crop.left, greaterThan(soft.crop.left));
    int partial(List<int> a) => a.where((v) => v > 0 && v < 255).length;
    expect(partial(hard.alpha), lessThan(partial(soft.alpha)));
    expect(hard.foregroundFraction, lessThan(soft.foregroundFraction));
  });

  test('two separated shapes are not called one shape', () {
    final m = blank();
    box(m, 2, 2, 12, 12);
    box(m, 26, 26, 38, 38);
    expect(countShapes(alpha: m, width: w, height: h), 2);
    expect(cutoutFromMask(alpha: m, width: w, height: h).isOneShape, isFalse);
  });

  test('a speck does not count as a second shape', () {
    final m = blank();
    box(m, 2, 2, 30, 30);
    m[(38 * w) + 38] = 255;
    expect(countShapes(alpha: m, width: w, height: h), 1);
  });

  test('an empty mask is a real answer, not a crash', () {
    final c = cutoutFromMask(alpha: blank(), width: w, height: h);
    expect(c.foregroundFraction, 0);
    expect(c.isOneShape, isFalse);
  });
}
