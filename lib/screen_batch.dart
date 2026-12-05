import 'package:flutter/material.dart';

import 'native.dart';
import 'naqsh_theme.dart';
import 'session.dart';
import 'widgets.dart';

class _Item {
  _Item(this.path);
  final String path;
  String status = S.batchWaiting;
  Color color = NC.textDim;
}

class BatchScreen extends StatefulWidget {
  const BatchScreen({super.key, required this.session});
  final EditorSession session;
  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  List<_Item> _items = [];
  bool _running = false, _cancel = false;
  String? _note;
  final ExportChoice _choice = ExportChoice();

  Future<void> _pick() async {
    final p = await Native.pickImages(multiple: true);
    if (p.isEmpty) return;
    setState(() {
      _items = p.map(_Item.new).toList();
      _note = null;
    });
  }

  Future<void> _run() async {
    final s = widget.session;
    final tpl = s.activeTemplate;
    if (tpl == null || _items.isEmpty || !_choice.any) return;
    setState(() {
      _running = true;
      _cancel = false;
      _note = null;
    });
    final base = stamp();
    for (var i = 0; i < _items.length; i++) {
      if (_cancel) {
        setState(() => _note = S.batchStopped);
        break;
      }
      final it = _items[i];
      setState(() {
        it.status = S.batchDoing;
        it.color = NC.gold;
      });
      try {
        final img = await decodeLimited(it.path);
        final o = await segmentImage(img);
        final doc = buildDocument(
          poster: img,
          tpl: tpl,
          cut: o.cut,
          override: s.override,
          scale: s.scale,
          dx: s.dx,
          dy: s.dy,
          feather: s.feather,
        );
        final where = await exportFiles(doc, o.cut?.image, _choice, 'naqsh_${base}_${i + 1}');
        img.dispose();
        o.cut?.image.dispose();
        o.cut?.mask.dispose();
        setState(() {
          if (where == null) {
            it.status = S.batchFail;
            it.color = NC.bad;
          } else if (o.cut == null) {
            it.status = '${S.batchDoneNoCut}${segMessage(o.state, engine: o.engine)}';
            it.color = NC.warn;
          } else {
            it.status = S.batchDone;
            it.color = NC.good;
          }
        });
      } catch (_) {
        setState(() {
          it.status = S.batchFail;
          it.color = NC.bad;
        });
      }
    }
    if (!_cancel) setState(() => _note = S.batchFinished);
    setState(() => _running = false);
  }

  Widget _chk(String l, bool v, ValueChanged<bool> on) => ChipTile(
        label: l,
        selected: v,
        onTap: _running ? null : () => setState(() => on(!v)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const NHeader(title: S.batchTitle),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(NS.page),
                children: [
                  StatusLine(text: S.batchUses),
                  const SizedBox(height: NS.md),
                  NButton(label: S.batchPick, icon: Icons.collections_outlined, onTap: _running ? null : _pick),
                  const SizedBox(height: NS.md),
                  Wrap(spacing: NS.sm, runSpacing: NS.sm, children: [
                    _chk(S.export1024, _choice.png1024, (v) => _choice.png1024 = v),
                    _chk(S.export256, _choice.png256, (v) => _choice.png256 = v),
                    _chk(S.exportIco, _choice.ico, (v) => _choice.ico = v),
                  ]),
                  const SizedBox(height: NS.md),
                  if (_items.isNotEmpty)
                    Row(children: [
                      Expanded(
                        child: NButton(
                          label: S.batchRun,
                          icon: Icons.play_arrow_rounded,
                          onTap: _running || !_choice.any ? null : _run,
                        ),
                      ),
                      if (_running) ...[
                        const SizedBox(width: NS.sm),
                        NButton(label: S.batchCancel, dim: true, onTap: () => setState(() => _cancel = true)),
                      ],
                    ]),
                  if (_note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: NS.sm),
                      child: StatusLine(text: _note!, color: NC.good, icon: Icons.check_rounded),
                    ),
                  const SizedBox(height: NS.md),
                  for (var i = 0; i < _items.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: NS.sm),
                      child: NTile(
                        child: Row(children: [
                          Text('${i + 1}', style: ntext(NT.body, color: NC.gold, w: FontWeight.w900)),
                          const SizedBox(width: NS.md),
                          Expanded(child: Text(_items[i].status, style: ntext(NT.small, color: _items[i].color))),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
