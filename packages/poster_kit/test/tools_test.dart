import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

void main() {
  group('shadow', () {
    test('angle 90 with distance 12 falls straight down', () {
      const s = ShadowSpec(enabled: true, angle: 90, distance: 12, blur: 18, opacity: 0.5);
      expect(s.offset.dx, closeTo(0, 0.001));
      expect(s.offset.dy, closeTo(12, 0.001));
      expect(s.sigma, closeTo(6, 0.001));
      expect((s.argb >> 24) & 0xFF, 128);
    });

    test('angle 0 with distance 10 falls to the right', () {
      const s = ShadowSpec(enabled: true, angle: 0, distance: 10);
      expect(s.offset.dx, closeTo(10, 0.001));
      expect(s.offset.dy, closeTo(0, 0.001));
    });
  });

  group('inner shadow', () {
    test('its offset follows the same convention as the drop shadow', () {
      const s = InnerShadowSpec(enabled: true, angle: 90, distance: 8, blur: 14);
      expect(s.offset.dy, closeTo(8, 0.001));
      expect(s.sigma, closeTo(14 / 3, 0.001));
    });
  });

  group('gradient fade', () {
    test('a disabled fade leaves the art alone', () {
      const g = GradientFadeSpec();
      expect(g.coverageAt(0), 1);
      expect(g.coverageAt(1), 1);
    });

    test('the two stops are the ends of the fade', () {
      const g = GradientFadeSpec(enabled: true, from: 0.5, to: 1.0, strength: 1.0);
      expect(g.coverageAt(0.2), 1);
      expect(g.coverageAt(0.5), 1);
      expect(g.coverageAt(1.0), 0);
      expect(g.coverageAt(0.75), closeTo(0.5, 0.02));
    });

    test('strength keeps part of the art', () {
      const g = GradientFadeSpec(enabled: true, from: 0.0, to: 1.0, strength: 0.4);
      expect(g.coverageAt(1.0), closeTo(0.6, 0.001));
    });
  });

  group('blend', () {
    test('only four modes are offered', () {
      expect(BlendChoice.values.length, 4);
      expect(blendModeFor(BlendChoice.normal), ui.BlendMode.srcOver);
      expect(blendModeFor(BlendChoice.multiply), ui.BlendMode.multiply);
      expect(blendModeFor(BlendChoice.screen), ui.BlendMode.screen);
      expect(blendModeFor(BlendChoice.softLight), ui.BlendMode.softLight);
    });
  });

  group('colour', () {
    test('all sliders at rest is the identity matrix', () {
      const c = ColorAdjustSpec(enabled: true);
      final m = c.matrix;
      final identity = <double>[
        1, 0, 0, 0, 0, //
        0, 1, 0, 0, 0, //
        0, 0, 1, 0, 0, //
        0, 0, 0, 1, 0, //
      ];
      for (var i = 0; i < 20; i++) {
        expect(m[i], closeTo(identity[i], 0.0001), reason: 'index $i');
      }
      expect(c.isIdentity, isTrue);
    });

    test('brightness adds to the offset column only', () {
      const c = ColorAdjustSpec(enabled: true, brightness: 0.2);
      final m = c.matrix;
      expect(m[4], closeTo(51, 0.001));
      expect(m[9], closeTo(51, 0.001));
      expect(m[14], closeTo(51, 0.001));
      expect(m[0], closeTo(1, 0.0001));
    });

    test('zero saturation is a pure luminance matrix', () {
      const c = ColorAdjustSpec(enabled: true, saturation: 0);
      final m = c.matrix;
      expect(m[0], closeTo(0.2126, 0.0001));
      expect(m[1], closeTo(0.7152, 0.0001));
      expect(m[2], closeTo(0.0722, 0.0001));
    });
  });
}
