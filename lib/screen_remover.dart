import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'native.dart';
import 'naqsh_theme.dart';
import 'screen_editor.dart';
import 'screens_home.dart' show ModelBanner;
import 'session.dart';
import 'widgets.dart';

class RemoverScreen extends StatefulWidget {
  const RemoverScreen({super.key, required this.session});
  final EditorSession session;
  @override
  State<RemoverScreen> createState() => _RemoverScreenState();
}

class _RemoverScreenState extends State<RemoverScreen> {
  ui.Image? _img;
  SegOutcome? _out;
  bool _busy = false;
  String? _note;
  bool _noteOk = false;

  Future<void> _pick() async {
    final p = await Native.pickImages();
    if (p.isEmpty) return;
    setState(() {
      _busy = true;
      _note = null;
      _out = null;
    });
    try {
      final img = await decodeLimited(p.first);
      final o = await segmentImage(img);
      setState(() {
        _img = img;
        _out = o;
        _busy = false;
      });
    } catch (_) {
      setState(() {
        _busy = false;
        _note = S.posterBad;
        _noteOk = false;
      });
    }
  }

  Future<void> _save() async {
    final cut = _out?.cut;
    if (cut == null) return;
    final d = await cut.image.toByteData(format: ui.ImageByteFormat.png);
    final where = d == null ? null : await Native.saveFile('naqsh_cutout_${stamp()}.png', d.buffer.asUint8List(), 'image/png');
    setState(() {
      _noteOk = where != null;
      _note = where != null ? '${S.exportDone}Download/Naqsh' : S.exportFail;
    });
  }

  void _use() {
    final s = widget.session;
    final cut = _out?.cut;
    if (cut == null || _img == null) return;
    s.poster = _img;
    s.cut = cut;
    s.seg = SegState.ok;
    s.segEngine = _out?.engine;
    s.scale = 1;
    s.dx = 0;
    s.dy = 0;
    s.touch();
    Navigator.of(context).push(nRoute(EditorScreen(session: s)));
  }

  @override
  Widget build(BuildContext context) {
    final cut = _out?.cut;
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            const NHeader(title: S.rmTitle),
            Expanded(
              child: ListView(padding: const EdgeInsets.all(NS.page), children: [
                StatusLine(text: S.rmHelp),
                const SizedBox(height: NS.md),
                const ModelBanner(),
                const SizedBox(height: NS.md),
                NButton(label: S.pickPoster, icon: Icons.photo_library_outlined, onTap: _busy ? null : _pick),
                const SizedBox(height: NS.md),
                if (_out != null)
                  StatusLine(
                    text: segMessage(_out!.state, engine: _out!.engine),
                    color: _out!.state == SegState.ok ? NC.good : NC.warn,
                    icon: _out!.state == SegState.ok ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded,
                  ),
                if (cut != null) ...[
                  const SizedBox(height: NS.md),
                  AspectRatio(
                    aspectRatio: cut.image.width / cut.image.height,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(NR.preview),
                      child: CustomPaint(painter: _CutPainter(cut.image)),
                    ),
                  ),
                  const SizedBox(height: NS.md),
                  NButton(label: S.rmSave, icon: Icons.save_alt_rounded, onTap: _save),
                  const SizedBox(height: NS.sm),
                  NButton(label: S.rmUse, dim: true, icon: Icons.folder_special_outlined, onTap: _use),
                ] else if (_out != null) ...[
                  const SizedBox(height: NS.sm),
                  StatusLine(text: S.rmNone, color: NC.textDim),
                ],
                if (_note != null) ...[
                  const SizedBox(height: NS.sm),
                  StatusLine(
                    text: _note!,
                    color: _noteOk ? NC.good : NC.bad,
                    icon: _noteOk ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
                  ),
                ],
              ]),
            ),
          ]),
          if (_busy) const BusyOverlay(label: S.segRunning),
        ]),
      ),
    );
  }
}

class _CutPainter extends CustomPainter {
  _CutPainter(this.img);
  final ui.Image img;
  @override
  void paint(Canvas canvas, Size size) {
    const Checker().paint(canvas, size);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_CutPainter old) => old.img != img;
}
