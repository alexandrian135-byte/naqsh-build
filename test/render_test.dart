import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naqsh/session.dart';
import 'package:naqsh/styles.dart';
import 'package:naqsh/templates.dart';
import 'package:poster_kit/poster_kit.dart';

/// يرسم ملفات PNG حقيقية للمراجعة البصرية: التسعة، ثم أيقونة كاملة
/// بشعار فيلم وسطر اعتماد.
Future<ui.Image> _poster() async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  const w = 600, h = 800;
  c.drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(600, 800),
        const <Color>[Color(0xFF2C5D8A), Color(0xFF0E1A26)],
      ),
  );
  c.drawCircle(const Offset(300, 300), 130, Paint()..color = const Color(0xFFE9C58A));
  c.drawRect(const Rect.fromLTWH(120, 480, 360, 240), Paint()..color = const Color(0xFF7A3A2A));
  final pic = rec.endRecording();
  final img = await pic.toImage(w, h);
  pic.dispose();
  return img;
}

Future<ui.Image> _logo() async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  const w = 600, h = 240;
  final tp = TextPainter(
    text: const TextSpan(
      text: 'اسم الفيلم',
      style: TextStyle(
          fontFamily: 'Cairo',
          color: Color(0xFFF6E7C6),
          fontSize: 96,
          fontWeight: FontWeight.w800),
    ),
    textDirection: TextDirection.rtl,
  )..layout();
  tp.paint(c, Offset((w - tp.width) / 2, (h - tp.height) / 2));
  final pic = rec.endRecording();
  final img = await pic.toImage(w, h);
  pic.dispose();
  return img;
}

Future<void> _write(String path, ui.Image img) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  testWidgets('render nine styles and a full icon', (tester) async {
    await tester.runAsync(() async {
      final loader = FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
      await loader.load();
      Directory('/tmp/renders').createSync(recursive: true);
      for (final st in FolderStyles.all) {
        final t = await buildStyleTemplate(st);
        expect(t, isNotNull, reason: 'style ${st.id} built');
        await _write('/tmp/renders/style_${st.id}.png', t!.image);
      }

      final poster = await _poster();
      final tpl = await buildStyleTemplate(FolderStyles.gold);
      final logo = await _logo();

      // قناع اصطناعي: دائرة في وسط البوستر
      final w = poster.width, h = poster.height;
      final alpha = List<int>.filled(w * h, 0);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final dx = x - 300.0, dy = y - 300.0;
          final d = (dx * dx + dy * dy) / (130.0 * 130.0);
          if (d < 1.0) alpha[y * w + x] = 255;
        }
      }
      final data = cutoutFromMask(alpha: alpha, width: w, height: h);
      final cutImg = await cutoutImageFrom(poster: poster, cutout: data);
      final cut = EngineCutout(data: data, image: cutImg, mask: await maskImage(data));

      final doc = buildDocument(
        poster: poster,
        tpl: tpl!,
        cut: cut,
        override: PopoutMode.popoutCutout,
        scale: 1,
        dx: 0,
        dy: 0,
        feather: 0.1,
        logo: LogoSpec(enabled: true, image: logo, position: 0.0, scale: 0.6),
        credit: const CreditSpec(enabled: true, text: 'بطولة · إخراج · تأليف', scale: 1.0),
      );

      final png = await renderPng(doc, cut.image, 512);
      File('/tmp/renders/icon_full.png').writeAsBytesSync(png);

      // نفس الأيقونة بدوران 20 درجة، للتأكد أن الدوران يعمل
      final rot = doc.copyWith(rotation: 20);
      File('/tmp/renders/icon_rot20.png').writeAsBytesSync(await renderPng(rot, cut.image, 512));

      // شعار في القدم
      final foot = doc.copyWith(logo: LogoSpec(enabled: true, image: logo, position: 1.0, scale: 0.5));
      File('/tmp/renders/icon_logo_foot.png').writeAsBytesSync(await renderPng(foot, cut.image, 512));
    });
  });
}
