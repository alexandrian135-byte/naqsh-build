// Verifies the two painter defects by measuring pixels, not by eye.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

Future<ui.Image> _rec(ui.PictureRecorder r, int w, int h) =>
    r.endRecording().toImage(w, h);

Future<Uint8List> _rgba(ui.Image i) async =>
    (await i.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const canvas = Size(1024, 1024);
  const box = Rect.fromLTWH(200, 420, 624, 480);
  const face = Rect.fromLTWH(200, 470, 624, 430);
  final shape = FolderShape(
    box: box,
    face: face,
    tab: const Rect.fromLTWH(200, 420, 240, 50),
    canvas: canvas,
  );

  Future<ui.Image> template() async {
    final r = ui.PictureRecorder();
    Canvas(r).drawRRect(
      RRect.fromRectAndRadius(Offset.zero & box.size, const Radius.circular(36)),
      Paint()..color = const Color(0xFF808080),
    );
    return _rec(r, box.width.round(), box.height.round());
  }

  const skin = Color(0xFFD9A066);

  test('defect 1: back sheet never leaks outside the folder box', () async {
    final pr = ui.PictureRecorder();
    Canvas(pr).drawRect(const Rect.fromLTWH(0, 0, 600, 900), Paint()..color = const Color(0xFF3060C0));
    final poster = await _rec(pr, 600, 900);
    final doc = PosterDocument(
      poster: poster,
      folderTemplate: await template(),
      folder: shape,
      faceWindow: autoFaceWindow(poster: const Size(600, 900), face: face, subjectTop: 100),
      canvas: canvas,
      folderShadow: const ShadowSpec(enabled: false),
      innerShadow: const InnerShadowSpec(enabled: false),
    );
    final rec = ui.PictureRecorder();
    PosterPainter(doc: doc, plan: buildPlan(doc)).paint(Canvas(rec), canvas);
    final px = await _rgba(await _rec(rec, 1024, 1024));
    var leaked = 0;
    var inside = 0;
    for (var y = 0; y < 1024; y++) {
      for (var x = 0; x < 1024; x++) {
        final a = px[(y * 1024 + x) * 4 + 3];
        final inBox = x >= box.left && x < box.right && y >= box.top && y < box.bottom;
        if (!inBox && a > 0) leaked++;
        if (inBox && a > 200) inside++;
      }
    }
    // ignore: avoid_print
    print('MEASURE leak: opaque pixels outside box = $leaked, inside = $inside');
    expect(leaked, 0);
    expect(inside, greaterThan(200000));
  });

  test('defect 2: popout is not squeezed (head width vs body width)', () async {
    const w = 600, h = 900;
    final pr = ui.PictureRecorder();
    Canvas(pr).drawRect(const Rect.fromLTWH(0, 0, 600, 900), Paint()..color = const Color(0xFF204020));
    final poster = await _rec(pr, w, h);

    final alpha = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final head = math.pow(x - 300, 2) + math.pow(y - 190, 2) < 70 * 70;
        final body = x > 215 && x < 385 && y > 250 && y < 640;
        alpha[y * w + x] = (head || body) ? 255 : 0;
      }
    }
    final cr = ui.PictureRecorder();
    final cc = Canvas(cr);
    final p = Paint()..color = skin;
    cc.drawCircle(const Offset(300, 190), 70, p);
    cc.drawRect(const Rect.fromLTWH(216, 250, 168, 390), p);
    final cutImg = await _rec(cr, w, h);
    final cut = cutoutFromMask(alpha: alpha, width: w, height: h);

    final doc = PosterDocument(
      poster: poster,
      folderTemplate: await template(),
      folder: shape,
      faceWindow: autoFaceWindow(poster: const Size(600, 900), face: face, subjectTop: cut.crop.top),
      canvas: canvas,
      cutout: cut,
      mode: PopoutMode.popoutCutout,
      folderShadow: const ShadowSpec(enabled: false),
      innerShadow: const InnerShadowSpec(enabled: false),
    );
    final plan = buildPlan(doc);
    final rec = ui.PictureRecorder();
    PosterPainter(doc: doc, plan: plan, cutoutImage: cutImg).paint(Canvas(rec), canvas);
    final px = await _rgba(await _rec(rec, 1024, 1024));

    int widthAt(int y) {
      var first = -1, last = -1;
      for (var x = 0; x < 1024; x++) {
        final o = (y * 1024 + x) * 4;
        final d = (px[o] - 0xD9).abs() + (px[o + 1] - 0xA0).abs() + (px[o + 2] - 0x66).abs();
        if (px[o + 3] > 200 && d < 40) {
          if (first < 0) first = x;
          last = x;
        }
      }
      return first < 0 ? 0 : last - first + 1;
    }

    final pop = doc.popout!;
    final sy = doc.fit.sy;
    // head widest row = head centre (poster y 190), body row = poster y 450
    final headY = (pop.dst.top + (190 - cut.crop.top) * sy).round();
    final bodyY = (pop.dst.top + (450 - cut.crop.top) * sy).round();
    final hw = widthAt(headY);
    final bw = widthAt(bodyY);
    final expected = 140 / 168;
    // ignore: avoid_print
    print('MEASURE head=$hw body=$bw ratio=${(hw / bw).toStringAsFixed(3)} expected=${expected.toStringAsFixed(3)} headY=$headY bodyY=$bodyY');
    expect(bw, greaterThan(100));
    expect((hw / bw - expected).abs(), lessThan(0.04));
  });
}
