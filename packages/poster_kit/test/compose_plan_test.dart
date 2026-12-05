import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:poster_kit/poster_kit.dart';

Future<ui.Image> _solid(int size) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF336699),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ui.Image poster;
  late ui.Image template;

  setUpAll(() async {
    poster = await _solid(64);
    template = await _solid(64);
  });

  PosterDocument docWith({PopoutMode? mode, double? lift}) => PosterDocument(
        poster: poster,
        folderTemplate: template,
        folder: const FolderShape(
          box: ui.Rect.fromLTRB(139, 416, 878, 928),
          face: ui.Rect.fromLTRB(142, 454, 876, 929),
          tab: ui.Rect.fromLTRB(139, 416, 878, 454),
          canvas: ui.Size(1024, 1024),
        ),
        faceWindow: const ui.Rect.fromLTRB(40, 640, 1040, 1340),
        canvas: const ui.Size(1024, 1024),
        cutout: CutoutData(
          alpha: List<int>.filled(64 * 64, 255),
          width: 64,
          height: 64,
          crop: const ui.Rect.fromLTRB(0, 85, 1080, 1600),
          alphaTop: 5,
          alphaBottom: 1429,
          foregroundFraction: 0.5,
          isOneShape: true,
        ),
        mode: mode,
        lift: lift,
      );

  test('the layers are built in the order that makes the folder read', () {
    final plan = buildPlan(docWith(mode: PopoutMode.popoutFeather));
    final kinds = plan.layers.map((l) => l.kind).toList();
    expect(kinds.first, LayerKind.folderShadow);
    // no back sheet: the poster lives only in the face window, the folder's
    // body is its own material, so the subject is never printed twice
    expect(kinds, isNot(contains(LayerKind.backSheet)));
    expect(kinds, containsAllInOrder(<LayerKind>[
      LayerKind.folder,
      LayerKind.faceArt,
      LayerKind.innerShadow,
      LayerKind.popout,
      LayerKind.folderFront,
    ]));
    // the front panel is drawn over the subject last, which is what makes the
    // subject come out of the folder instead of lying on top of it
    expect(kinds.last, LayerKind.folderFront);
  });

  test('the face layer carries exactly the face window', () {
    final plan = buildPlan(docWith(mode: PopoutMode.popoutFeather));
    final face = plan.layerOf(LayerKind.faceArt)!;
    expect(face.src, const ui.Rect.fromLTRB(40, 640, 1040, 1340));
    expect(face.dst, const ui.Rect.fromLTRB(142, 454, 876, 929));
    expect(face.clipToFace, isTrue);
  });

  test('the popout is wider than the face and feathered at the face top', () {
    final plan = buildPlan(docWith(mode: PopoutMode.popoutFeather));
    final pop = plan.layerOf(LayerKind.popout)!;
    expect(pop.dst.left, lessThan(142));
    expect(pop.dst.right, greaterThan(876));
    expect(pop.featherBottom, 454);
    expect(pop.edgeSoft, greaterThan(0));
  });

  test('the hard cutout mode has no feather', () {
    final plan = buildPlan(docWith(mode: PopoutMode.popoutCutout));
    final pop = plan.layerOf(LayerKind.popout)!;
    expect(pop.hasFeather, isFalse);
  });

  test('mask mode lifts nothing at all', () {
    final plan = buildPlan(docWith(mode: PopoutMode.mask));
    expect(plan.layerOf(LayerKind.popout), isNull);
  });

  test('auto takes the honest mode for a crowd poster', () {
    final plan = buildPlan(docWith());
    final pop = plan.layerOf(LayerKind.popout);
    expect(pop, isNotNull);
    expect(pop!.hasFeather, isTrue); // popoutFeather, never a promise of a person
  });
}
