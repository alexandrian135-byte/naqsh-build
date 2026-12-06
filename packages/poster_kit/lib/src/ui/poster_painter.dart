/// Draws a [ComposePlan]. It decides nothing; every number comes from the
/// plan, so what the tests check is what the screen shows.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../model/document.dart';
import '../model/geometry.dart';
import '../pipeline/compose_plan.dart';

class PosterPainter extends CustomPainter {
  PosterPainter({
    required this.doc,
    required this.plan,
    this.cutoutImage,
    this.maskImage,
  });

  final PosterDocument doc;
  final ComposePlan plan;

  /// The cutout's own pixels, alpha included.
  final ui.Image? cutoutImage;

  /// The brush's keep-mask, white with alpha, already baked by the controller.
  final ui.Image? maskImage;

  @override
  void paint(Canvas canvas, Size size) {
    // Fit the square canvas inside whatever box we are given. Scaling by width
    // alone overflows a box that is wider than it is tall and the bottom of the
    // folder gets clipped, which is what the on-screen preview was doing.
    final scale = math.min(
      size.width / plan.canvas.width,
      size.height / plan.canvas.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - plan.canvas.width * scale) / 2,
      (size.height - plan.canvas.height * scale) / 2,
    );
    canvas.scale(scale);

    // The poster turns inside the face; the folder itself never does, so the
    // rotation wraps only the layers that carry poster pixels.
    final rot = doc.rotation;
    final rotated = rot.abs() > 0.01;

    for (final layer in plan.layers) {
      final spins = layer.kind == LayerKind.backSheet ||
          layer.kind == LayerKind.faceArt ||
          layer.kind == LayerKind.popout ||
          layer.kind == LayerKind.popoutShadow;
      if (rotated && spins) {
        final c = doc.folder.face.center;
        canvas.save();
        if (layer.kind == LayerKind.faceArt) canvas.clipRect(doc.folder.face);
        canvas.translate(c.dx, c.dy);
        canvas.rotate(rot * math.pi / 180.0);
        canvas.translate(-c.dx, -c.dy);
      }
      switch (layer.kind) {
        case LayerKind.folderShadow:
          _shadowOfTemplate(canvas, layer);
          break;
        case LayerKind.folder:
          _drawImage(canvas, doc.folderTemplate, null, doc.folder.box);
          break;
        case LayerKind.backSheet:
          _clippedToFolder(canvas, layer, () {
            final dst = rotated
                ? layer.dst.inflate(plan.canvas.longestSide)
                : layer.dst;
            _drawImage(canvas, doc.poster, layer.src, dst);
          });
          break;
        case LayerKind.faceArt:
          _faceArt(canvas, layer);
          break;
        case LayerKind.innerShadow:
          _innerShadow(canvas, layer);
          break;
        case LayerKind.popout:
          _popout(canvas, layer);
          break;
        case LayerKind.popoutShadow:
          _popoutShadow(canvas, layer);
          break;
        case LayerKind.folderFront:
          // the panel below the face, with the face window punched out, so the
          // subject goes behind the folder and the poster stays visible
          final face = doc.folder.face;
          final clip = Path()
            ..addRect(ui.Rect.fromLTRB(
                0, face.top, doc.canvas.width, doc.folder.box.bottom))
            ..addRect(face)
            ..fillType = PathFillType.evenOdd;
          canvas.save();
          canvas.clipPath(clip);
          _drawImage(canvas, doc.folderTemplate, null, doc.folder.box);
          canvas.restore();
          break;
        case LayerKind.logo:
          _logo(canvas, layer);
          break;
        case LayerKind.credit:
          _credit(canvas, layer);
          break;
      }
      if (rotated && spins) canvas.restore();
    }

    canvas.restore();
  }

  void _drawImage(Canvas canvas, ui.Image image, ui.Rect? src, ui.Rect dst,
      {Paint? paint}) {
    final s = src ??
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(
      image,
      s,
      dst,
      paint ?? (Paint()..filterQuality = FilterQuality.high),
    );
  }

  void _shadowOfTemplate(Canvas canvas, PlannedLayer layer) {
    final spec = doc.folderShadow;
    final paint = Paint()
      ..colorFilter = ColorFilter.mode(Color(spec.argb), BlendMode.srcIn)
      ..imageFilter = ui.ImageFilter.blur(sigmaX: layer.blurSigma, sigmaY: layer.blurSigma)
      ..filterQuality = FilterQuality.medium;
    _drawImage(canvas, doc.folderTemplate, null, layer.dst, paint: paint);
  }

  void _clippedToFolder(Canvas canvas, PlannedLayer layer, void Function() body) {
    final bounds = layer.dst;
    // dstIn only changes pixels inside the rect it draws, so anything the body
    // drew outside the template's box would survive. The clip keeps the back
    // sheet from leaking outside the folder. The template image is box-sized.
    canvas.save();
    canvas.clipRect(doc.folder.box);
    canvas.saveLayer(bounds, Paint());
    body();
    // the template's own alpha is the silhouette
    _drawImage(canvas, doc.folderTemplate, null, doc.folder.box,
        paint: Paint()..blendMode = BlendMode.dstIn);
    canvas.restore();
    canvas.restore();
  }

  void _faceArt(Canvas canvas, PlannedLayer layer) {
    final face = doc.folder.face;
    canvas.saveLayer(face, Paint());
    canvas.clipRect(face);

    final m = layer.colorMatrix;
    if (m != null) {
      canvas.saveLayer(face, Paint()..colorFilter = ColorFilter.matrix(m));
    }
    _drawImage(canvas, doc.poster, layer.src, layer.dst);
    if (m != null) canvas.restore();

    final g = doc.gradientFade;
    if (g.enabled) {
      final dir = g.unitDirection();
      final from = face.center - dir * (face.longestSide / 2);
      final to = face.center + dir * (face.longestSide / 2);
      final shader = ui.Gradient.linear(
        from,
        to,
        <Color>[Colors.white, Color.fromRGBO(255, 255, 255, (1 - g.strength).clamp(0.0, 1.0))],
        <double>[g.from.clamp(0.0, 1.0).toDouble(), g.to.clamp(0.0, 1.0).toDouble()],
      );
      canvas.drawRect(face, Paint()..shader = shader..blendMode = BlendMode.dstIn);
    }

    canvas.restore();
  }

  void _innerShadow(Canvas canvas, PlannedLayer layer) {
    final face = doc.folder.face;
    final spec = doc.innerShadow;
    canvas.saveLayer(face, Paint());
    canvas.clipRect(face);

    // everything outside the face, blurred, pushed in by the offset
    final hole = Path()
      ..addRect(face.shift(spec.offset))
      ..addRect(face.inflate(face.longestSide))
      ..fillType = PathFillType.evenOdd;
    final paint = Paint()
      ..color = Color.fromRGBO(0, 0, 0, layer.opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, layer.blurSigma);
    canvas.drawPath(hole, paint);

    canvas.restore();
  }

  void _popout(Canvas canvas, PlannedLayer layer) {
    final img = cutoutImage;
    if (img == null) return;

    canvas.save();
    canvas.clipRect(ui.Rect.fromLTRB(0, 0, doc.canvas.width, doc.folder.box.bottom));
    canvas.saveLayer(
      layer.dst.inflate(64),
      Paint()
        ..blendMode = layer.blend
        ..color = Color.fromRGBO(255, 255, 255, layer.opacity),
    );

    _drawImage(canvas, img, layer.src, layer.dst);

    final mask = maskImage;
    if (mask != null) {
      _drawImage(canvas, mask, layer.src, layer.dst,
          paint: Paint()..blendMode = BlendMode.dstIn);
    }

    if (layer.hasFeather) {
      final top = layer.featherTop!;
      final bottom = layer.featherBottom!;
      final shader = ui.Gradient.linear(
        Offset(0, top),
        Offset(0, bottom),
        <Color>[Colors.white, Color.fromRGBO(255, 255, 255, 0)],
      );
      canvas.drawRect(
        Rect.fromLTRB(layer.dst.left - 64, top, layer.dst.right + 64, layer.dst.bottom + 64),
        Paint()..shader = shader..blendMode = BlendMode.dstIn,
      );
    }

    if (layer.edgeSoft > 0) {
      final l = layer.dst.left;
      final r = layer.dst.right;
      final s = layer.edgeSoft;
      canvas.drawRect(
        Rect.fromLTRB(l, layer.dst.top, l + s, layer.dst.bottom),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(l, 0),
            Offset(l + s, 0),
            <Color>[Color.fromRGBO(255, 255, 255, 0), Colors.white],
          )
          ..blendMode = BlendMode.dstIn,
      );
      canvas.drawRect(
        Rect.fromLTRB(r - s, layer.dst.top, r, layer.dst.bottom),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(r - s, 0),
            Offset(r, 0),
            <Color>[Colors.white, Color.fromRGBO(255, 255, 255, 0)],
          )
          ..blendMode = BlendMode.dstIn,
      );
    }

    canvas.restore();
    canvas.restore();
  }

  void _popoutShadow(Canvas canvas, PlannedLayer layer) {
    final img = cutoutImage;
    if (img == null) return;
    canvas.save();
    canvas.clipRect(ui.Rect.fromLTRB(0, 0, doc.canvas.width, doc.folder.box.bottom));
    final paint = Paint()
      ..colorFilter = ColorFilter.mode(Color(doc.popoutShadow.argb), BlendMode.srcIn)
      ..imageFilter = ui.ImageFilter.blur(
          sigmaX: layer.blurSigma, sigmaY: layer.blurSigma)
      ..filterQuality = FilterQuality.medium;
    _drawImage(canvas, img, layer.src, layer.dst, paint: paint);
    canvas.restore();
  }

  void _logo(Canvas canvas, PlannedLayer layer) {
    final img = doc.logo.image;
    if (img == null) return;
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      layer.dst,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  void _credit(Canvas canvas, PlannedLayer layer) {
    final spec = doc.credit;
    if (!spec.usable) return;
    final tp = TextPainter(
      text: TextSpan(
        text: spec.text,
        style: TextStyle(
          fontFamily: 'Cairo',
          color: Color(spec.color),
          fontSize: 40 * spec.scale,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: layer.dst.width);
    final dx = layer.dst.left + (layer.dst.width - tp.width) / 2;
    final dy = layer.dst.top + (layer.dst.height - tp.height) / 2;
    tp.paint(canvas, ui.Offset(dx, dy));
  }

  @override
  bool shouldRepaint(PosterPainter old) =>
      old.doc != doc ||
      old.plan != plan ||
      old.cutoutImage != cutoutImage ||
      old.maskImage != maskImage;
}
