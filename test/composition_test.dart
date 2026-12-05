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

/// The icon's composition, checked as numbers: the subject has to break the
/// folder's own top edge and the folder has to fill the canvas, because a head
/// that only clears the face leaves the top of the icon empty.
void main() {
  testWidgets('the subject breaks the folder top and the folder fills the canvas',
      (tester) async {
    await tester.runAsync(() async {
      final loader = FontLoader('Cairo')..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
      await loader.load();

      final bytes = File('test/poster_real.png').readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final poster = (await codec.getNextFrame()).image;
      final mask = File('test/poster_mask.bin').readAsBytesSync();
      final data = cutoutFromMask(alpha: mask.toList(), width: poster.width, height: poster.height);
      final cutImg = await cutoutImageFrom(poster: poster, cutout: data);
      final cut = EngineCutout(data: data, image: cutImg, mask: await maskImage(data));

      final tpl = (await buildStyleTemplate(FolderStyles.gold))!;
      final doc = buildDocument(
        poster: poster,
        tpl: tpl,
        cut: cut,
        override: PopoutMode.popoutCutout,
        scale: 1,
        dx: 0,
        dy: 0,
        feather: 0.1,
        credit: const CreditSpec(enabled: true, text: 'بطولة · إخراج · تأليف'),
      );

      final pop = doc.popout!;
      final box = doc.folder.box;

      // the head is above the folder's own top edge, not merely above the face
      expect(pop.alphaTop, lessThan(box.top));
      expect(box.top - pop.alphaTop, greaterThan(kCanvas.height * 0.05));

      // and it does that without being lifted, so the subject is drawn once:
      // at most the crop's own transparent headroom is trimmed, never a real
      // lift that would print the subject twice
      expect(pop.lift, lessThan(kCanvas.height * 0.02));

      // the folder now fills most of the canvas width and height
      expect(box.width, greaterThan(kCanvas.width * 0.8));
      expect(box.height, greaterThan(kCanvas.height * 0.55));
      expect(box.top, lessThan(kCanvas.height * 0.36));

      // nothing runs off the canvas, and the credit line still fits below
      expect(pop.alphaTop, greaterThan(kCanvas.height * 0.02));
      expect(pop.dst.left, greaterThan(0));
      expect(box.bottom, lessThanOrEqualTo(kCanvas.height - 60));
    });
  });
}
