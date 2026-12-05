// Visual harness, not an assertion test: paints PosterPainter with a real
// folder template and a real cutout and writes the frames to /tmp so the two
// shadow paths can be looked at. Run it, then open the PNGs.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

/// A box-sized folder silhouette with real alpha.
Future<ui.Image> _boxTemplate(int w, int h) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), const Radius.circular(40)),
    Paint()..color = const Color(0xFFC08040),
  );
  return rec.endRecording().toImage(w, h);
}

Future<ui.Image> _paint(ui.PictureRecorder rec, Size size) async {
  final pic = rec.endRecording();
  return pic.toImage(size.width.round(), size.height.round());
}

Future<void> _save(ui.Image img, String path) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('paint the two shadow paths', () async {
    // بوستر حقيقي: تدرّج + شريط عنوان، بمقاس 600x900.
    final posterRec = ui.PictureRecorder();
    final pc = Canvas(posterRec);
    pc.drawRect(
      const Rect.fromLTWH(0, 0, 600, 900),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          const Offset(600, 900),
          const [Color(0xFF102A44), Color(0xFFB4552A)],
        ),
    );
    pc.drawRect(
      const Rect.fromLTWH(0, 760, 600, 140),
      Paint()..color = const Color(0xFF0B0B0B),
    );
    pc.drawRect(
      const Rect.fromLTWH(40, 800, 380, 44),
      Paint()..color = const Color(0xFFF2E9D8),
    );
    final poster = await _paint(posterRec, const Size(600, 900));

    // قالب فولدر حقيقي بألفا من أصول التطبيق.
    final template = await _boxTemplate(844, 600);

    const canvas = Size(1024, 1024);
    const face = Rect.fromLTWH(120, 380, 784, 470);
    final shape = FolderShape(
      box: const Rect.fromLTWH(90, 300, 844, 600),
      face: face,
      tab: const Rect.fromLTWH(120, 320, 420, 90),
      canvas: canvas,
    );

    // قصّ صناعي: راس + جسم، عشان مسار الـ popout يشتغل زي ما بيشتغل مع شخص.
    const w = 600, h = 900;
    final alpha = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final head = math.pow(x - 300, 2) + math.pow(y - 190, 2) < 70 * 70;
        final body = x > 215 && x < 385 && y > 250 && y < 640;
        alpha[y * w + x] = (head || body) ? 255 : 0;
      }
    }

    // صورة القصّ نفسها: الجسم بلون بشرة على خلفية شفافة.
    final cutRec = ui.PictureRecorder();
    final cc = Canvas(cutRec);
    final skin = Paint()..color = const Color(0xFFD9A066);
    cc.drawCircle(const Offset(300, 190), 70, skin);
    cc.drawRect(const Rect.fromLTWH(215, 250, 170, 390), skin);
    final cutoutImage = await _paint(cutRec, const Size(600, 900));

    final cutout = CutoutData(
      alpha: alpha,
      width: w,
      height: h,
      crop: const Rect.fromLTRB(215, 120, 385, 640),
      alphaTop: 0,
      alphaBottom: 520,
      foregroundFraction: 0.19,
      isOneShape: true,
    );

    final window = autoFaceWindow(
      poster: const Size(600, 900),
      face: face,
      subjectTop: 120,
    );

    for (final withCutout in [false, true]) {
      final doc = PosterDocument(
        poster: poster,
        folderTemplate: template,
        folder: shape,
        faceWindow: window,
        canvas: canvas,
        cutout: withCutout ? cutout : null,
      );
      final plan = buildPlan(doc);
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      // خلفية الشاشة عشان الظلال تبان
      c.drawRect(
        Rect.fromLTWH(0, 0, canvas.width, canvas.height),
        Paint()..color = const Color(0xFF1A1A1A),
      );
      PosterPainter(doc: doc, plan: plan, cutoutImage: withCutout ? cutoutImage : null)
          .paint(c, canvas);
      final img = await _paint(rec, canvas);
      final path = withCutout ? '${Directory.systemTemp.path}/pk_paint_popout.png' : '${Directory.systemTemp.path}/pk_paint_mask.png';
      await _save(img, path);
      // ignore: avoid_print
      print('WROTE $path mode=${doc.resolvedMode} layers=${plan.layers.map((l) => "${l.kind.name}(dst=${l.dst},blur=${l.blurSigma})").join(" ")}');
    }
  });
}
