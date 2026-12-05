import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:poster_kit/poster_kit.dart';

import 'naqsh_theme.dart';

/// وصف قالب مجلد مبني داخل التطبيق. القالب صورة بمقاس الصندوق وبها ألفا حقيقية؛
/// الألفا وحدها هي الشكل.
class FolderSpec {
  const FolderSpec({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.tabHeight,
    this.radius = 36,
    this.tabFrac = 0.38,
    this.tabSide = 1,
  });

  final String id;
  final String name;
  final double width, height, tabHeight;
  final double radius;

  /// عرض اللسان كنسبة من عرض المجلد.
  final double tabFrac;

  /// -1 يسار، 0 وسط، 1 يمين (المجلد مقروء من اليمين).
  final int tabSide;

  FolderSpec copyWith({double? radius, double? tabFrac, int? tabSide}) => FolderSpec(
        id: id,
        name: name,
        width: width,
        height: height,
        tabHeight: tabHeight,
        radius: radius ?? this.radius,
        tabFrac: tabFrac ?? this.tabFrac,
        tabSide: tabSide ?? this.tabSide,
      );

  static const classic = FolderSpec(
      id: 'classic', name: S.tplClassic, width: 880, height: 616, tabHeight: 64);
  static const wide = FolderSpec(
      id: 'wide', name: S.tplWide, width: 940, height: 546, tabHeight: 55, radius: 31, tabFrac: 0.3);
  static const round = FolderSpec(
      id: 'round', name: S.tplRound, width: 858, height: 638, tabHeight: 70, radius: 106, tabFrac: 0.44, tabSide: 0);
  static const flat = FolderSpec(
      id: 'flat', name: S.tplFlat, width: 902, height: 594, tabHeight: 48, radius: 13, tabFrac: 0.26, tabSide: -1);

  static const builtIn = <FolderSpec>[classic, wide, round, flat];
}

const Size kCanvas = Size(1024, 1024);

/// قالب جاهز للمستند: الصورة + الأبعاد المقاسة.
class BuiltTemplate {
  const BuiltTemplate({required this.image, required this.shape, required this.custom, this.styleId});
  final ui.Image image;
  final FolderShape shape;
  final bool custom;

  /// معرّف الأسلوب التسعة الذي بُني منه، إن كان مبنيًا.
  final String? styleId;
}

Rect _boxFor(double w, double h) {
  const bottom = 950.0;
  final left = (kCanvas.width - w) / 2;
  return Rect.fromLTWH(left, bottom - h, w, h);
}

Path silhouette(FolderSpec s) {
  final w = s.width, h = s.height, th = s.tabHeight, r = s.radius;
  final tabW = (w * s.tabFrac).clamp(r * 2 + 20, w - r * 2);
  final double tabLeft;
  if (s.tabSide < 0) {
    tabLeft = 0;
  } else if (s.tabSide > 0) {
    tabLeft = w - tabW;
  } else {
    tabLeft = (w - tabW) / 2;
  }
  final body = Path()
    ..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(0, th, w, h), Radius.circular(r)));
  final tabR = (r * 0.8).clamp(8.0, th);
  final tab = Path()
    ..addRRect(RRect.fromRectAndCorners(
      Rect.fromLTRB(tabLeft, 0, tabLeft + tabW, th + r),
      topLeft: Radius.circular(tabR),
      topRight: Radius.circular(tabR),
    ));
  return Path.combine(PathOperation.union, body, tab);
}

/// يبني قالبًا بمقاس الصندوق. الوجه (اللوح الأمامي) يُقاس من ألفا الصورة نفسها،
/// مثل قالب المستخدم تمامًا، فلا يظهر ركن مربع خارج الشكل المستدير.
Future<BuiltTemplate> buildTemplate(FolderSpec s) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawPath(silhouette(s), Paint()..color = NC.gold);
  final img = await rec.endRecording().toImage(s.width.round(), s.height.round());
  return (await _measured(img, custom: false))!;
}

/// يقيس قالبًا مبنيًا في الذاكرة: الوجه من ألفا الصورة.
Future<BuiltTemplate?> measureBuiltTemplate(ui.Image img) => _measured(img, custom: false);

Future<BuiltTemplate?> _measured(ui.Image img, {required bool custom}) async {
  final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  final alpha = List<int>.generate(img.width * img.height, (i) => data[i * 4 + 3]);
  var opaque = 0;
  for (final a in alpha) {
    if (a > 128) opaque++;
  }
  // قالب بلا شفافية حقيقية ليس له شكل: نرفضه بدل أن نخمّن
  if (opaque == 0 || opaque > alpha.length * 0.97) return null;
  final w = img.width.toDouble(), h = img.height.toDouble();
  final faceLocal = measureFace(alpha, img.width, img.height, box: Rect.fromLTWH(0, 0, w, h));
  final box = _boxFor(w, h);
  final face = faceLocal.shift(box.topLeft);
  return BuiltTemplate(
    image: img,
    shape: FolderShape(
      box: box,
      face: face,
      tab: Rect.fromLTRB(box.left, box.top, box.right, face.top),
      canvas: kCanvas,
    ),
    custom: custom,
  );
}

/// قالب المستخدم: صورة PNG بألفا. تُصغَّر لتناسب الكانفاس، ويُقاس الوجه من الألفا.
Future<BuiltTemplate?> buildCustomTemplate(Uint8List png) async {
  try {
    final codec = await ui.instantiateImageCodec(png);
    final src = (await codec.getNextFrame()).image;
    var w = src.width.toDouble(), h = src.height.toDouble();
    const maxW = 860.0, maxH = 640.0;
    final k = [maxW / w, maxH / h, 1.0].reduce((a, b) => a < b ? a : b);
    w = (w * k).roundToDouble();
    h = (h * k).roundToDouble();
    if (w < 64 || h < 64) return null;
    final rec = ui.PictureRecorder();
    Canvas(rec).drawImageRect(
      src,
      Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
      Rect.fromLTWH(0, 0, w, h),
      Paint()..filterQuality = FilterQuality.high,
    );
    final img = await rec.endRecording().toImage(w.round(), h.round());
    src.dispose();
    return await _measured(img, custom: true);
  } catch (_) {
    return null;
  }
}
