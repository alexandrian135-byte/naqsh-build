import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:poster_kit/poster_kit.dart';

import 'naqsh_theme.dart';
import 'templates.dart';

/// أسلوب فولدر واحد: سيلويت من أشكال FolderCraft التسعة + مادة من لوحة نقش.
class FolderStyle {
  const FolderStyle({
    required this.id,
    required this.name,
    required this.tab,
    required this.body,
    required this.edge,
    required this.shape,
    this.ink = 0xFF2A1A0A,
  });

  final String id;
  final String name;

  /// لون اللسان وأعلى الواجهة.
  final int tab;

  /// لون الجسم العميق.
  final int body;

  /// لون الحافة.
  final int edge;

  /// سيلويت FolderCraft: classic, rounded, sharp, tall, wide, double, cut,
  /// sleeve, badge.
  final String shape;

  /// لون النص فوق هذا الأسلوب.
  final int ink;
}

class FolderStyles {
  const FolderStyles._();

  /// التسعة. الأسماء والألوان من ماكيت «شكل الفولدر»، والسيليت من أشكال
  /// FolderCraft التسعة نفسها (كل شكل يغيّر جسم الفولدر، مش لونه فقط).
  static const all = <FolderStyle>[
    FolderStyle(
      id: 'gold',
      name: 'ذهبي',
      tab: 0xFFECC783,
      body: 0xFFB07A2A,
      edge: 0xFF8A5E1B,
      shape: 'classic',
    ),
    FolderStyle(
      id: 'poster',
      name: 'بوستر',
      tab: 0xFFC8813F,
      body: 0xFF86421A,
      edge: 0xFF5E2F12,
      shape: 'tall',
      ink: 0xFFFFF1DC,
    ),
    FolderStyle(
      id: 'dark',
      name: 'غامق',
      tab: 0xFF5D6A74,
      body: 0xFF3B4650,
      edge: 0xFF2A333B,
      shape: 'sharp',
      ink: 0xFFF2F6FA,
    ),
    FolderStyle(
      id: 'bronze',
      name: 'برونزي',
      tab: 0xFFD2A04B,
      body: 0xFF8A6520,
      edge: 0xFF644713,
      shape: 'wide',
    ),
    FolderStyle(
      id: 'copper',
      name: 'نحاسي',
      tab: 0xFFD99364,
      body: 0xFF8E4E28,
      edge: 0xFF66371B,
      shape: 'rounded',
    ),
    FolderStyle(
      id: 'charcoal',
      name: 'فحمي',
      tab: 0xFF6E6058,
      body: 0xFF423832,
      edge: 0xFF2C2622,
      shape: 'cut',
      ink: 0xFFF5EFE8,
    ),
    FolderStyle(
      id: 'maroon',
      name: 'مارون',
      tab: 0xFF973838,
      body: 0xFF5E1F1F,
      edge: 0xFF431414,
      shape: 'double',
      ink: 0xFFFFE9E0,
    ),
    FolderStyle(
      id: 'ivory',
      name: 'عاجي',
      tab: 0xFFF8EBCF,
      body: 0xFFD9C6A0,
      edge: 0xFFB5A178,
      shape: 'sleeve',
    ),
    FolderStyle(
      id: 'silver',
      name: 'فضي',
      tab: 0xFFD2D5DA,
      body: 0xFF9AA0A8,
      edge: 0xFF737A83,
      shape: 'badge',
    ),
  ];

  static FolderStyle byId(String? id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.first);

  static const gold = FolderStyle(
    id: 'gold',
    name: 'ذهبي',
    tab: 0xFFECC783,
    body: 0xFFB07A2A,
    edge: 0xFF8A5E1B,
    shape: 'classic',
  );
}

/// هندسة السيلويت التسعة، منقولة من FolderCraft (نسب، لا مقاسات ثابتة).
Path _backPanel(Rect r, String shape) {
  var tr = 0.34, nr = 0.16, tabH = 0.16, rrF = 0.07, bodyTopF = 0.9;
  var secondTab = false, centerTab = false;
  switch (shape) {
    case 'rounded':
      rrF = 0.18;
      tr = 0.46;
      break;
    case 'sharp':
      rrF = 0.0;
      nr = 0.0;
      break;
    case 'tall':
      tr = 0.24;
      tabH = 0.12;
      break;
    case 'wide':
      tr = 0.52;
      tabH = 0.20;
      break;
    case 'double':
      tr = 0.24;
      secondTab = true;
      break;
    case 'cut':
      nr = 0.34;
      break;
    case 'sleeve':
      bodyTopF = 0.5;
      tr = 0.0;
      break;
    case 'badge':
      centerTab = true;
      break;
  }
  final tabW = r.width * tr;
  final th = r.height * tabH;
  final notch = r.width * nr;
  final rr = r.width * rrF;
  final bodyTop = r.top + th * bodyTopF;
  final p = Path()
    ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTRB(r.left, bodyTop, r.right, r.bottom), Radius.circular(rr)));
  if (tr > 0) {
    final left = centerTab ? r.left + (r.width - tabW) / 2 : r.left;
    p.addRRect(RRect.fromRectAndRadius(
        Rect.fromLTRB(left, r.top, left + tabW, bodyTop + th * 0.4),
        Radius.circular(rr * 0.8)));
    if (secondTab) {
      final l2 = left + tabW + r.width * 0.05;
      p.addRRect(RRect.fromRectAndRadius(
          Rect.fromLTRB(l2, r.top + th * 0.4, l2 + tabW * 0.85, bodyTop + th * 0.2),
          Radius.circular(rr * 0.8)));
    }
  }
  if (notch <= 0) return p;
  final cut = Path()
    ..addPolygon([
      Offset(r.right - notch - 2, bodyTop - 2),
      Offset(r.right + 4, bodyTop - 2),
      Offset(r.right + 4, bodyTop + notch + 2),
    ], true);
  return Path.combine(PathOperation.difference, p, cut);
}

Path _frontPanel(Rect r, String shape) {
  switch (shape) {
    case 'rounded':
      return Path()
        ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.22)));
    case 'sharp':
      return Path()
        ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.015)));
    case 'tall':
      return Path()
        ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.04)));
    case 'wide':
      return Path()
        ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.03)));
    case 'sleeve':
      return Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTRB(r.left, r.top + r.height * 0.14, r.right, r.bottom),
            Radius.circular(r.width * 0.05)));
    case 'badge':
      return Path()
        ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.06)))
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(r.left + r.width * 0.36, r.top - r.height * 0.07,
                r.width * 0.28, r.height * 0.2),
            Radius.circular(r.width * 0.03)));
    case 'cut':
      final p = Path()
        ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.06)));
      final c = Path()
        ..addPolygon([
          Offset(r.right - r.width * 0.24, r.top - 2),
          Offset(r.right + 4, r.top - 2),
          Offset(r.right + 4, r.top + r.width * 0.24),
        ], true);
      return Path.combine(PathOperation.difference, p, c);
    default:
      return Path()
        ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.06)));
  }
}

/// الواجهة الأمامية بعرض الجسم نفسه: أي زيادة على الجانبين كانت تطلع كشريط
/// غامق على يمين ويسار الواجهة، وظله يطلع كمستطيل مش ظل ناعم.
Rect _frontRect(Rect folder) => Rect.fromLTRB(
      folder.left,
      folder.top + folder.height * 0.38,
      folder.right,
      folder.bottom,
    );

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// يرسم أسلوب الفولدر: جسم خلفي + واجهة أمامية بطبقة لون أفتح + حافة + طية.
void paintFolderStyle(Canvas c, Size size, FolderStyle s) {
  final box = Offset.zero & size;
  final folder = box.deflate(size.width * 0.02);
  final back = _backPanel(folder, s.shape);
  final body = Color(s.body);
  final tab = Color(s.tab);
  final edge = Color(s.edge);

  // الجسم الخلفي: تدرّج من الحافة الغامقة إلى الجسم
  final backGrad = ui.Gradient.linear(
    Offset(folder.left, folder.top),
    Offset(folder.right, folder.bottom),
    <Color>[_mix(body, edge, 0.35), body],
  );
  c.drawPath(back, Paint()..shader = backGrad);

  // الواجهة الأمامية: أفتح، وهي التي يحملها الوجه
  final front = _frontPanel(_frontRect(folder), s.shape);
  final frontGrad = ui.Gradient.linear(
    Offset(folder.left, folder.top + folder.height * 0.38),
    Offset(folder.left, folder.bottom),
    <Color>[tab, body],
  );
  c.drawPath(front, Paint()..shader = frontGrad);

  // حافة رفيعة حول السيلويت
  c.drawPath(
    back,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.006
      ..color = edge,
  );
  // خط فاصل بين اللسان والجسم: مقصوص على السيلويت، وإلا طلع طرفه برة الشكل
  // عند القصّة في الركن
  c.save();
  c.clipPath(back);
  c.drawLine(
    Offset(folder.left, folder.top + folder.height * 0.16),
    Offset(folder.right, folder.top + folder.height * 0.16),
    Paint()
      ..color = _mix(edge, body, 0.35)
      ..strokeWidth = size.width * 0.004,
  );
  c.restore();
  // الطية الذهبية في الركن الأيمن العلوي
  final notch = folder.width * 0.16;
  final th = folder.height * 0.16;
  final foldY = folder.top + th * 0.9;
  final fold = Path()
    ..addPolygon([
      Offset(folder.right - notch, foldY),
      Offset(folder.right, foldY + notch),
      Offset(folder.right - notch, foldY + notch),
    ], true);
  // الطية تتنقص مع السيلويت، فما تطلعش برة الشكل المقصوص
  c.save();
  c.clipPath(back);
  c.drawPath(fold, Paint()..color = _mix(tab, const Color(0xFFFFFFFF), 0.25));
  c.restore();
}

/// قالب مبني من أسلوب: الصورة + الوجه المقاس من الألفا.
Future<BuiltTemplate?> buildStyleTemplate(FolderStyle s) async {
  const w = 880.0, h = 620.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  paintFolderStyle(c, const Size(w, h), s);
  final img = await rec.endRecording().toImage(w.round(), h.round());
  final t = await measureBuiltTemplate(img);
  if (t == null) return null;
  // الوجه نافذة داخل الواجهة الأمامية، بإطار من نفس الأسلوب حولها — كما في
  // الماكيت. القياس من الألفا يعطي الجسم كله، فالنافذة تُحسب من هندسة الأسلوب.
  final box = t.shape.box;
  final folder = Rect.fromLTWH(box.left, box.top, w, h).deflate(w * 0.02);
  final face = Rect.fromLTRB(
    folder.left + folder.width * 0.10,
    folder.top + folder.height * 0.47,
    folder.right - folder.width * 0.10,
    folder.bottom - folder.height * 0.10,
  );
  return BuiltTemplate(
    image: t.image,
    shape: FolderShape(
      box: box,
      face: face,
      tab: Rect.fromLTRB(box.left, box.top, box.right, face.top),
      canvas: kCanvas,
    ),
    custom: false,
    styleId: s.id,
  );
}
