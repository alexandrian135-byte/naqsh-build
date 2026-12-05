/// The panels for tools 2 to 6, all RTL, all Arabic, no English words.
///
/// Every slider writes straight into the document, and the painter re-draws
/// the plan. Nothing on this path rebuilds a bitmap: the blurs are GPU
/// filters on the draw, so a drag stays smooth without a cached mask.
library;

import 'package:flutter/material.dart';

import '../editor/brush_mask.dart';
import '../model/tools.dart';
import 'l10n_ar.dart';
import 'poster_editor.dart';

class ToolPanels extends StatelessWidget {
  const ToolPanels({super.key, required this.controller});

  final PosterEditorController controller;

  @override
  Widget build(BuildContext context) {
    final tool = controller.tool;
    return switch (tool) {
      EditorTool.shadow => _ShadowPanel(controller: controller),
      EditorTool.innerShadow => _InnerShadowPanel(controller: controller),
      EditorTool.gradient => _GradientPanel(controller: controller),
      EditorTool.blend => _BlendPanel(controller: controller),
      EditorTool.color => _ColorPanel(controller: controller),
      EditorTool.brush => _BrushPanel(controller: controller),
    };
  }
}

class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Row(
        children: <Widget>[
          SizedBox(width: 110, child: Text(label, textDirection: TextDirection.rtl)),
          Expanded(
            child: Slider(
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        title: Text(label, textDirection: TextDirection.rtl),
        value: value,
        onChanged: onChanged,
      );
}

class _BrushPanel extends StatelessWidget {
  const _BrushPanel({required this.controller});
  final PosterEditorController controller;

  @override
  Widget build(BuildContext context) {
    final m = controller.mask;
    return AnimatedBuilder(
      animation: m,
      builder: (context, _) => Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              ChoiceChip(
                label: const Text(Ar.brushErase),
                selected: m.mode == BrushMode.erase,
                onSelected: (_) => m.setMode(BrushMode.erase),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text(Ar.brushRestore),
                selected: m.mode == BrushMode.restore,
                onSelected: (_) => m.setMode(BrushMode.restore),
              ),
              const SizedBox(width: 16),
              IconButton(
                onPressed: m.canUndo ? m.undo : null,
                tooltip: Ar.undo,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                onPressed: m.canRedo ? m.redo : null,
                tooltip: Ar.redo,
                icon: const Icon(Icons.redo),
              ),
            ],
          ),
          _Slider(
            label: Ar.brushSize,
            value: m.brushRadius,
            min: 2,
            max: 300,
            onChanged: m.setBrushRadius,
          ),
          _Slider(
            label: Ar.brushHardness,
            value: m.hardness,
            min: 0,
            max: 1,
            onChanged: m.setHardness,
          ),
        ],
      ),
    );
  }
}

class _ShadowPanel extends StatelessWidget {
  const _ShadowPanel({required this.controller});
  final PosterEditorController controller;

  @override
  Widget build(BuildContext context) {
    final f = controller.document.folderShadow;
    final p = controller.document.popoutShadow;
    return SingleChildScrollView(
      child: Column(
        children: <Widget>[
          _Toggle(
            label: Ar.shadowOnFolder,
            value: f.enabled,
            onChanged: (v) => controller.setFolderShadow(f.copyWith(enabled: v)),
          ),
          _Slider(
            label: Ar.shadowDistance,
            value: f.distance,
            min: 0,
            max: 80,
            onChanged: (v) => controller.setFolderShadow(f.copyWith(distance: v)),
          ),
          _Slider(
            label: Ar.shadowBlur,
            value: f.blur,
            min: 0,
            max: 120,
            onChanged: (v) => controller.setFolderShadow(f.copyWith(blur: v)),
          ),
          _Slider(
            label: Ar.shadowOpacity,
            value: f.opacity,
            min: 0,
            max: 1,
            onChanged: (v) => controller.setFolderShadow(f.copyWith(opacity: v)),
          ),
          _Slider(
            label: Ar.shadowAngle,
            value: f.angle,
            min: 0,
            max: 360,
            onChanged: (v) => controller.setFolderShadow(f.copyWith(angle: v)),
          ),
          const Divider(),
          _Toggle(
            label: Ar.shadowOnPopout,
            value: p.enabled,
            onChanged: (v) => controller.setPopoutShadow(p.copyWith(enabled: v)),
          ),
          _Slider(
            label: Ar.shadowDistance,
            value: p.distance,
            min: 0,
            max: 80,
            onChanged: (v) => controller.setPopoutShadow(p.copyWith(distance: v)),
          ),
          _Slider(
            label: Ar.shadowBlur,
            value: p.blur,
            min: 0,
            max: 120,
            onChanged: (v) => controller.setPopoutShadow(p.copyWith(blur: v)),
          ),
          _Slider(
            label: Ar.shadowOpacity,
            value: p.opacity,
            min: 0,
            max: 1,
            onChanged: (v) => controller.setPopoutShadow(p.copyWith(opacity: v)),
          ),
        ],
      ),
    );
  }
}

class _InnerShadowPanel extends StatelessWidget {
  const _InnerShadowPanel({required this.controller});
  final PosterEditorController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.document.innerShadow;
    return Column(
      children: <Widget>[
        _Toggle(
          label: Ar.innerShadowOn,
          value: s.enabled,
          onChanged: (v) => controller.setInnerShadow(s.copyWith(enabled: v)),
        ),
        _Slider(
          label: Ar.shadowDistance,
          value: s.distance,
          min: 0,
          max: 60,
          onChanged: (v) => controller.setInnerShadow(s.copyWith(distance: v)),
        ),
        _Slider(
          label: Ar.shadowBlur,
          value: s.blur,
          min: 0,
          max: 100,
          onChanged: (v) => controller.setInnerShadow(s.copyWith(blur: v)),
        ),
        _Slider(
          label: Ar.shadowOpacity,
          value: s.opacity,
          min: 0,
          max: 1,
          onChanged: (v) => controller.setInnerShadow(s.copyWith(opacity: v)),
        ),
      ],
    );
  }
}

class _GradientPanel extends StatelessWidget {
  const _GradientPanel({required this.controller});
  final PosterEditorController controller;

  @override
  Widget build(BuildContext context) {
    final g = controller.document.gradientFade;
    return Column(
      children: <Widget>[
        _Toggle(
          label: Ar.gradient,
          value: g.enabled,
          onChanged: (v) => controller.setGradient(g.copyWith(enabled: v)),
        ),
        _Slider(
          label: Ar.gradientFrom,
          value: g.from,
          min: 0,
          max: 1,
          onChanged: (v) => controller.setGradient(g.copyWith(from: v)),
        ),
        _Slider(
          label: Ar.gradientTo,
          value: g.to,
          min: 0,
          max: 1,
          onChanged: (v) => controller.setGradient(g.copyWith(to: v)),
        ),
        _Slider(
          label: Ar.gradientStrength,
          value: g.strength,
          min: 0,
          max: 1,
          onChanged: (v) => controller.setGradient(g.copyWith(strength: v)),
        ),
      ],
    );
  }
}

class _BlendPanel extends StatelessWidget {
  const _BlendPanel({required this.controller});
  final PosterEditorController controller;

  static const _names = <BlendChoice, String>{
    BlendChoice.normal: Ar.blendNormal,
    BlendChoice.multiply: Ar.blendMultiply,
    BlendChoice.screen: Ar.blendScreen,
    BlendChoice.softLight: Ar.blendSoftLight,
  };

  @override
  Widget build(BuildContext context) {
    final b = controller.document.blend;
    return Column(
      children: <Widget>[
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (final e in _names.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: b.choice == e.key,
                onSelected: (_) => controller.setBlend(b.copyWith(choice: e.key)),
              ),
          ],
        ),
        _Slider(
          label: Ar.blendOpacity,
          value: b.opacity,
          min: 0,
          max: 1,
          onChanged: (v) => controller.setBlend(b.copyWith(opacity: v)),
        ),
      ],
    );
  }
}

class _ColorPanel extends StatelessWidget {
  const _ColorPanel({required this.controller});
  final PosterEditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller.document.color;
    return Column(
      children: <Widget>[
        _Slider(
          label: Ar.brightness,
          value: c.brightness,
          min: -1,
          max: 1,
          onChanged: (v) => controller.setColor(c.copyWith(brightness: v)),
        ),
        _Slider(
          label: Ar.contrast,
          value: c.contrast,
          min: -1,
          max: 1,
          onChanged: (v) => controller.setColor(c.copyWith(contrast: v)),
        ),
        _Slider(
          label: Ar.saturation,
          value: c.saturation,
          min: 0,
          max: 2,
          onChanged: (v) => controller.setColor(c.copyWith(saturation: v)),
        ),
      ],
    );
  }
}
