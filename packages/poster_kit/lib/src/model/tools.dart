/// The six tools' settings, and the arithmetic behind each one.
///
/// Every value a slider produces is turned into a number here first. The
/// painters consume these, and the tests check them without a device.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

/// Tool 2: drop shadow, applied to the folder and to the lifted part
/// separately, so the subject can throw a shadow onto the folder it rises out
/// of without also shadowing the desktop twice.
class ShadowSpec {
  const ShadowSpec({
    this.enabled = false,
    this.distance = 12,
    this.blur = 18,
    this.opacity = 0.45,
    this.angle = 90,
    this.color = 0xFF000000,
  });

  final bool enabled;
  final double distance;
  final double blur;
  final double opacity;

  /// Degrees, clockwise from +x. 90 is straight down, the usual default.
  final double angle;
  final int color;

  ui.Offset get offset {
    final a = angle * math.pi / 180.0;
    return ui.Offset(math.cos(a) * distance, math.sin(a) * distance);
  }

  /// Blur sigma for MaskFilter.blur. Flutter's sigma is roughly a third of a
  /// CSS blur radius, and the sliders speak in the same units as the design.
  double get sigma => math.max(0.0, blur) / 3.0;

  int get argb => (color & 0x00FFFFFF) | ((opacity.clamp(0.0, 1.0) * 255).round() << 24);

  ShadowSpec copyWith({
    bool? enabled,
    double? distance,
    double? blur,
    double? opacity,
    double? angle,
    int? color,
  }) =>
      ShadowSpec(
        enabled: enabled ?? this.enabled,
        distance: distance ?? this.distance,
        blur: blur ?? this.blur,
        opacity: opacity ?? this.opacity,
        angle: angle ?? this.angle,
        color: color ?? this.color,
      );
}

/// Tool 3: inner shadow at the folder edge. This is the effect that makes the
/// poster read as set into the folder: invert the silhouette alpha, blur it,
/// offset it, clip it back to the silhouette, draw it over the poster.
class InnerShadowSpec {
  const InnerShadowSpec({
    this.enabled = false,
    this.distance = 8,
    this.blur = 14,
    this.opacity = 0.55,
    this.angle = 90,
  });

  final bool enabled;
  final double distance;
  final double blur;
  final double opacity;
  final double angle;

  ui.Offset get offset {
    final a = angle * math.pi / 180.0;
    return ui.Offset(math.cos(a) * distance, math.sin(a) * distance);
  }

  double get sigma => math.max(0.0, blur) / 3.0;

  InnerShadowSpec copyWith({
    bool? enabled,
    double? distance,
    double? blur,
    double? opacity,
    double? angle,
  }) =>
      InnerShadowSpec(
        enabled: enabled ?? this.enabled,
        distance: distance ?? this.distance,
        blur: blur ?? this.blur,
        opacity: opacity ?? this.opacity,
        angle: angle ?? this.angle,
      );
}

/// Tool 4: a two-stop linear gradient drawn into the mask with dstIn, so the
/// poster melts into the folder body or off the bottom.
class GradientFadeSpec {
  const GradientFadeSpec({
    this.enabled = false,
    this.from = 0.55,
    this.to = 1.0,
    this.angle = 90,
    this.strength = 1.0,
  });

  final bool enabled;

  /// Stop positions along the gradient line, 0 at the start, 1 at the end.
  final double from;
  final double to;

  /// Degrees; 90 fades downward, which is the common case.
  final double angle;

  /// How far the fade goes: 1 fades to nothing, 0 leaves the art alone.
  final double strength;

  ui.Offset unitDirection() {
    final a = angle * math.pi / 180.0;
    return ui.Offset(math.cos(a), math.sin(a));
  }

  /// Coverage at a normalised position along the gradient line.
  double coverageAt(double t) {
    if (!enabled) return 1;
    final a = math.min(from, to);
    final b = math.max(from, to);
    if (b - a <= 0.0001) return t < a ? 1 : 1 - strength;
    if (t <= a) return 1;
    if (t >= b) return 1 - strength;
    final k = (t - a) / (b - a);
    final eased = k * k * (3 - 2 * k);
    return 1 - eased * strength;
  }

  GradientFadeSpec copyWith({
    bool? enabled,
    double? from,
    double? to,
    double? angle,
    double? strength,
  }) =>
      GradientFadeSpec(
        enabled: enabled ?? this.enabled,
        from: from ?? this.from,
        to: to ?? this.to,
        angle: angle ?? this.angle,
        strength: strength ?? this.strength,
      );
}

/// Tool 5: four blend modes and an opacity, deliberately not the full list.
enum BlendChoice { normal, multiply, screen, softLight }

ui.BlendMode blendModeFor(BlendChoice c) => switch (c) {
      BlendChoice.normal => ui.BlendMode.srcOver,
      BlendChoice.multiply => ui.BlendMode.multiply,
      BlendChoice.screen => ui.BlendMode.screen,
      BlendChoice.softLight => ui.BlendMode.softLight,
    };

class BlendSpec {
  const BlendSpec({this.choice = BlendChoice.normal, this.opacity = 1.0});
  final BlendChoice choice;
  final double opacity;

  ui.BlendMode get mode => blendModeFor(choice);

  BlendSpec copyWith({BlendChoice? choice, double? opacity}) =>
      BlendSpec(choice: choice ?? this.choice, opacity: opacity ?? this.opacity);
}

/// Tool 6: brightness, contrast, saturation, as one 4x5 colour matrix for
/// ColorFilter.matrix.
///
/// brightness is -1..1, contrast -1..1, saturation 0..2 (1 is untouched).
/// Order matters and is fixed: saturation, then contrast, then brightness,
/// so a slider moved twice always lands on the same picture.
class ColorAdjustSpec {
  const ColorAdjustSpec({
    this.enabled = false,
    this.brightness = 0.0,
    this.contrast = 0.0,
    this.saturation = 1.0,
  });

  final bool enabled;
  final double brightness;
  final double contrast;
  final double saturation;

  List<double> get matrix {
    final b = brightness.clamp(-1.0, 1.0);
    final c = contrast.clamp(-1.0, 1.0);
    final s = saturation.clamp(0.0, 2.0);

    // contrast around mid grey
    final k = 1.0 + c;
    final t = 128.0 * (1.0 - k);

    // luminance-preserving saturation
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;

    final sat = <double>[
      sr + s, sg, sb, 0, 0, //
      sr, sg + s, sb, 0, 0, //
      sr, sg, sb + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];

    final bright = b * 255.0;
    final out = List<double>.filled(20, 0);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 5; col++) {
        final v = sat[row * 5 + col];
        out[row * 5 + col] = col == 4 ? v * k + (row < 3 ? t + bright : 0) : v * k;
      }
    }
    return out;
  }

  bool get isIdentity =>
      !enabled || (brightness == 0 && contrast == 0 && saturation == 1);

  ColorAdjustSpec copyWith({
    bool? enabled,
    double? brightness,
    double? contrast,
    double? saturation,
  }) =>
      ColorAdjustSpec(
        enabled: enabled ?? this.enabled,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        saturation: saturation ?? this.saturation,
      );
}

/// The film logo: the transparent PNG the user brings, drawn on the folder's
/// tab, across its face, or at its foot. It is never redrawn or restyled; the
/// user's own file is what lands on the icon.
class LogoSpec {
  const LogoSpec({
    this.enabled = false,
    this.image,
    this.position = 0.0,
    this.scale = 0.6,
  });

  final bool enabled;
  final ui.Image? image;

  /// 0 on the tab, 0.5 across the face, 1 at the foot below the body.
  final double position;

  /// Logo width as a fraction of the folder's width.
  final double scale;

  bool get usable => enabled && image != null;

  LogoSpec copyWith({bool? enabled, ui.Image? image, double? position, double? scale}) =>
      LogoSpec(
        enabled: enabled ?? this.enabled,
        image: image ?? this.image,
        position: position ?? this.position,
        scale: scale ?? this.scale,
      );
}

/// The credit line under the folder: one line of the user's own words.
class CreditSpec {
  const CreditSpec({
    this.enabled = false,
    this.text = '',
    this.color = 0xFFF2E4C4,
    this.scale = 1.0,
  });

  final bool enabled;
  final String text;
  final int color;

  /// 0.8 small, 1.0 normal, 1.25 large.
  final double scale;

  bool get usable => enabled && text.trim().isNotEmpty;

  CreditSpec copyWith({bool? enabled, String? text, int? color, double? scale}) =>
      CreditSpec(
        enabled: enabled ?? this.enabled,
        text: text ?? this.text,
        color: color ?? this.color,
        scale: scale ?? this.scale,
      );
}
