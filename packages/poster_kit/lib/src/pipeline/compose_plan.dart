/// Turns a document into an ordered list of draw operations.
///
/// The painter executes this and nothing else, which is what makes the whole
/// composition testable without a device: the order of the layers, the rects,
/// the feather band and the blend modes are all plain data.
library;

import 'dart:ui' as ui;

import '../model/document.dart';
import '../model/geometry.dart';
import '../model/tools.dart';

enum LayerKind {
  /// The folder's own drop shadow, thrown on the desktop.
  folderShadow,

  /// The folder template itself: the body, the tab and the frame.
  folder,

  /// The poster carried out past the panel: the sheet behind the front.
  backSheet,

  /// The poster fitted into the face.
  faceArt,

  /// The folder's inner shadow, clipped back to the silhouette.
  innerShadow,

  /// The lifted cutout, with its feather band and its frame fade.
  popout,

  /// The shadow the lifted part throws onto the folder.
  popoutShadow,

  /// The folder's front panel drawn again over the lifted subject.
  folderFront,

  /// The film logo, on the tab, the face or the foot.
  logo,

  /// The credit line under the folder.
  credit,
}

class PlannedLayer {
  const PlannedLayer({
    required this.kind,
    required this.dst,
    this.src,
    this.blend = ui.BlendMode.srcOver,
    this.opacity = 1.0,
    this.blurSigma = 0,
    this.clipToFolder = false,
    this.clipToFace = false,
    this.featherTop,
    this.featherBottom,
    this.edgeSoft = 0,
    this.colorMatrix,
  });

  final LayerKind kind;
  final ui.Rect dst;
  final ui.Rect? src;
  final ui.BlendMode blend;
  final double opacity;
  final double blurSigma;
  final bool clipToFolder;
  final bool clipToFace;

  /// Where the soft erase begins and where it reaches zero.
  final double? featherTop;
  final double? featherBottom;

  /// Width of the soft fade at the poster's own frame, in canvas pixels.
  final double edgeSoft;

  /// 4x5 colour matrix, when the layer is colour adjusted.
  final List<double>? colorMatrix;

  bool get hasFeather => featherTop != null && featherBottom != null;

  @override
  String toString() => '${kind.name} dst=$dst blend=${blend.name}'
      '${hasFeather ? ' feather=$featherTop..$featherBottom' : ''}';
}

class ComposePlan {
  const ComposePlan({required this.canvas, required this.layers});

  final ui.Size canvas;
  final List<PlannedLayer> layers;

  PlannedLayer? layerOf(LayerKind kind) {
    for (final l in layers) {
      if (l.kind == kind) return l;
    }
    return null;
  }
}

/// Where the film logo lands on the canvas. Centered on the folder, its width
/// a fraction of the folder's own width, at the tab, the face centre or the
/// foot, as the position slider says.
ui.Rect logoRect(PosterDocument doc) {
  final img = doc.logo.image;
  if (img == null) return ui.Rect.zero;
  final box = doc.folder.box;
  final canvas = doc.canvas;
  final w = box.width * doc.logo.scale.clamp(0.05, 1.0);
  final h = w * img.height / img.width;
  final left = box.center.dx - w / 2;
  final p = doc.logo.position.clamp(0.0, 1.0);
  final face = doc.folder.face;
  double top;
  if (p <= 0.5) {
    final onTab = face.top - h * 0.85;
    top = onTab + (face.center.dy - onTab) * (p / 0.5);
  } else {
    final aboveCredit = creditRect(doc).top - h - 6;
    top = face.center.dy + (aboveCredit - face.center.dy) * ((p - 0.5) / 0.5);
  }
  if (top + h > canvas.height - 6) top = canvas.height - 6 - h;
  if (top < 0) top = 0;
  return ui.Rect.fromLTWH(left, top, w, h);
}

/// The credit line's band, bottom-anchored so it never leaves the canvas.
ui.Rect creditRect(PosterDocument doc) {
  final box = doc.folder.box;
  final canvas = doc.canvas;
  final h = 64 * doc.credit.scale;
  return ui.Rect.fromLTWH(box.left, canvas.height - 6 - h, box.width, h);
}

ComposePlan buildPlan(PosterDocument doc) {
  final layers = <PlannedLayer>[];
  final canvas = doc.canvas;
  final folder = doc.folder;
  final fit = doc.fit;

  if (doc.folderShadow.enabled) {
    layers.add(PlannedLayer(
      kind: LayerKind.folderShadow,
      dst: folder.box.translate(doc.folderShadow.offset.dx, doc.folderShadow.offset.dy),
      blurSigma: doc.folderShadow.sigma,
      opacity: doc.folderShadow.opacity,
      clipToFolder: true,
    ));
  }

  // the folder itself: body, tab and the frame the poster sits inside
  layers.add(PlannedLayer(
    kind: LayerKind.folder,
    dst: folder.box,
    clipToFolder: true,
  ));

  // the front panel: the face window, with the gradient fade and the colour
  // adjustment living inside this layer so they cannot leak onto the popout
  layers.add(PlannedLayer(
    kind: LayerKind.faceArt,
    dst: folder.face,
    src: doc.faceWindow,
    clipToFace: true,
    colorMatrix: doc.color.isIdentity ? null : doc.color.matrix,
  ));

  if (doc.innerShadow.enabled) {
    layers.add(PlannedLayer(
      kind: LayerKind.innerShadow,
      dst: folder.face,
      blurSigma: doc.innerShadow.sigma,
      opacity: doc.innerShadow.opacity,
      clipToFace: true,
    ));
  }

  final pop = doc.popout;
  final c = doc.cutout;
  if (pop != null && c != null) {
    if (doc.popoutShadow.enabled) {
      layers.add(PlannedLayer(
        kind: LayerKind.popoutShadow,
        dst: pop.dst.translate(doc.popoutShadow.offset.dx, doc.popoutShadow.offset.dy),
        src: c.crop,
        blurSigma: doc.popoutShadow.sigma,
        opacity: doc.popoutShadow.opacity,
        featherTop: doc.resolvedMode == PopoutMode.popoutFeather ? pop.featherTop : null,
        featherBottom: doc.resolvedMode == PopoutMode.popoutFeather ? pop.featherBottom : null,
      ));
    }
    layers.add(PlannedLayer(
      kind: LayerKind.popout,
      dst: pop.dst,
      // only the crop region is drawn into pop.dst; the cutout image is
      // poster-sized, so without this the whole poster is squeezed into the crop
      src: c.crop,
      blend: doc.blend.mode,
      opacity: doc.blend.opacity,
      featherTop: doc.resolvedMode == PopoutMode.popoutFeather ? pop.featherTop : null,
      featherBottom: doc.resolvedMode == PopoutMode.popoutFeather ? pop.featherBottom : null,
      edgeSoft: doc.edgeSoft * pop.dst.width,
    ));
  }

  if (pop != null && c != null) {
    layers.add(PlannedLayer(
      kind: LayerKind.folderFront,
      dst: folder.box,
      clipToFolder: true,
    ));
  }

  if (doc.logo.usable) {
    layers.add(PlannedLayer(kind: LayerKind.logo, dst: logoRect(doc)));
  }

  if (doc.credit.usable) {
    layers.add(PlannedLayer(kind: LayerKind.credit, dst: creditRect(doc)));
  }

  return ComposePlan(canvas: canvas, layers: layers);
}
