import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:poster_kit/poster_kit.dart';

import 'engines.dart';
import 'ico.dart';
import 'native.dart';
import 'naqsh_theme.dart';
import 'screen_presets.dart';
import 'session.dart';
import 'styles.dart';
import 'templates.dart';
import 'widgets.dart';

enum ETab { image, mode, shape, canvas, brush, tools, film, export }

const _tabNames = <ETab, String>{
  ETab.image: S.tabImage,
  ETab.mode: S.tabMode,
  ETab.shape: S.tabShape,
  ETab.canvas: 'حرّك وكبّر',
  ETab.brush: 'الفرشاة',
  ETab.tools: 'أدوات',
  ETab.film: 'شعار الفيلم',
  ETab.export: S.tabExport,
};

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.session});
  final EditorSession session;
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  ETab _tab = ETab.image;
  bool _openAfter = true;
  bool _copy1024 = false;
  bool _exporting = false;
  String? _exportNote;
  bool _exportOk = false;

  // canvas gesture state
  double _gStartScale = 1, _gStartRot = 0, _gStartDx = 0, _gStartDy = 0;

  final _creditCtl = TextEditingController();

  EditorSession get s => widget.session;

  @override
  void initState() {
    super.initState();
    _creditCtl.text = s.credit.text;
  }

  @override
  void dispose() {
    _creditCtl.dispose();
    super.dispose();
  }

  Future<void> _pickPoster() async {
    final paths = await Native.pickImages();
    if (paths.isEmpty) return;
    await s.loadPoster(paths.first);
  }

  Future<void> _pickTemplate() async {
    final paths = await Native.pickImages();
    if (paths.isEmpty) return;
    final ok = await s.importTemplate(paths.first);
    s.message = ok ? null : S.templateBad;
    s.touch();
  }

  Future<void> _pickLogo() async {
    final paths = await Native.pickImages();
    if (paths.isEmpty) return;
    try {
      final bytes = await File(paths.first).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final img = (await codec.getNextFrame()).image;
      s.setLogo(s.logo.copyWith(enabled: true, image: img));
    } catch (_) {
      s.message = S.logoBad;
      s.touch();
    }
  }

  Future<void> _exportAll() async {
    final doc = s.document;
    if (doc == null) {
      setState(() {
        _exportNote = S.exportNeedsPoster;
        _exportOk = false;
      });
      return;
    }
    setState(() {
      _exporting = true;
      _exportNote = null;
    });
    final base = 'folder';
    String? where;
    where = await Native.saveFile('${base}_1024.png', await renderPng(doc, s.cut?.image, 1024), 'image/png');
    if (where != null) {
      where = await Native.saveFile('${base}_512.png', await renderPng(doc, s.cut?.image, 512), 'image/png');
    }
    if (where != null) {
      where = await Native.saveFile('${base}_256.png', await renderPng(doc, s.cut?.image, 256), 'image/png');
    }
    if (where != null) {
      where = await Native.saveFile('${base}_front.png', await renderFront(doc, s.cut?.image), 'image/png');
    }
    if (where != null) {
      final map = <int, Uint8List>{};
      for (final sz in icoSizes) {
        map[sz] = await renderPng(doc, s.cut?.image, sz);
      }
      where = await Native.saveFile('${base}.ico', buildIco(map), 'image/x-icon');
    }
    if (!mounted) return;
    if (where != null && _copy1024) {
      await Native.copyImage('${base}_1024.png');
    }
    if (where != null && _openAfter) {
      await Native.openFolder();
    }
    setState(() {
      _exporting = false;
      _exportOk = where != null;
      _exportNote = where != null ? S.exportDone : S.exportFail;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[NC.maroonTop, NC.maroonBottom],
          ),
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: s,
            builder: (context, _) {
              final doc = s.document;
              return Stack(
                children: <Widget>[
                  Column(
                    children: <Widget>[
                      _header(),
                      if (_tab != ETab.brush && _tab != ETab.canvas) _previewCard(doc),
                      const SizedBox(height: NS.sm),
                      _tabs(),
                      const SizedBox(height: NS.sm),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: NM.dur(NM.panelSwitch),
                          switchInCurve: NM.curve,
                          child: KeyedSubtree(key: ValueKey(_tab), child: _panel(doc)),
                        ),
                      ),
                      if (_tab != ETab.export) _cta(),
                    ],
                  ),
                  if (s.busy) const BusyOverlay(label: S.segRunning),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(NS.page, NS.sm, NS.page, 2),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: NC.panelSolid,
                borderRadius: BorderRadius.circular(NR.chip),
                boxShadow: NShadow.tile,
              ),
              child: IconButton(
                icon: const Icon(Icons.arrow_forward_rounded, color: NC.gold, size: 22),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(width: NS.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(_tabNames[_tab]!, style: ntext(NT.title, w: FontWeight.w800, engraved: true)),
                  Text(S.appNameLatin.toLowerCase() + '.png', style: ntext(NT.tiny, color: NC.textDim)),
                ],
              ),
            ),
            const SizedBox(width: NS.sm),
            const _Lockup(),
          ],
        ),
      );

  Widget _previewCard(PosterDocument? doc) {
    final h = MediaQuery.of(context).size.height * 0.33;
    return SizedBox(
      height: h,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: NS.page),
        child: Container(
          decoration: BoxDecoration(
            color: NC.panelSolid,
            borderRadius: BorderRadius.circular(NR.preview),
            border: Border.all(color: NC.goldEdge.withValues(alpha: 0.25), width: 1),
            boxShadow: NShadow.lifted,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: doc == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(NS.lg),
                          child: Text(S.posterNone,
                              textAlign: TextAlign.center,
                              style: ntext(NT.body, color: NC.textDim)),
                        ),
                      )
                    : AnimatedSwitcher(
                        duration: NM.dur(NM.item),
                        switchInCurve: NM.curve,
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.96, end: 1).animate(a),
                            child: child,
                          ),
                        ),
                        child: RepaintBoundary(
                          key: ValueKey<String>('${s.modeKey}-${s.style.id}-${s.useCustom}'),
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: PosterPainter(
                              doc: doc,
                              plan: buildPlan(doc),
                              cutoutImage: s.cut?.image,
                              maskImage: s.maskImage,
                            ),
                          ),
                        ),
                      ),
              ),
              Positioned(
                right: NS.md,
                bottom: NS.md,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: NS.sm, vertical: 4),
                  decoration: BoxDecoration(
                    color: NC.ink.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(NR.chip),
                    border: Border.all(color: NC.goldEdge.withValues(alpha: 0.4)),
                  ),
                  child: Text('1024 × 1024', style: ntext(NT.tiny, color: NC.gold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabs() => SizedBox(
        height: 50,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: NS.page),
          children: <Widget>[
            for (final t in ETab.values)
              Padding(
                padding: const EdgeInsets.only(left: NS.sm),
                child: ChipTile(
                  label: _tabNames[t]!,
                  selected: _tab == t,
                  onTap: () => setState(() => _tab = t),
                ),
              ),
          ],
        ),
      );

  Widget _cta() => Padding(
        padding: const EdgeInsets.fromLTRB(NS.page, NS.sm, NS.page, NS.md),
        child: NButton(
          label: _tab == ETab.export ? S.exportFive : S.exportIcon,
          onTap: _tab == ETab.export
              ? (_exporting ? null : _exportAll)
              : () => setState(() => _tab = ETab.export),
        ),
      );

  Widget _panel(PosterDocument? doc) {
    switch (_tab) {
      case ETab.image:
        return _imagePanel();
      case ETab.mode:
        return _modePanel(doc);
      case ETab.shape:
        return _shapePanel();
      case ETab.canvas:
        return _canvasPanel(doc);
      case ETab.brush:
        return _brushPanel(doc);
      case ETab.tools:
        return _toolsPanel();
      case ETab.film:
        return _filmPanel();
      case ETab.export:
        return _exportPanel();
    }
  }

  Color _segColor(SegState st) {
    switch (st) {
      case SegState.ok:
        return NC.good;
      case SegState.idle:
      case SegState.running:
        return NC.textDim;
      default:
        return NC.warn;
    }
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: NS.sm),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(t, textAlign: TextAlign.right, style: ntext(NT.title, w: FontWeight.w800, engraved: true))),
            Container(width: 42, height: 3, decoration: BoxDecoration(color: NC.gold, borderRadius: BorderRadius.circular(2))),
          ],
        ),
      );

  // ---------------- image ----------------
  Widget _imagePanel() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(NS.page, 0, NS.page, NS.xl),
      children: <Widget>[
        NButton(
          label: s.poster == null ? S.pickPoster : S.changePoster,
          icon: Icons.photo_library_outlined,
          onTap: s.busy ? null : _pickPoster,
        ),
        const SizedBox(height: NS.sm),
        StatusLine(
          text: segMessage(s.seg, engine: s.segEngine),
          color: _segColor(s.seg),
          icon: s.seg == SegState.ok ? Icons.check_circle_outline_rounded : Icons.info_outline_rounded,
        ),
        if (s.message != null) ...<Widget>[
          const SizedBox(height: NS.xs),
          StatusLine(text: s.message!, color: NC.bad, icon: Icons.error_outline_rounded),
        ],
        const SizedBox(height: NS.lg),
        _sectionTitle(S.templateTitle),
        Wrap(
          spacing: NS.sm,
          runSpacing: NS.sm,
          children: <Widget>[
            SizedBox(
              width: 110,
              child: NTile(
                selected: s.useCustom,
                onTap: _pickTemplate,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: NS.sm),
                child: Column(
                  children: <Widget>[
                    const Icon(Icons.upload_file_rounded, color: NC.gold, size: 34),
                    const SizedBox(height: 4),
                    Text(S.templateCustom, style: ntext(NT.tiny, w: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: NS.md),
        Text(S.templateHelp, style: ntext(NT.small, color: NC.textDim)),
      ],
    );
  }

  // ---------------- mode ----------------
  Widget _modePanel(PosterDocument? doc) {
    final cut = s.cut;
    final pieces = cut == null ? 0 : countShapes(alpha: cut.data.alpha, width: cut.data.width, height: cut.data.height);
    final pct = cut == null ? 0 : (cut.data.foregroundFraction * 100).round();
    return ListView(
      padding: const EdgeInsets.fromLTRB(NS.page, 0, NS.page, NS.xl),
      children: <Widget>[
        _sectionTitle(S.tabMode),
        Row(
          children: <Widget>[
            Expanded(child: _modeCard('auto', S.modeAuto, Icons.auto_awesome_rounded, null)),
            const SizedBox(width: NS.sm),
            Expanded(child: _modeCard('mask', S.modeMask, Icons.crop_square_rounded, PopoutMode.mask)),
            const SizedBox(width: NS.sm),
            Expanded(child: _modeCard('popout', 'بارز', Icons.open_in_full_rounded, PopoutMode.popoutFeather)),
          ],
        ),
        const SizedBox(height: NS.md),
        Container(
          padding: const EdgeInsets.all(NS.md),
          decoration: BoxDecoration(
            color: NC.panelSolid,
            borderRadius: BorderRadius.circular(NR.tile),
            border: Border.all(color: NC.goldEdge.withValues(alpha: 0.2)),
            boxShadow: NShadow.tile,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (final line in modeExplanation(override: s.override, cut: cut, doc: doc))
                Padding(
                  padding: const EdgeInsets.only(bottom: NS.xs),
                  child: Text(line, textAlign: TextAlign.right, style: ntext(NT.small, color: NC.text)),
                ),
              if (cut != null) ...<Widget>[
                const Divider(color: NC.goldEdge, height: NS.lg),
                _statRow('$pieces', 'قطع مقطوعة من البوستر'),
                const SizedBox(height: NS.xs),
                _statRow('$pct%', 'من الصورة فيها وشوش'),
              ],
            ],
          ),
        ),
        const SizedBox(height: NS.lg),
        _sectionTitle('محرّك القص'),
        for (final e in CutEngines.all) _engineRow(e),
        if (s.segEngine != null) ...<Widget>[
          const SizedBox(height: NS.sm),
          StatusLine(text: '${S.engineRan}${CutEngines.nameOf(s.segEngine)}', color: NC.good, icon: Icons.check_circle_outline_rounded),
        ],
      ],
    );
  }

  Widget _modeCard(String key, String label, IconData icon, PopoutMode? mode) {
    final selected = mode == null ? s.modeKey == null : s.override == mode && s.modeKey != null;
    return NTile(
      selected: selected,
      onTap: s.busy
          ? null
          : () {
              s.modeKey = mode == null ? null : modeKeyOf(mode);
              s.touch();
            },
      padding: const EdgeInsets.symmetric(vertical: NS.md, horizontal: 6),
      child: Column(
        children: <Widget>[
          Icon(icon, color: selected ? NC.gold : NC.textDim, size: 30),
          const SizedBox(height: NS.xs),
          Text(label, style: ntext(NT.small, w: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _statRow(String value, String label) => Row(
        children: <Widget>[
          Text(value, style: ntext(NT.title, w: FontWeight.w800, color: NC.gold)),
          const Spacer(),
          Text(label, style: ntext(NT.small, color: NC.textDim)),
        ],
      );

  Widget _engineRow(CutEngine e) {
    final selected = s.cutEngine == e.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: NS.xs),
      child: NTile(
        selected: selected,
        enabled: !s.busy,
        onTap: () => s.resegment(e.id),
        padding: const EdgeInsets.all(NS.sm),
        child: Row(
          children: <Widget>[
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? NC.gold : NC.textDim, size: 20),
            const SizedBox(width: NS.xs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(e.name, style: ntext(NT.small, w: FontWeight.w800)),
                  Text(e.note, textAlign: TextAlign.right, style: ntext(NT.tiny, color: NC.textDim)),
                ],
              ),
            ),
            const SizedBox(width: NS.xs),
            Text(e.sizeLabel, style: ntext(NT.tiny, color: NC.gold)),
          ],
        ),
      ),
    );
  }

  // ---------------- shape ----------------
  Widget _shapePanel() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(NS.page, 0, NS.page, NS.xl),
      children: <Widget>[
        _sectionTitle('تسعة أشكال'),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          mainAxisSpacing: NS.sm,
          crossAxisSpacing: NS.sm,
          childAspectRatio: 0.92,
          children: <Widget>[
            for (final st in FolderStyles.all)
              NTile(
                selected: !s.useCustom && s.style.id == st.id,
                onTap: () => s.setStyle(st),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: NS.sm),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    StyleThumb(style: st, size: 78),
                    const SizedBox(height: 6),
                    Text(st.name, style: ntext(NT.small, w: FontWeight.w700)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: NS.md),
        Row(
          children: <Widget>[
            ChipTile(label: 'طبّق', selected: false, onTap: () {
              s.message = S.styleApplied;
              s.touch();
            }),
            const SizedBox(width: NS.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text('طبّق على كل الفولدرات العادية',
                      style: ntext(NT.small, w: FontWeight.w800), textAlign: TextAlign.right),
                  Text('اللي عدّلتها بإيدك مش هتتغير', style: ntext(NT.tiny, color: NC.textDim)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------- canvas ----------------
  Widget _canvasPanel(PosterDocument? doc) {
    return Column(
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: NS.page),
            child: Container(
              decoration: BoxDecoration(
                color: NC.panelSolid,
                borderRadius: BorderRadius.circular(NR.preview),
                border: Border.all(color: NC.goldEdge.withValues(alpha: 0.25)),
                boxShadow: NShadow.lifted,
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: doc == null
                        ? Center(child: Text(S.posterNone, style: ntext(NT.body, color: NC.textDim)))
                        : GestureDetector(
                            onScaleStart: (d) {
                              _gStartScale = s.scale;
                              _gStartRot = s.rotation;
                              _gStartDx = s.dx;
                              _gStartDy = s.dy;
                            },
                            onScaleUpdate: (d) {
                              s.scale = (_gStartScale * d.scale).clamp(0.6, 4.0);
                              s.rotation = (_gStartRot + d.rotation * 180 / 3.141592653589793) % 360;
                              s.dx = (_gStartDx + d.focalPointDelta.dx / 300).clamp(-1.0, 1.0);
                              s.dy = (_gStartDy + d.focalPointDelta.dy / 300).clamp(-1.0, 1.0);
                              s.touch();
                            },
                            child: RepaintBoundary(
                              child: CustomPaint(
                                size: Size.infinite,
                                painter: PosterPainter(
                                  doc: doc,
                                  plan: buildPlan(doc),
                                  cutoutImage: s.cut?.image,
                                  maskImage: s.maskImage,
                                ),
                              ),
                            ),
                          ),
                  ),
                  Positioned(
                    left: NS.sm,
                    bottom: NS.sm,
                    child: Row(
                      children: <Widget>[
                        _hintChip('بإصبعين للتكبير'),
                        const SizedBox(width: NS.xs),
                        _hintChip('اسحب للتحريك'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: NS.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: NS.page),
          child: Container(
            padding: const EdgeInsets.all(NS.md),
            decoration: BoxDecoration(
              color: NC.panelSolid,
              borderRadius: BorderRadius.circular(NR.tile),
              boxShadow: NShadow.tile,
            ),
            child: Column(
              children: <Widget>[
                _statRow('${(s.scale * 100).round()}%', 'التكبير'),
                const Divider(color: NC.goldEdge, height: NS.md),
                _statRow('${s.dx.toStringAsFixed(1)} , ${s.dy.toStringAsFixed(1)}', 'الإزاحة'),
                const Divider(color: NC.goldEdge, height: NS.md),
                _statRow('${s.rotation.round()}°', 'الدوران'),
              ],
            ),
          ),
        ),
        const SizedBox(height: NS.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ChipTile(label: 'صفّر', selected: false, onTap: () {
              s.scale = 1;
              s.dx = 0;
              s.dy = 0;
              s.rotation = 0;
              s.touch();
            }),
            const SizedBox(width: NS.sm),
            ChipTile(label: 'تم', selected: true, onTap: () => setState(() => _tab = ETab.mode)),
          ],
        ),
        const SizedBox(height: NS.sm),
      ],
    );
  }

  Widget _hintChip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: NS.sm, vertical: 6),
        decoration: BoxDecoration(
          color: NC.ink.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(NR.chip),
          border: Border.all(color: NC.goldEdge.withValues(alpha: 0.5)),
        ),
        child: Text(t, style: ntext(NT.tiny, color: NC.gold)),
      );

  // ---------------- brush ----------------
  Widget _brushPanel(PosterDocument? doc) {
    final mask = s.mask;
    if (mask == null || s.cut == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(NS.lg),
          child: Text(S.brushNeedsCut, textAlign: TextAlign.center, style: ntext(NT.body, color: NC.textDim)),
        ),
      );
    }
    return Column(
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: NS.page),
            child: Container(
              decoration: BoxDecoration(
                color: NC.panelSolid,
                borderRadius: BorderRadius.circular(NR.preview),
                border: Border.all(color: NC.goldEdge.withValues(alpha: 0.25)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: <Widget>[
                  const Positioned.fill(child: CustomPaint(painter: Checker())),
                  Positioned.fill(
                    child: BrushMaskEditor(
                      controller: mask,
                      layer: s.cut!.image,
                    ),
                  ),
                  Positioned(
                    right: NS.sm,
                    top: NS.sm,
                    child: _hintChip('المربعات = اللي اتمسح'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: NS.sm),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: NS.page),
          child: Container(
            padding: const EdgeInsets.all(NS.md),
            decoration: BoxDecoration(
              color: NC.panelSolid,
              borderRadius: BorderRadius.circular(NR.tile),
              boxShadow: NShadow.tile,
            ),
            child: AnimatedBuilder(
              animation: mask,
              builder: (context, _) => Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      ChipTile(label: 'امسح', selected: mask.mode == BrushMode.erase,
                          onTap: () => mask.setMode(BrushMode.erase)),
                      const SizedBox(width: NS.xs),
                      ChipTile(label: 'ابقِي', selected: mask.mode == BrushMode.restore,
                          onTap: () => mask.setMode(BrushMode.restore)),
                      const SizedBox(width: NS.xs),
                      ChipTile(label: 'تراجع', selected: false, enabled: mask.canUndo, onTap: mask.undo),
                      const SizedBox(width: NS.xs),
                      ChipTile(label: 'إعادة', selected: false, enabled: mask.canRedo, onTap: mask.redo),
                    ],
                  ),
                  const SizedBox(height: NS.sm),
                  _sliderRow('الحجم', '${mask.brushRadius.round()} px', mask.brushRadius, 6, 160,
                      (v) => mask.setBrushRadius(v)),
                  _sliderRow('النعومة', '${(mask.hardness * 100).round()}%', mask.hardness, 0, 1,
                      (v) => mask.setHardness(v)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: NS.sm),
        Text('اتحكم في الفرشاة والصورة بإصبعين للتكبير والتحريك.',
            style: ntext(NT.tiny, color: NC.textDim)),
        const SizedBox(height: NS.sm),
      ],
    );
  }

  Widget _sliderRow(String label, String value, double v, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: <Widget>[
        SizedBox(width: 54, child: Text(value, style: ntext(NT.tiny, color: NC.gold))),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              activeTrackColor: NC.gold,
              inactiveTrackColor: NC.tileHi,
              thumbColor: NC.gold,
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(value: v.clamp(min, max), min: min, max: max, onChanged: onChanged),
          ),
        ),
        SizedBox(width: 60, child: Text(label, textAlign: TextAlign.right, style: ntext(NT.small))),
      ],
    );
  }

  // ---------------- tools ----------------
  Widget _toolsPanel() {
    final f = s.folderShadow;
    final po = s.popoutShadow;
    final inn = s.innerShadow;
    final g = s.gradient;
    return ListView(
      padding: const EdgeInsets.fromLTRB(NS.page, 0, NS.page, NS.xl),
      children: <Widget>[
        _toolCard(
          title: 'ظل الفولدر',
          on: f.enabled,
          onChanged: (v) => s.folderShadow = f.copyWith(enabled: v),
          children: <Widget>[
            _sliderRow('المسافة', f.distance.round().toString(), f.distance, 0, 60,
                (v) => s.folderShadow = f.copyWith(distance: v)),
            _sliderRow('الضبابية', f.blur.round().toString(), f.blur, 0, 60,
                (v) => s.folderShadow = f.copyWith(blur: v)),
            _sliderRow('الشفافية', '${(f.opacity * 100).round()}%', f.opacity, 0, 1,
                (v) => s.folderShadow = f.copyWith(opacity: v)),
          ],
        ),
        _toolCard(
          title: 'ظل الجزء البارز',
          on: po.enabled,
          onChanged: (v) => s.popoutShadow = po.copyWith(enabled: v),
          children: <Widget>[
            _sliderRow('المسافة', po.distance.round().toString(), po.distance, 0, 60,
                (v) => s.popoutShadow = po.copyWith(distance: v)),
            _sliderRow('الضبابية', po.blur.round().toString(), po.blur, 0, 60,
                (v) => s.popoutShadow = po.copyWith(blur: v)),
            _sliderRow('الشفافية', '${(po.opacity * 100).round()}%', po.opacity, 0, 1,
                (v) => s.popoutShadow = po.copyWith(opacity: v)),
          ],
        ),
        _toolCard(
          title: 'ظل داخلي على حرف الفولدر',
          on: inn.enabled,
          onChanged: (v) => s.innerShadow = inn.copyWith(enabled: v),
          children: <Widget>[
            _sliderRow('المسافة', inn.distance.round().toString(), inn.distance, 0, 40,
                (v) => s.innerShadow = inn.copyWith(distance: v)),
            _sliderRow('الضبابية', inn.blur.round().toString(), inn.blur, 0, 50,
                (v) => s.innerShadow = inn.copyWith(blur: v)),
          ],
        ),
        _toolCard(
          title: 'تدرّج يذوّب الصورة',
          on: g.enabled,
          onChanged: (v) => s.gradient = g.copyWith(enabled: v),
          children: <Widget>[
            _sliderRow('من', '${(g.from * 100).round()}%', g.from, 0, 1,
                (v) => s.gradient = g.copyWith(from: v)),
            _sliderRow('إلى', '${(g.to * 100).round()}%', g.to, 0, 1,
                (v) => s.gradient = g.copyWith(to: v)),
            _sliderRow('الزاوية', '${g.angle.round()}°', g.angle, 0, 360,
                (v) => s.gradient = g.copyWith(angle: v)),
            _sliderRow('القوة', '${(g.strength * 100).round()}%', g.strength, 0, 1,
                (v) => s.gradient = g.copyWith(strength: v)),
          ],
        ),
        _toolCard(
          title: 'دمج الصورة وشفافيتها',
          on: true,
          onChanged: (_) {},
          children: <Widget>[
            Row(
              children: <Widget>[
                for (final c in BlendChoice.values)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: NS.xs),
                      child: ChipTile(
                        label: switch (c) {
                          BlendChoice.normal => 'عادي',
                          BlendChoice.multiply => 'ضرب',
                          BlendChoice.screen => 'شاشة',
                          BlendChoice.softLight => 'ناعم',
                        },
                        selected: s.blend.choice == c,
                        onTap: () => s.blend = s.blend.copyWith(choice: c),
                      ),
                    ),
                  ),
              ],
            ),
            _sliderRow('الشفافية', '${(s.blend.opacity * 100).round()}%', s.blend.opacity, 0, 1,
                (v) => s.blend = s.blend.copyWith(opacity: v)),
          ],
        ),
        _toolCard(
          title: 'تلاشي الحافة',
          on: s.edgeSoft > 0,
          onChanged: (v) => s.edgeSoft = v ? 0.02 : 0,
          children: <Widget>[
            _sliderRow('العرض', '${(s.edgeSoft * 100).round()}%', s.edgeSoft, 0, 0.12,
                (v) => s.edgeSoft = v),
          ],
        ),
      ],
    );
  }

  Widget _toolCard({
    required String title,
    required bool on,
    required ValueChanged<bool> onChanged,
    required List<Widget> children,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: NS.md),
        child: Container(
          padding: const EdgeInsets.all(NS.md),
          decoration: BoxDecoration(
            color: NC.panelSolid,
            borderRadius: BorderRadius.circular(NR.tile),
            border: Border.all(color: NC.goldEdge.withValues(alpha: 0.2)),
            boxShadow: NShadow.tile,
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(title, textAlign: TextAlign.right,
                        style: ntext(NT.small, w: FontWeight.w800)),
                  ),
                  Switch(value: on, activeTrackColor: NC.gold, onChanged: onChanged),
                ],
              ),
              if (on) ...children,
            ],
          ),
        ),
      );

  // ---------------- film ----------------
  Widget _filmPanel() {
    final logo = s.logo;
    final credit = s.credit;
    return ListView(
      padding: const EdgeInsets.fromLTRB(NS.page, 0, NS.page, NS.xl),
      children: <Widget>[
        _sectionTitle('شعار الفيلم'),
        Container(
          padding: const EdgeInsets.all(NS.md),
          decoration: BoxDecoration(
            color: NC.panelSolid,
            borderRadius: BorderRadius.circular(NR.tile),
            border: Border.all(color: NC.goldEdge.withValues(alpha: 0.2)),
            boxShadow: NShadow.tile,
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 92,
                    height: 60,
                    child: NTile(
                      onTap: _pickLogo,
                      padding: const EdgeInsets.all(4),
                      child: logo.image == null
                          ? Center(child: Text('اسم\nالفيلم', textAlign: TextAlign.center, style: ntext(NT.tiny, color: NC.gold)))
                          : RawImage(image: logo.image, fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(width: NS.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(logo.image == null ? 'لم يُختر شعار' : 'شعارك PNG شفاف',
                            style: ntext(NT.small, w: FontWeight.w700), textAlign: TextAlign.right),
                        Text('PNG شفاف، يُرسم كما هو', style: ntext(NT.tiny, color: NC.textDim)),
                      ],
                    ),
                  ),
                  Switch(
                    value: logo.enabled,
                    activeTrackColor: NC.gold,
                    onChanged: (v) => s.setLogo(logo.copyWith(enabled: v)),
                  ),
                ],
              ),
              const SizedBox(height: NS.sm),
              Row(
                children: <Widget>[
                  Expanded(child: ChipTile(label: 'فوق', selected: logo.position < 0.25,
                      onTap: () => s.setLogo(logo.copyWith(position: 0.0)))),
                  const SizedBox(width: NS.xs),
                  Expanded(child: ChipTile(label: 'وسط', selected: logo.position >= 0.25 && logo.position <= 0.75,
                      onTap: () => s.setLogo(logo.copyWith(position: 0.5)))),
                  const SizedBox(width: NS.xs),
                  Expanded(child: ChipTile(label: 'تحت', selected: logo.position > 0.75,
                      onTap: () => s.setLogo(logo.copyWith(position: 1.0)))),
                ],
              ),
              const SizedBox(height: NS.sm),
              _sliderRow('الحجم', '${(logo.scale * 100).round()}%', logo.scale, 0.15, 1.0,
                  (v) => s.setLogo(logo.copyWith(scale: v))),
            ],
          ),
        ),
        const SizedBox(height: NS.lg),
        _sectionTitle('سطر الاعتماد'),
        Container(
          padding: const EdgeInsets.all(NS.md),
          decoration: BoxDecoration(
            color: NC.panelSolid,
            borderRadius: BorderRadius.circular(NR.tile),
            border: Border.all(color: NC.goldEdge.withValues(alpha: 0.2)),
            boxShadow: NShadow.tile,
          ),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text('سطر الاعتماد', style: ntext(NT.small, w: FontWeight.w800), textAlign: TextAlign.right),
                  ),
                  Switch(
                    value: credit.enabled,
                    activeTrackColor: NC.gold,
                    onChanged: (v) => s.setCredit(credit.copyWith(enabled: v)),
                  ),
                ],
              ),
              TextField(
                controller: _creditCtl,
                textAlign: TextAlign.right,
                style: ntext(NT.small),
                decoration: InputDecoration(
                  hintText: 'بطولة · إخراج · تأليف',
                  hintStyle: ntext(NT.small, color: NC.textDim),
                  filled: true,
                  fillColor: NC.ink,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(NR.chip)),
                ),
                onChanged: (v) => s.setCredit(credit.copyWith(enabled: true, text: v)),
              ),
              const SizedBox(height: NS.sm),
              Row(
                children: <Widget>[
                  Expanded(child: ChipTile(label: 'كريمي', selected: credit.color == 0xFFF2E4C4,
                      onTap: () => s.setCredit(credit.copyWith(color: 0xFFF2E4C4)))),
                  const SizedBox(width: NS.xs),
                  Expanded(child: ChipTile(label: 'ذهبي', selected: credit.color == 0xFFE2B455,
                      onTap: () => s.setCredit(credit.copyWith(color: 0xFFE2B455)))),
                  const SizedBox(width: NS.xs),
                  Expanded(child: ChipTile(label: 'صغير', selected: credit.scale < 0.95,
                      onTap: () => s.setCredit(credit.copyWith(scale: 0.8)))),
                  const SizedBox(width: NS.xs),
                  Expanded(child: ChipTile(label: 'كبير', selected: credit.scale > 1.05,
                      onTap: () => s.setCredit(credit.copyWith(scale: 1.25)))),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- export ----------------
  Widget _exportPanel() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(NS.page, 0, NS.page, NS.xl),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(NS.md),
          decoration: BoxDecoration(
            color: NC.panelSolid,
            borderRadius: BorderRadius.circular(NR.tile),
            border: Border.all(color: NC.goldEdge.withValues(alpha: 0.2)),
            boxShadow: NShadow.tile,
          ),
          child: Row(
            children: <Widget>[
              ChipTile(label: 'تغيير', selected: false, onTap: () {}),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text('جهازك', style: ntext(NT.body, w: FontWeight.w800)),
                  Text('Download/Naqsh', style: ntext(NT.tiny, color: NC.textDim)),
                ],
              ),
              const SizedBox(width: NS.sm),
              const Icon(Icons.download_rounded, color: NC.gold),
            ],
          ),
        ),
        const SizedBox(height: NS.lg),
        _sectionTitle('الملفات في التصدير ده'),
        for (final f in <List<String>>[
          <String>['folder_1024.png', 'PNG · 1024 × 1024 · شفاف'],
          <String>['folder_512.png', 'PNG · 512 × 512 · شفاف'],
          <String>['folder_256.png', 'PNG · 256 × 256 · شفاف'],
          <String>['folder_front.png', 'وش الثيم · 300 × 220'],
          <String>['folder.ico', 'ICO · 16 · 32 · 48 · 64 · 128 · 256'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: NS.xs),
            child: Row(
              children: <Widget>[
                const Icon(Icons.check_circle_rounded, color: NC.good, size: 20),
                const Spacer(),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(f[0], style: ntext(NT.small, w: FontWeight.w700)),
                    Text(f[1], style: ntext(NT.tiny, color: NC.textDim)),
                  ],
                ),
                const SizedBox(width: NS.sm),
                const Icon(Icons.image_outlined, color: NC.textDim, size: 18),
              ],
            ),
          ),
        const SizedBox(height: NS.lg),
        Container(
          decoration: BoxDecoration(
            color: NC.panelSolid,
            borderRadius: BorderRadius.circular(NR.tile),
            boxShadow: NShadow.tile,
          ),
          child: Column(
            children: <Widget>[
              _toggleRow('افتح الفولدر بعد التصدير', _openAfter, (v) => setState(() => _openAfter = v)),
              const Divider(color: NC.goldEdge, height: 1),
              _toggleRow('انسخ المقاس 1024 للفولدر اللي بعده', _copy1024, (v) => setState(() => _copy1024 = v)),
            ],
          ),
        ),
        if (_exportNote != null) ...<Widget>[
          const SizedBox(height: NS.sm),
          StatusLine(
            text: _exportNote!,
            color: _exportOk ? NC.good : NC.bad,
            icon: _exportOk ? Icons.check_circle_outline_rounded : Icons.error_outline_rounded,
          ),
        ],
        const SizedBox(height: NS.sm),
        Text('الشفافية بتتفضل في الملفات، والصور تتحفظ في Download/Naqsh.',
            style: ntext(NT.tiny, color: NC.textDim), textAlign: TextAlign.right),
      ],
    );
  }

  Widget _toggleRow(String label, bool v, ValueChanged<bool> onChanged) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: NS.md, vertical: NS.xs),
        child: Row(
          children: <Widget>[
            Switch(value: v, activeTrackColor: NC.gold, onChanged: onChanged),
            const Spacer(),
            Text(label, style: ntext(NT.small), textAlign: TextAlign.right),
          ],
        ),
      );
}


/// شعار نقش في رأس الشاشة: الاسم العربي والإنجليزي، ذهبي محفور.
class _Lockup extends StatelessWidget {
  const _Lockup();

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(S.appName, style: ntext(26, w: FontWeight.w900, color: NC.gold, engraved: true)),
          Text(S.appNameLatin, style: ntext(11, w: FontWeight.w700, color: NC.goldDeep)),
        ],
      );
}
