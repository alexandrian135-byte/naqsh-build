import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'naqsh_theme.dart';
import 'styles.dart';
import 'templates.dart';

/// بلاطة صلبة بظل عميق. ليست بطاقة وليست شريطًا شفافًا.
class NTile extends StatefulWidget {
  const NTile({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.padding = const EdgeInsets.all(NS.md),
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final bool enabled;
  final EdgeInsets padding;

  @override
  State<NTile> createState() => _NTileState();
}

class _NTileState extends State<NTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => setState(() => _down = true) : null,
      onTapCancel: active ? () => setState(() => _down = false) : null,
      onTapUp: active ? (_) => setState(() => _down = false) : null,
      onTap: active ? widget.onTap : null,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: NM.quick,
        curve: NM.curve,
        child: Container(
          padding: widget.padding,
          decoration: BoxDecoration(
            color: widget.selected ? NC.tileHi : NC.tile,
            borderRadius: BorderRadius.circular(NR.tile),
            border: Border.all(color: widget.selected ? NC.gold : NC.panel, width: widget.selected ? 2 : 1),
            boxShadow: NShadow.tile,
          ),
          child: Opacity(opacity: widget.enabled ? 1 : 0.55, child: widget.child),
        ),
      ),
    );
  }
}

/// زر ذهبي صلب.
class NButton extends StatelessWidget {
  const NButton({super.key, required this.label, required this.onTap, this.icon, this.dim = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: NS.lg, vertical: 14),
        decoration: BoxDecoration(
          color: !on ? NC.tileHi : (dim ? NC.tileHi : NC.gold),
          borderRadius: BorderRadius.circular(NR.button),
          border: Border.all(color: on && !dim ? NC.goldDeep : NC.tile, width: 2),
          boxShadow: NShadow.tile,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22, color: on && !dim ? NC.goldInk : NC.textDim),
              const SizedBox(width: NS.sm),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: ntext(NT.button, color: on && !dim ? NC.goldInk : (on ? NC.text : NC.textDim), w: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// دخول متدرّج: يظهر ويصعد قليلًا. رخيص: شفافية وإزاحة فقط.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = NM.stagger.inMilliseconds * index;
    final total = NM.item.inMilliseconds + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: NM.curve),
      builder: (context, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 24), child: c),
      ),
      child: child,
    );
  }
}

Route<T> nRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: NM.page,
      reverseTransitionDuration: NM.page,
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(parent: a, curve: NM.curve, reverseCurve: NM.curveIn);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, NM.slide), end: Offset.zero).animate(c),
            child: child,
          ),
        );
      },
    );

/// رأس الشاشة: رجوع + عنوان محفور.
class NHeader extends StatelessWidget {
  const NHeader({super.key, required this.title, this.back = true});
  final String title;
  final bool back;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(NS.page, NS.sm, NS.page, NS.sm),
      child: Row(
        children: [
          if (back)
            GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: NC.tile,
                  borderRadius: BorderRadius.circular(NR.chip),
                  boxShadow: NShadow.tile,
                ),
                child: const Icon(Icons.arrow_forward_rounded, color: NC.gold, size: 26),
              ),
            ),
          const SizedBox(width: NS.md),
          Expanded(child: Text(title, style: ntext(NT.title, engraved: true, w: FontWeight.w800))),
        ],
      ),
    );
  }
}

/// نص حالة بأيقونة، بلون يعني شيئًا.
class StatusLine extends StatelessWidget {
  const StatusLine({super.key, required this.text, this.color = NC.textDim, this.icon = Icons.info_outline_rounded});
  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: NS.sm),
          Expanded(child: Text(text, style: ntext(NT.small, color: color, w: FontWeight.w500))),
        ],
      );
}

class ChipTile extends StatelessWidget {
  const ChipTile({super.key, required this.label, required this.selected, required this.onTap, this.enabled = true});
  final String label;
  final bool selected, enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => NTile(
        selected: selected,
        enabled: enabled,
        onTap: enabled ? onTap : null,
        padding: const EdgeInsets.symmetric(horizontal: NS.md, vertical: 11),
        child: Text(label, style: ntext(NT.small, color: selected ? NC.gold : NC.text, w: FontWeight.w700)),
      );
}

/// رسم قالب المجلد مصغرًا.
class FolderThumb extends StatelessWidget {
  const FolderThumb({super.key, required this.spec, this.size = 64});
  final FolderSpec spec;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size * 0.8), painter: _ThumbPainter(spec));
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.spec);
  final FolderSpec spec;
  @override
  void paint(Canvas canvas, Size size) {
    final p = silhouette(spec);
    final b = p.getBounds();
    final k = (size.width / b.width) < (size.height / b.height) ? size.width / b.width : size.height / b.height;
    canvas.translate((size.width - b.width * k) / 2, (size.height - b.height * k) / 2);
    canvas.scale(k);
    canvas.drawPath(p.shift(const Offset(0, 14)), Paint()..color = NC.shadowDeep);
    canvas.drawPath(
      p,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, 0), Offset(0, b.height), const [NC.gold, NC.goldDeep]),
    );
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.spec != spec;
}

class Checker extends CustomPainter {
  const Checker();
  @override
  void paint(Canvas canvas, Size size) {
    const s = 16.0;
    final a = Paint()..color = NC.checkerA;
    final b = Paint()..color = NC.checkerB;
    for (var y = 0.0; y < size.height; y += s) {
      for (var x = 0.0; x < size.width; x += s) {
        final even = ((x / s).floor() + (y / s).floor()).isEven;
        canvas.drawRect(Rect.fromLTWH(x, y, s, s), even ? a : b);
      }
    }
  }

  @override
  bool shouldRepaint(Checker old) => false;
}

/// طبقة انتظار: تمويه خفيف خلف المحتوى.
class BusyOverlay extends StatelessWidget {
  const BusyOverlay({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: ClipRect(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: ColoredBox(
              color: const Color(0x990B0906),
              child: Center(
                child: NTile(
                  padding: const EdgeInsets.all(NS.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 34,
                        height: 34,
                        child: CircularProgressIndicator(strokeWidth: 4, color: NC.gold),
                      ),
                      const SizedBox(height: NS.md),
                      Text(label, style: ntext(NT.body, w: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}


/// مصغّر أسلوب فولدر من التسعة: نفس الرسم الذي يبني القالب.
class StyleThumb extends StatelessWidget {
  const StyleThumb({super.key, required this.style, this.size = 64});
  final FolderStyle style;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(size, size * 0.8),
        painter: _StyleThumbPainter(style),
      );
}

class _StyleThumbPainter extends CustomPainter {
  _StyleThumbPainter(this.style);
  final FolderStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 800.0, h = 560.0;
    final k = size.width / w < size.height / h ? size.width / w : size.height / h;
    canvas.save();
    canvas.translate((size.width - w * k) / 2, (size.height - h * k) / 2);
    canvas.scale(k);
    paintFolderStyle(canvas, const Size(w, h), style);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StyleThumbPainter old) => old.style.id != style.id;
}
