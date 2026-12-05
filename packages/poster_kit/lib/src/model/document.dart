/// The document the editor edits: one poster, one folder template, and every
/// setting that decides what the icon looks like.
library;

import 'dart:ui' as ui;

import 'geometry.dart';
import 'tools.dart';

/// The cutout handed to the app by the pipeline.
///
/// [alpha] is a single-channel mask at the poster's own size, 0..255. It is
/// kept separate from the poster so the brush edits a keep-mask on top of it
/// and the real edge can always be restored.
class CutoutData {
  const CutoutData({
    required this.alpha,
    required this.width,
    required this.height,
    required this.crop,
    required this.alphaTop,
    required this.alphaBottom,
    required this.foregroundFraction,
    required this.isOneShape,
  });

  final List<int> alpha;
  final int width;
  final int height;

  /// The cutout's bounding box in poster pixels.
  final ui.Rect crop;

  /// First and last rows of the crop that carry real alpha.
  final double alphaTop;
  final double alphaBottom;

  /// How much of the poster the model called foreground, 0..1. Above 0.92 the
  /// model is not isolating anything, and the honest answer is the mask mode.
  final double foregroundFraction;

  /// True when the model returned one connected shape, which is what a crowd
  /// poster gives: the whole crowd, not a person.
  final bool isOneShape;

  /// What the UI is allowed to promise. The app must never say a crowd poster
  /// gives a cutout per person.
  String get promise => isOneShape
      ? 'القص هو المجموعة كلها كشكل واحد'
      : 'القص هو الشخص المحدد';
}

class PosterDocument {
  PosterDocument({
    required this.poster,
    required this.folderTemplate,
    required this.folder,
    required this.faceWindow,
    required this.canvas,
    this.cutout,
    this.mode,
    this.lift,
    this.featherDepth = 0.10,
    this.edgeSoft = 0.02,
    this.folderShadow = const ShadowSpec(enabled: true),
    this.popoutShadow = const ShadowSpec(enabled: false, distance: 18, blur: 26, opacity: 0.55),
    this.innerShadow = const InnerShadowSpec(enabled: true),
    this.gradientFade = const GradientFadeSpec(),
    this.blend = const BlendSpec(),
    this.color = const ColorAdjustSpec(),
    this.logo = const LogoSpec(),
    this.credit = const CreditSpec(),
    this.rotation = 0.0,
    this.titleLayerVisible = true,
  });

  final ui.Image poster;
  final ui.Image folderTemplate;
  final FolderShape folder;

  /// The band of the poster the face carries, in poster pixels.
  final ui.Rect faceWindow;
  final ui.Size canvas;

  final CutoutData? cutout;

  /// Null means auto, which [resolvedMode] settles from the cutout.
  final PopoutMode? mode;

  /// Null means the popout is not lifted; the face window does the work.
  final double? lift;

  final double featherDepth;
  final double edgeSoft;

  final ShadowSpec folderShadow;
  final ShadowSpec popoutShadow;
  final InnerShadowSpec innerShadow;
  final GradientFadeSpec gradientFade;
  final BlendSpec blend;
  final ColorAdjustSpec color;

  /// The film logo and the credit line, both the user's own files and words.
  final LogoSpec logo;
  final CreditSpec credit;

  /// The poster's rotation inside the face, degrees clockwise.
  final double rotation;

  /// His own empty title layer: the app never bakes text into the art.
  final bool titleLayerVisible;

  FaceFit get fit => FaceFit(
        window: faceWindow,
        face: folder.face,
        posterSize: ui.Size(poster.width.toDouble(), poster.height.toDouble()),
      );

  /// True when the cutout stops inside the face window: the title crossed the
  /// subject and the model stopped at the lettering.
  bool get cutoutLimitedByTitle {
    final c = cutout;
    if (c == null) return false;
    return isCutoutLimitedByTitle(
      alphaBottomPoster: c.crop.top + c.alphaBottom,
      faceWindow: faceWindow,
    );
  }

  PopoutMode get resolvedMode {
    if (mode != null) return mode!;
    final c = cutout;
    if (c == null) return PopoutMode.mask;
    return chooseMode(
      foregroundFraction: c.foregroundFraction,
      cutoutIsOneShape: c.isOneShape,
    );
  }

  PopoutGeometry? get popout {
    final c = cutout;
    if (c == null || resolvedMode == PopoutMode.mask) return null;
    return popoutGeometry(
      fit: fit,
      cutoutCrop: c.crop,
      alphaTopInCrop: c.alphaTop,
      alphaBottomInCrop: c.alphaBottom,
      folder: folder,
      lift: lift,
      featherDepth: featherDepth,
    );
  }

  PosterDocument copyWith({
    CutoutData? cutout,
    PopoutMode? mode,
    double? lift,
    double? featherDepth,
    double? edgeSoft,
    ShadowSpec? folderShadow,
    ShadowSpec? popoutShadow,
    InnerShadowSpec? innerShadow,
    GradientFadeSpec? gradientFade,
    BlendSpec? blend,
    ColorAdjustSpec? color,
    LogoSpec? logo,
    CreditSpec? credit,
    double? rotation,
    bool? titleLayerVisible,
  }) =>
      PosterDocument(
        poster: poster,
        folderTemplate: folderTemplate,
        folder: folder,
        faceWindow: faceWindow,
        canvas: canvas,
        cutout: cutout ?? this.cutout,
        mode: mode ?? this.mode,
        lift: lift ?? this.lift,
        featherDepth: featherDepth ?? this.featherDepth,
        edgeSoft: edgeSoft ?? this.edgeSoft,
        folderShadow: folderShadow ?? this.folderShadow,
        popoutShadow: popoutShadow ?? this.popoutShadow,
        innerShadow: innerShadow ?? this.innerShadow,
        gradientFade: gradientFade ?? this.gradientFade,
        blend: blend ?? this.blend,
        color: color ?? this.color,
        logo: logo ?? this.logo,
        credit: credit ?? this.credit,
        rotation: rotation ?? this.rotation,
        titleLayerVisible: titleLayerVisible ?? this.titleLayerVisible,
      );
}
