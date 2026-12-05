/// The package's one entry point: `PosterEditor`, plus the controller a host
/// app talks to.
///
/// A host drops this in like any other screen:
///
///   final controller = PosterEditorController(document: doc, mask: mask);
///   PosterEditor(controller: controller)
///
/// and reads `controller.plan` or `await controller.exportPng()` when it needs
/// the result. Nothing here reaches outside the package: no globals, no
/// singletons, no platform channels.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../editor/brush_mask.dart';
import '../model/document.dart';
import '../model/geometry.dart';
import '../model/tools.dart';
import '../pipeline/compose_plan.dart';
import 'l10n_ar.dart';
import 'poster_painter.dart';
import 'tool_panels.dart';

enum EditorTool { brush, shadow, innerShadow, gradient, blend, color }

class PosterEditorController extends ChangeNotifier {
  PosterEditorController({
    required this.document,
    required this.mask,
    this.cutoutImage,
  });

  PosterDocument document;
  final MaskEditorController mask;
  final ui.Image? cutoutImage;

  EditorTool tool = EditorTool.brush;

  ComposePlan get plan => buildPlan(document);

  void selectTool(EditorTool t) {
    tool = t;
    notifyListeners();
  }

  void setMode(PopoutMode? mode) {
    document = document.copyWith(mode: mode);
    notifyListeners();
  }

  void setFolderShadow(ShadowSpec s) {
    document = document.copyWith(folderShadow: s);
    notifyListeners();
  }

  void setPopoutShadow(ShadowSpec s) {
    document = document.copyWith(popoutShadow: s);
    notifyListeners();
  }

  void setInnerShadow(InnerShadowSpec s) {
    document = document.copyWith(innerShadow: s);
    notifyListeners();
  }

  void setGradient(GradientFadeSpec g) {
    document = document.copyWith(gradientFade: g);
    notifyListeners();
  }

  void setBlend(BlendSpec b) {
    document = document.copyWith(blend: b);
    notifyListeners();
  }

  void setColor(ColorAdjustSpec c) {
    document = document.copyWith(color: c);
    notifyListeners();
  }

  /// The line the UI is allowed to show about the cutout.
  String get cutoutPromise {
    final c = document.cutout;
    if (c == null) return Ar.cutoutNotIsolated;
    if (c.foregroundFraction >= 0.92) return Ar.cutoutNotIsolated;
    // a title that crosses the subject is the more specific fact, so it wins
    if (document.cutoutLimitedByTitle) return Ar.cutoutLimitedByTitle;
    return c.isOneShape ? Ar.cutoutOneShape : Ar.cutoutPerSubject;
  }

  /// Render the icon at [size] and hand back PNG bytes.
  ///
  /// The export is a straight replay of the same plan the screen draws, so
  /// what he sees is what he gets.
  Future<Uint8List?> exportPng({int size = 1024}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final scale = size / document.canvas.width;
    canvas.scale(scale);
    final painter = PosterPainter(
      doc: document,
      plan: plan,
      cutoutImage: cutoutImage,
      maskImage: mask.maskImage,
    );
    painter.paint(canvas, Size(document.canvas.width, document.canvas.height));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return data?.buffer.asUint8List();
  }

  @override
  void dispose() {
    mask.dispose();
    super.dispose();
  }
}

class PosterEditor extends StatelessWidget {
  const PosterEditor({super.key, required this.controller});

  final PosterEditorController controller;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final doc = controller.document;
          return Column(
            children: <Widget>[
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        CustomPaint(
                          painter: PosterPainter(
                            doc: doc,
                            plan: controller.plan,
                            cutoutImage: controller.cutoutImage,
                            maskImage: controller.mask.maskImage,
                          ),
                        ),
                        if (controller.tool == EditorTool.brush &&
                            controller.cutoutImage != null)
                          BrushMaskEditor(
                            controller: controller.mask,
                            layer: controller.cutoutImage!,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              _PromiseBar(text: controller.cutoutPromise),
              _ToolBar(controller: controller),
              SizedBox(
                height: 210,
                child: ToolPanels(controller: controller),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Says what the cutout actually is before he spends time on it.
class _PromiseBar extends StatelessWidget {
  const _PromiseBar({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
}

class _ToolBar extends StatelessWidget {
  const _ToolBar({required this.controller});
  final PosterEditorController controller;

  static const _labels = <EditorTool, String>{
    EditorTool.brush: Ar.brush,
    EditorTool.shadow: Ar.shadow,
    EditorTool.innerShadow: Ar.innerShadow,
    EditorTool.gradient: Ar.gradient,
    EditorTool.blend: Ar.blend,
    EditorTool.color: Ar.color,
  };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: <Widget>[
            for (final e in _labels.entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: controller.tool == e.key,
                  onSelected: (_) => controller.selectTool(e.key),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
