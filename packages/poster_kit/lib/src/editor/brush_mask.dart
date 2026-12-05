/// Soft brush mask editor for the popout layer.
///
/// This is the hand tool from his video: erase the cutout where it should
/// disappear into the folder, paint it back where the model took too much.
/// It edits a keep-mask, not the pixels, so the cutout's own alpha is never
/// destroyed and restore always brings back the real edge.
///
///   final = baseAlpha * keep
///
/// Nothing here is third-party. It is a CustomPainter, a brush stamp and an
/// undo stack.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

enum BrushMode { erase, restore }

/// A radial brush stamp, cached per (radius, hardness).
class BrushStamp {
  BrushStamp(this.radius, this.hardness) : _cov = _build(radius, hardness);

  final int radius;
  final double hardness;
  final Float32List _cov;

  int get size => radius * 2 + 1;

  static Float32List _build(int radius, double hardness) {
    final n = radius * 2 + 1;
    final out = Float32List(n * n);
    final double inner =
        (radius * hardness).clamp(0.0, radius.toDouble()).toDouble();
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final dx = x - radius;
        final dy = y - radius;
        final d = (dx * dx + dy * dy).toDouble();
        double a;
        if (d <= inner * inner) {
          a = 1.0;
        } else if (d >= radius * radius) {
          a = 0.0;
        } else {
          final double t =
              ((math.sqrt(d) - inner) / (radius - inner)).toDouble();
          a = 1.0 - (t * t * (3 - 2 * t)); // smoothstep, so no hard ring
        }
        out[y * n + x] = a;
      }
    }
    return out;
  }

  double at(int x, int y) => _cov[y * size + x];
}

class _Patch {
  _Patch(this.x0, this.y0, this.w, this.h, this.before);
  final int x0, y0, w, h;
  final Uint8List before;
}

/// Owns the mask, the brush state and the undo history for one layer.
class MaskEditorController extends ChangeNotifier {
  MaskEditorController({
    required this.width,
    required this.height,
    required Uint8List baseAlpha,
    this.maxUndo = 40,
  })  : assert(baseAlpha.length == width * height),
        _base = baseAlpha,
        _keep = Uint8List(width * height)..fillRange(0, width * height, 255);

  final int width;
  final int height;
  final int maxUndo;

  final Uint8List _base;
  Uint8List _keep;

  final List<_Patch> _undo = <_Patch>[];
  final List<_Patch> _redo = <_Patch>[];

  ui.Image? _maskImage;
  bool _flushScheduled = false;

  BrushMode mode = BrushMode.erase;
  double brushRadius = 48; // in layer pixels
  double hardness = 0.55;

  BrushStamp? _stamp;

  ui.Image? get maskImage => _maskImage;

  /// The cutout's own alpha, before the brush. Exposed so a test can check
  /// that restore never paints past the model's edge.
  Uint8List get baseAlpha => _base;

  /// The keep-mask, 0..255, before it is multiplied by the base.
  Uint8List get keepMask => _keep;
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void setMode(BrushMode m) {
    mode = m;
    notifyListeners();
  }

  void setBrushRadius(double r) {
    brushRadius = r.clamp(2.0, 400.0).toDouble();
    _stamp = null;
    notifyListeners();
  }

  /// Hardness is a slider; it rebuilds the stamp, which is cheap, so it can
  /// run on every frame. Only the blur of a mask is expensive, not this.
  void setHardness(double h) {
    hardness = h.clamp(0.0, 1.0).toDouble();
    _stamp = null;
    notifyListeners();
  }

  BrushStamp get stamp =>
      _stamp ??= BrushStamp(brushRadius.round().clamp(1, 400).toInt(), hardness);

  // ---------------------------------------------------------------- strokes

  Offset? _last;
  _Patch? _open;

  void beginStroke(Offset p) {
    _redo.clear();
    _open = _snapshotFor(p);
    _last = p;
    _stampAt(p);
    _requestFlush();
    notifyListeners();
  }

  void extendStroke(Offset p) {
    if (_last == null) return;
    final from = _last!;
    final dist = (p - from).distance;
    final step = (stamp.radius * 0.35).clamp(1.0, 12.0);
    final n = (dist / step).ceil().clamp(1, 400).toInt();
    for (var i = 1; i <= n; i++) {
      _stampAt(Offset.lerp(from, p, i / n)!);
    }
    _last = p;
    _requestFlush();
    notifyListeners();
  }

  void endStroke() {
    if (_open != null) {
      _undo.add(_open!);
      if (_undo.length > maxUndo) _undo.removeAt(0);
      _open = null;
    }
    _last = null;
    _requestFlush();
    notifyListeners();
  }

  void undo() {
    if (_undo.isEmpty) return;
    final p = _undo.removeLast();
    final now = _read(p.x0, p.y0, p.w, p.h);
    _write(p.x0, p.y0, p.w, p.h, p.before);
    _redo.add(_Patch(p.x0, p.y0, p.w, p.h, now));
    _requestFlush();
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty) return;
    final p = _redo.removeLast();
    final now = _read(p.x0, p.y0, p.w, p.h);
    _write(p.x0, p.y0, p.w, p.h, p.before);
    _undo.add(_Patch(p.x0, p.y0, p.w, p.h, now));
    _requestFlush();
    notifyListeners();
  }

  void resetMask() {
    final p = _snapshotForRect(0, 0, width, height);
    _keep = Uint8List(width * height)..fillRange(0, width * height, 255);
    _undo.add(p);
    _redo.clear();
    _requestFlush();
    notifyListeners();
  }

  // ------------------------------------------------------------------ paint

  void _stampAt(Offset p) {
    final s = stamp;
    final r = s.radius;
    final cx = p.dx.round();
    final cy = p.dy.round();
    final x0 = (cx - r).clamp(0, width).toInt();
    final y0 = (cy - r).clamp(0, height).toInt();
    final x1 = (cx + r + 1).clamp(0, width).toInt();
    final y1 = (cy + r + 1).clamp(0, height).toInt();
    if (x1 <= x0 || y1 <= y0) return;

    _open ??= _snapshotForRect(x0, y0, x1 - x0, y1 - y0);
    _growOpen(x0, y0, x1, y1);

    final erase = mode == BrushMode.erase;
    for (var y = y0; y < y1; y++) {
      final sy = y - (cy - r);
      if (sy < 0 || sy >= s.size) continue;
      for (var x = x0; x < x1; x++) {
        final sx = x - (cx - r);
        if (sx < 0 || sx >= s.size) continue;
        final cov = s.at(sx, sy);
        if (cov <= 0) continue;
        final i = y * width + x;
        final k = _keep[i].toDouble();
        final v = erase ? k * (1.0 - cov) : k + (255.0 - k) * cov;
        _keep[i] = v.clamp(0.0, 255.0).round();
      }
    }
  }

  _Patch _snapshotFor(Offset p) {
    final r = stamp.radius;
    final cx = p.dx.round();
    final cy = p.dy.round();
    final x0 = (cx - r).clamp(0, width).toInt();
    final y0 = (cy - r).clamp(0, height).toInt();
    final x1 = (cx + r + 1).clamp(0, width).toInt();
    final y1 = (cy + r + 1).clamp(0, height).toInt();
    return _snapshotForRect(
        x0, y0, (x1 - x0).clamp(1, width).toInt(), (y1 - y0).clamp(1, height).toInt());
  }

  _Patch _snapshotForRect(int x0, int y0, int w, int h) {
    return _Patch(x0, y0, w, h, _read(x0, y0, w, h));
  }

  /// A stroke grows its patch instead of saving a fresh one per stamp, so the
  /// undo step stays one stroke.
  void _growOpen(int x0, int y0, int x1, int y1) {
    final o = _open!;
    if (x0 >= o.x0 && y0 >= o.y0 && x1 <= o.x0 + o.w && y1 <= o.y0 + o.h) return;
    final nx0 = x0 < o.x0 ? x0 : o.x0;
    final ny0 = y0 < o.y0 ? y0 : o.y0;
    final nx1 = x1 > o.x0 + o.w ? x1 : o.x0 + o.w;
    final ny1 = y1 > o.y0 + o.h ? y1 : o.y0 + o.h;
    final grown = _snapshotForRect(nx0, ny0, nx1 - nx0, ny1 - ny0);
    // restore the already-painted part into the new patch's "before"
    for (var y = o.y0; y < o.y0 + o.h; y++) {
      for (var x = o.x0; x < o.x0 + o.w; x++) {
        final gi = (y - ny0) * grown.w + (x - nx0);
        grown.before[gi] = o.before[(y - o.y0) * o.w + (x - o.x0)];
      }
    }
    _open = grown;
  }

  Uint8List _read(int x0, int y0, int w, int h) {
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      final src = (y0 + y) * width + x0;
      out.setRange(y * w, y * w + w, _keep, src);
    }
    return out;
  }

  void _write(int x0, int y0, int w, int h, Uint8List data) {
    for (var y = 0; y < h; y++) {
      _keep.setRange((y0 + y) * width + x0, (y0 + y) * width + x0 + w, data, y * w);
    }
  }

  // ------------------------------------------------------------------ image

  /// The mask as a white RGBA image whose alpha is base*keep, for dstIn.
  Future<void> flush() async {
    final px = Uint8List(width * height * 4);
    for (var i = 0; i < width * height; i++) {
      final a = (_base[i] * _keep[i]) ~/ 255;
      final o = i * 4;
      px[o] = 255;
      px[o + 1] = 255;
      px[o + 2] = 255;
      px[o + 3] = a;
    }
    final done = Completer<void>();
    ui.decodeImageFromPixels(
      px,
      width,
      height,
      ui.PixelFormat.rgba8888,
      (img) {
        _maskImage?.dispose();
        _maskImage = img;
        if (!done.isCompleted) done.complete();
        notifyListeners();
      },
    );
    return done.future;
  }

  void _requestFlush() {
    if (_flushScheduled) return;
    _flushScheduled = true;
    // one flush per frame, not one per pointer event
    scheduleMicrotask(() {
      _flushScheduled = false;
      flush();
    });
  }

  /// Bake the edit into the layer's own alpha channel.
  Uint8List applyTo(Uint8List alpha) {
    final out = Uint8List(alpha.length);
    for (var i = 0; i < alpha.length; i++) {
      out[i] = (alpha[i] * _keep[i]) ~/ 255;
    }
    return out;
  }

  @override
  void dispose() {
    _maskImage?.dispose();
    _maskImage = null;
    super.dispose();
  }
}

/// The editing surface. Put it over the popout layer at the layer's own
/// aspect; it letterboxes inside whatever box it is given.
class BrushMaskEditor extends StatefulWidget {
  const BrushMaskEditor({
    super.key,
    required this.controller,
    required this.layer,
    this.checkerColor = const Color(0xFF202024),
  });

  final MaskEditorController controller;
  final ui.Image layer;
  final Color checkerColor;

  @override
  State<BrushMaskEditor> createState() => _BrushMaskEditorState();
}

class _BrushMaskEditorState extends State<BrushMaskEditor> {
  int? _pointer;
  Offset? _hover;

  Offset _toLayer(Offset local, Size size) {
    final c = widget.controller;
    final scale = (size.width / c.width).clamp(0.0, double.infinity);
    return local / scale;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AspectRatio(
      aspectRatio: c.width / c.height,
      child: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return Listener(
          onPointerDown: (e) {
            _pointer = e.pointer;
            setState(() => _hover = e.localPosition);
            c.beginStroke(_toLayer(e.localPosition, size));
          },
          onPointerMove: (e) {
            setState(() => _hover = e.localPosition);
            if (_pointer != e.pointer) return;
            c.extendStroke(_toLayer(e.localPosition, size));
          },
          onPointerUp: (e) {
            if (_pointer != e.pointer) return;
            _pointer = null;
            c.endStroke();
          },
          onPointerCancel: (e) {
            if (_pointer != e.pointer) return;
            _pointer = null;
            c.endStroke();
          },
          child: AnimatedBuilder(
            animation: c,
            builder: (context, _) => Stack(
              fit: StackFit.expand,
              children: <Widget>[
                CustomPaint(
                  painter: _MaskPainter(
                    layer: widget.layer,
                    mask: c.maskImage,
                    checker: widget.checkerColor,
                  ),
                  size: size,
                ),
                if (_hover != null)
                  CustomPaint(
                    painter: _CursorPainter(
                      at: _hover!,
                      radius: c.brushRadius * (size.width / c.width),
                      erase: c.mode == BrushMode.erase,
                    ),
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _MaskPainter extends CustomPainter {
  _MaskPainter({required this.layer, required this.mask, required this.checker});

  final ui.Image layer;
  final ui.Image? mask;
  final Color checker;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = checker);
    final dst = Offset.zero & size;
    canvas.saveLayer(dst, Paint());
    canvas.drawImageRect(
      layer,
      Rect.fromLTWH(0, 0, layer.width.toDouble(), layer.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final m = mask;
    if (m != null) {
      canvas.drawImageRect(
        m,
        Rect.fromLTWH(0, 0, m.width.toDouble(), m.height.toDouble()),
        dst,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..filterQuality = FilterQuality.low,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MaskPainter old) =>
      old.layer != layer || old.mask != mask || old.checker != checker;
}


/// حلقة ذهبية عند مؤشر الفرشاة، بنصف قطر الفرشاة نفسه.
class _CursorPainter extends CustomPainter {
  _CursorPainter({required this.at, required this.radius, required this.erase});
  final Offset at;
  final double radius;
  final bool erase;

  @override
  void paint(Canvas canvas, Size size) {
    final r = radius.clamp(2.0, size.shortestSide);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFFE2B455);
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x99FFFFFF);
    canvas.drawCircle(at, r, ring);
    canvas.drawCircle(at, r, inner);
    if (!erase) {
      canvas.drawCircle(at, 2.5, Paint()..color = const Color(0xFFE2B455));
    }
  }

  @override
  bool shouldRepaint(_CursorPainter old) =>
      old.at != at || old.radius != radius || old.erase != erase;
}
