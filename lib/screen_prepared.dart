import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:poster_kit/poster_kit.dart';

import 'native.dart';
import 'naqsh_theme.dart';
import 'screen_editor.dart';
import 'session.dart';
import 'widgets.dart';

/// الطبقات الجاهزة: ثلاث طبقات من إعداد المستخدم نفسه، بلا أي قص تلقائي.
/// (1) الخلفية، (2) الموضوع PNG بألفا حقيقية، (3) قالب الفولدر — اختياري.
class PreparedScreen extends StatefulWidget {
  const PreparedScreen({super.key, required this.session});
  final EditorSession session;

  @override
  State<PreparedScreen> createState() => _PreparedScreenState();
}

class _PreparedScreenState extends State<PreparedScreen> {
  ui.Image? _bg;
  ui.Image? _subject;
  bool _busy = false;
  String? _note;

  EditorSession get s => widget.session;

  Future<ui.Image?> _pickImage() async {
    final paths = await Native.pickImages();
    if (paths.isEmpty) return null;
    try {
      final bytes = await File(paths.first).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickBg() async {
    final img = await _pickImage();
    if (img == null) return;
    setState(() {
      _bg?.dispose();
      _bg = img;
    });
  }

  Future<void> _pickSubject() async {
    final img = await _pickImage();
    if (img == null) return;
    setState(() {
      _subject?.dispose();
      _subject = img;
    });
  }

  Future<void> _pickTemplate() async {
    final paths = await Native.pickImages();
    if (paths.isEmpty) return;
    final ok = await s.importTemplate(paths.first);
    setState(() => _note = ok ? null : S.templateBad);
  }

  /// يركّب الخلفية والموضوع في صورة واحدة، ويصنع قناعًا من ألفا الموضوع.
  Future<void> _open() async {
    final bg = _bg, subject = _subject;
    if (bg == null || subject == null) {
      setState(() => _note = 'اختر الخلفية والموضوع أولًا.');
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    final w = bg.width, h = bg.height;

    // الموضع: الموضوع بعرض حتى 80%، وارتفاع حتى 85%، في المنتصف أسفل الصورة.
    final k = [w * 0.8 / subject.width, h * 0.85 / subject.height].reduce((a, b) => a < b ? a : b);
    final sw = subject.width * k, sh = subject.height * k;
    final dst = Rect.fromLTWH((w - sw) / 2, h * 0.98 - sh, sw, sh);

    // 1) الصورة المركّبة: الخلفية ثم الموضوع فوقها.
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.drawImage(bg, Offset.zero, Paint());
    c.drawImageRect(
      subject,
      Rect.fromLTWH(0, 0, subject.width.toDouble(), subject.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
    final pic = rec.endRecording();
    final poster = await pic.toImage(w, h);
    pic.dispose();

    // 2) القناع: ألفا الموضوع وحده، في مقاس الصورة.
    final rec2 = ui.PictureRecorder();
    final c2 = Canvas(rec2);
    c2.drawImageRect(
      subject,
      Rect.fromLTWH(0, 0, subject.width.toDouble(), subject.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
    final pic2 = rec2.endRecording();
    final maskImg = await pic2.toImage(w, h);
    pic2.dispose();
    final bytes = (await maskImg.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    maskImg.dispose();
    final alpha = List<int>.generate(w * h, (i) => bytes[i * 4 + 3]);
    var any = false;
    for (final a in alpha) {
      if (a > 8) {
        any = true;
        break;
      }
    }
    if (!any) {
      poster.dispose();
      setState(() {
        _busy = false;
        _note = 'الموضوع بلا شفافية: اختر PNG بخلفية شفافة.';
      });
      return;
    }

    final data = cutoutFromMask(alpha: alpha, width: w, height: h);
    final cutImg = await cutoutImageFrom(poster: poster, cutout: data);
    final mImg = await maskImage(data);
    final cut = EngineCutout(data: data, image: cutImg, mask: mImg);

    s.poster = poster;
    s.cut = cut;
    s.mask?.dispose();
    s.mask = MaskEditorController(
      width: data.width,
      height: data.height,
      baseAlpha: Uint8List.fromList(data.alpha),
    );
    s.seg = SegState.ok;
    s.segEngine = 'prepared';
    s.modeKey = 'cut';
    s.scale = 1;
    s.dx = 0;
    s.dy = 0;
    s.rotation = 0;
    s.touch();
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.of(context).push(nRoute(EditorScreen(session: s)));
  }

  Widget _layerTile({
    required String title,
    required String sub,
    required ui.Image? img,
    required VoidCallback onTap,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: NS.md),
        child: NTile(
          onTap: onTap,
          child: Row(
            children: <Widget>[
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: NC.ink,
                  borderRadius: BorderRadius.circular(NR.chip),
                  border: Border.all(color: NC.goldEdge.withValues(alpha: 0.4)),
                ),
                clipBehavior: Clip.antiAlias,
                child: img == null
                    ? const Icon(Icons.add_photo_alternate_outlined, color: NC.gold)
                    : RawImage(image: img, fit: BoxFit.cover),
              ),
              const SizedBox(width: NS.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: ntext(NT.title, w: FontWeight.w800, engraved: true)),
                    const SizedBox(height: 2),
                    Text(sub, style: ntext(NT.small, color: NC.textDim)),
                  ],
                ),
              ),
              Icon(img == null ? Icons.chevron_left_rounded : Icons.check_circle_rounded,
                  color: img == null ? NC.gold : NC.good, size: 26),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            ListView(
              padding: const EdgeInsets.all(NS.page),
              children: <Widget>[
                const NHeader(title: 'الطبقات الجاهزة'),
                const SizedBox(height: NS.sm),
                Text(
                  'ثلاث طبقات جاهزة من إعدادك: الخلفية، والموضوع بخلفية شفافة، وقالب الفولدر. '
                  'لا قص تلقائي ولا تخمين: اللي تعطيه هو اللي يظهر.',
                  style: ntext(NT.small, color: NC.textDim),
                ),
                const SizedBox(height: NS.lg),
                _layerTile(
                  title: '1. الخلفية',
                  sub: 'الصورة اللي تملأ الفولدر',
                  img: _bg,
                  onTap: _pickBg,
                ),
                _layerTile(
                  title: '2. الموضوع',
                  sub: 'PNG بخلفية شفافة، يطلع بارزًا فوق الفولدر',
                  img: _subject,
                  onTap: _pickSubject,
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: NS.md),
                  child: NTile(
                    onTap: _pickTemplate,
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: NC.ink,
                            borderRadius: BorderRadius.circular(NR.chip),
                            border: Border.all(color: NC.goldEdge.withValues(alpha: 0.4)),
                          ),
                          child: const Icon(Icons.folder_outlined, color: NC.gold),
                        ),
                        const SizedBox(width: NS.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('3. قالب الفولدر', style: ntext(NT.title, w: FontWeight.w800, engraved: true)),
                              const SizedBox(height: 2),
                              Text('اختياري: بدون قالبك يُستخدم «ذهبي»',
                                  style: ntext(NT.small, color: NC.textDim)),
                            ],
                          ),
                        ),
                        Icon(s.useCustom ? Icons.check_circle_rounded : Icons.chevron_left_rounded,
                            color: s.useCustom ? NC.good : NC.gold, size: 26),
                      ],
                    ),
                  ),
                ),
                if (_note != null) StatusLine(text: _note!, color: NC.bad, icon: Icons.error_outline_rounded),
                const SizedBox(height: NS.sm),
                NButton(label: 'افتح المحرّر', onTap: _busy ? null : _open),
              ],
            ),
            if (_busy) const BusyOverlay(label: 'بيركّب الطبقات...'),
          ],
        ),
      ),
    );
  }
}
