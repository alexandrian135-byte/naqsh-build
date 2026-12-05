import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:naqsh/ico.dart';
import 'package:naqsh/session.dart';
import 'package:naqsh/templates.dart';
import 'package:poster_kit/poster_kit.dart';
import 'dart:ui';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('built-in templates measure a face inside the box, below the tab', () async {
    for (final f in FolderSpec.builtIn) {
      final t = await buildTemplate(f);
      final sh = t.shape;
      expect(sh.face.top, greaterThanOrEqualTo(sh.box.top + f.tabHeight));
      expect(sh.face.left, greaterThanOrEqualTo(sh.box.left));
      expect(sh.face.right, lessThanOrEqualTo(sh.box.right));
      expect(sh.face.bottom, lessThanOrEqualTo(sh.box.bottom));
      expect(sh.face.width, greaterThan(f.width * 0.9));
      // ignore: avoid_print
      print('TEMPLATE ${f.id} box=${sh.box} face=${sh.face}');
    }
  });

  test('window keeps the face aspect and stays inside the poster', () {
    for (final popout in [true, false]) {
      for (final p in [const Size(600, 900), const Size(1600, 900), const Size(900, 900)]) {
        final face = const Rect.fromLTWH(112, 438, 800, 506);
        final w = computeWindow(poster: p, face: face, folderTop: 330, popout: popout, subjectTop: 100, scale: 1.7, dx: 0.5, dy: -0.5);
        expect(w.left, greaterThanOrEqualTo(-0.001));
        expect(w.top, greaterThanOrEqualTo(-0.001));
        expect(w.right, lessThanOrEqualTo(p.width + 0.001));
        expect(w.bottom, lessThanOrEqualTo(p.height + 0.001));
        expect((w.width / w.height - face.width / face.height).abs(), lessThan(0.01));
      }
    }
  });

  test('ico header and entries are valid', () {
    final ico = buildIco({16: Uint8List.fromList([1, 2, 3]), 256: Uint8List.fromList([4, 5])});
    final b = ByteData.sublistView(ico);
    expect(b.getUint16(2, Endian.little), 1);
    expect(b.getUint16(4, Endian.little), 2);
    expect(ico[6], 16);
    expect(ico[6 + 16], 0); // 256 is stored as 0
    expect(b.getUint32(6 + 12, Endian.little), 6 + 32);
    expect(ico.length, 6 + 32 + 5);
  });

  test('engine mode choice is honoured when no cutout exists', () {
    expect(resolveMode(PopoutMode.popoutCutout, null), PopoutMode.mask);
  });
}
