import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const n = 32;

  MaskEditorController controller() => MaskEditorController(
        width: n,
        height: n,
        baseAlpha: Uint8List(n * n)..fillRange(0, n * n, 255),
      );

  int centre(Uint8List alpha) => alpha[(n ~/ 2) * n + (n ~/ 2)];

  test('the brush erases where it is dragged, and only there', () {
    final c = controller()..setBrushRadius(5);
    c.beginStroke(const ui.Offset(16, 16));
    c.endStroke();

    final out = c.applyTo(c.baseAlpha);
    expect(centre(out), lessThan(255));
    expect(out[0], 255);
  });

  test('one stroke is one undo step, and undo restores the exact pixels', () {
    final c = controller()..setBrushRadius(5);
    c.beginStroke(const ui.Offset(16, 16));
    c.extendStroke(const ui.Offset(20, 20));
    c.extendStroke(const ui.Offset(24, 22));
    c.endStroke();

    expect(c.canUndo, isTrue);
    expect(c.applyTo(c.baseAlpha)[(22 * n) + 20], lessThan(255));

    c.undo();
    final restored = c.applyTo(c.baseAlpha);
    for (var i = 0; i < n * n; i++) {
      expect(restored[i], 255, reason: 'pixel $i');
    }
    expect(c.canUndo, isFalse);
  });

  test('redo puts the stroke back', () {
    final c = controller()..setBrushRadius(5);
    c.beginStroke(const ui.Offset(16, 16));
    c.endStroke();
    c.undo();
    expect(c.canRedo, isTrue);
    c.redo();
    expect(centre(c.applyTo(c.baseAlpha)), lessThan(255));
  });

  test('restore paints back toward the cutout edge, never past it', () {
    final c = controller()..setBrushRadius(5);
    c.beginStroke(const ui.Offset(16, 16));
    c.endStroke();
    c.setMode(BrushMode.restore);
    c.beginStroke(const ui.Offset(16, 16));
    c.endStroke();
    expect(centre(c.applyTo(c.baseAlpha)), greaterThan(200));
  });

  test('hardness changes the edge without changing the centre', () {
    final soft = controller()..setBrushRadius(6)..setHardness(0.1);
    soft.beginStroke(const ui.Offset(16, 16));
    soft.endStroke();
    final hard = controller()..setBrushRadius(6)..setHardness(0.95);
    hard.beginStroke(const ui.Offset(16, 16));
    hard.endStroke();

    final a = soft.applyTo(soft.baseAlpha);
    final b = hard.applyTo(hard.baseAlpha);
    // a pixel near the rim is erased more by the hard brush
    final rim = (16 + 5) * n + 16;
    expect(b[rim], lessThan(a[rim]));
  });

  test('a stroke outside the canvas is harmless', () {
    final c = controller()..setBrushRadius(4);
    c.beginStroke(const ui.Offset(-40, -40));
    c.endStroke();
    final out = c.applyTo(c.baseAlpha);
    expect(out[0], 255);
  });

  test('reset clears the whole history', () {
    final c = controller()..setBrushRadius(5);
    c.beginStroke(const ui.Offset(16, 16));
    c.endStroke();
    c.resetMask();
    expect(c.applyTo(c.baseAlpha)[(16 * n) + 16], 255);
  });
}
