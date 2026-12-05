import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:naqsh/session.dart';
import 'package:naqsh/styles.dart';
import 'package:poster_kit/poster_kit.dart';

void main() {
  testWidgets('render a real poster with its real mask', (tester) async {
    await tester.runAsync(() async {
      final loader = FontLoader('Cairo')..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
      await loader.load();

      final bytes = File('test/poster_real.png').readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final poster = (await codec.getNextFrame()).image;
      final mask = File('test/poster_mask.bin').readAsBytesSync();
      final w = poster.width, h = poster.height;

      final data = cutoutFromMask(
        alpha: mask.toList(),
        width: w,
        height: h,
      );
      final cutImg = await cutoutImageFrom(poster: poster, cutout: data);
      final cut = EngineCutout(data: data, image: cutImg, mask: await maskImage(data));

      final tpl = await buildStyleTemplate(FolderStyles.gold);
      final doc = buildDocument(
        poster: poster,
        tpl: tpl!,
        cut: cut,
        override: PopoutMode.popoutCutout,
        scale: 1,
        dx: 0,
        dy: 0,
        feather: 0.1,
        credit: const CreditSpec(enabled: true, text: 'بطولة · إخراج · تأليف'),
      );
      Directory('/tmp/renders').createSync(recursive: true);
      File('/tmp/renders/real_icon.png').writeAsBytesSync(await renderPng(doc, cut.image, 1024));

      final masked = doc.copyWith(mode: PopoutMode.mask);
      File('/tmp/renders/real_icon_mask.png').writeAsBytesSync(await renderPng(masked, cut.image, 1024));
      // ignore: avoid_print
      print('cut: fg=${data.foregroundFraction.toStringAsFixed(3)} one=${data.isOneShape} crop=${data.crop}');
    });
  });
}
