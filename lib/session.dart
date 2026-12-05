import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:poster_kit/poster_kit.dart';

import 'engines.dart';
import 'ico.dart';
import 'native.dart';
import 'naqsh_theme.dart';
import 'presets.dart';
import 'styles.dart';
import 'templates.dart';

enum SegState { idle, running, ok, downloading, unavailable, empty, failed }

String segMessage(SegState s, {String? engine}) {
  switch (s) {
    case SegState.idle:
      return S.segIdle;
    case SegState.running:
      return S.segRunning;
    case SegState.ok:
      if (engine == 'mlkit') return S.segOkMlkit;
      if (engine == 'modnet') return S.segOkModnet;
      if (engine == 'u2net') return S.segOkU2net;
      if (engine == 'selfie') return S.segOkSelfie;
      return S.segOk;
    case SegState.downloading:
      return S.segDownloading;
    case SegState.unavailable:
      return S.segUnavailable;
    case SegState.empty:
      return S.segEmpty;
    case SegState.failed:
      return S.segFailed;
  }
}

/// يفك الصورة بحجم محدود حتى لا تأكل ذاكرة الجهاز.
Future<ui.Image> decodeLimited(String path, {int maxSide = 1600}) async {
  final bytes = await File(path).readAsBytes();
  final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
  final desc = await ui.ImageDescriptor.encoded(buf);
  final w = desc.width, h = desc.height;
  final k = math.min(1.0, maxSide / math.max(w, h));
  final codec = await desc.instantiateCodec(
    targetWidth: (w * k).round().clamp(1, maxSide),
    targetHeight: (h * k).round().clamp(1, maxSide),
  );
  final frame = await codec.getNextFrame();
  codec.dispose();
  desc.dispose();
  buf.dispose();
  return frame.image;
}

/// نتيجة قص الخلفية لصورة واحدة، مع الحالة الحقيقية لما جرى.
class SegOutcome {
  SegOutcome(this.state, [this.cut, this.engine]);
  final SegState state;
  final EngineCutout? cut;

  /// المحرك الذي صنع القص فعلًا: 'mlkit' أو 'u2net'.
  final String? engine;
}

/// تشغيل النموذج على صورة. لا يدّعي النجاح إلا إذا خرج قناع حقيقي فيه موضوع.
Future<SegOutcome> segmentImage(ui.Image image, {String engine = 'auto'}) async {
  var ms = await Native.modelStatus();
  if (ms == ModelState.unavailable) return SegOutcome(SegState.unavailable);
  if (ms == ModelState.missing) {
    ms = await Native.installModel();
    if (ms == ModelState.unavailable) return SegOutcome(SegState.unavailable);
  }
  if (ms != ModelState.ready) return SegOutcome(SegState.downloading);

  final dir = await Native.cacheDir();
  final path = '$dir/seg_input.png';
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  if (png == null) return SegOutcome(SegState.failed);
  await File(path).writeAsBytes(png.buffer.asUint8List(), flush: true);
  final r = await Native.segment(path, engine: engine);
  try {
    await File(path).delete();
  } catch (_) {}

  if (r.status == SegStatus.ok) {
    final mask = r.mask!;
    if (r.width != image.width || r.height != image.height || mask.length != image.width * image.height) {
      return SegOutcome(SegState.failed);
    }
    final cut = await prepareCutout(poster: image, mask: mask);
    if (cut.data.foregroundFraction <= 0.0005) {
      // مصفوفة أصفار: إما لا موضوع، أو النموذج لم يكتمل تحميله
      if (await Native.modelStatus() != ModelState.ready) return SegOutcome(SegState.downloading);
      return SegOutcome(SegState.empty);
    }
    return SegOutcome(SegState.ok, cut, r.engine);
  }
  if (r.status == SegStatus.empty) {
    if (await Native.modelStatus() != ModelState.ready) return SegOutcome(SegState.downloading);
    return SegOutcome(SegState.empty);
  }
  if (await Native.modelStatus() != ModelState.ready) return SegOutcome(SegState.downloading);
  return SegOutcome(SegState.failed);
}

/// مفتاح الوضع من قيمة الوضع، للعرض في الاختيار.
String modeKeyOf(PopoutMode m) => switch (m) {
      PopoutMode.mask => 'mask',
      PopoutMode.popoutFeather => 'feather',
      PopoutMode.popoutCutout => 'cut',
    };

PopoutMode? modeFromKey(String? k) {
  switch (k) {
    case 'mask':
      return PopoutMode.mask;
    case 'feather':
      return PopoutMode.popoutFeather;
    case 'cut':
      return PopoutMode.popoutCutout;
  }
  return null;
}

String? keyFromMode(PopoutMode? m) {
  switch (m) {
    case PopoutMode.mask:
      return 'mask';
    case PopoutMode.popoutFeather:
      return 'feather';
    case PopoutMode.popoutCutout:
      return 'cut';
    case null:
      return null;
  }
}

String modeName(PopoutMode m) {
  switch (m) {
    case PopoutMode.mask:
      return S.modeMask;
    case PopoutMode.popoutFeather:
      return S.modeFeather;
    case PopoutMode.popoutCutout:
      return S.modeCut;
  }
}

/// نافذة الملصق التي يحملها وجه المجلد.
Rect computeWindow({
  required Size poster,
  required Rect face,
  required double folderTop,
  required bool popout,
  required double subjectTop,
  required double scale,
  required double dx,
  required double dy,
}) {
  Rect base;
  if (popout) {
    // the subject has to break the folder's own top edge, not just the face:
    // the back panel is taller than the face, so clearing the face alone still
    // leaves the head inside the folder and the top of the icon empty.
    final rise = kCanvas.height * 0.085;
    final floor = kCanvas.height * 0.03;
    final target = (folderTop - rise).clamp(floor, kCanvas.height);
    base = autoFaceWindow(
      poster: poster,
      face: face,
      subjectTop: subjectTop,
      targetSubjectTop: target,
    );
  } else {
    final inset = (poster.width * 0.037).roundToDouble();
    final w = poster.width - inset * 2;
    final h = face.height * w / face.width;
    base = Rect.fromLTWH(inset, ((poster.height - h) / 2).clamp(0.0, poster.height), w, h);
  }
  if (base.height > poster.height) {
    final k = poster.height / base.height;
    final w = base.width * k;
    base = Rect.fromLTWH((base.center.dx - w / 2).clamp(0.0, poster.width - w), 0, w, poster.height);
  }
  final w = base.width / scale;
  final h = base.height / scale;
  var cx = base.center.dx + dx * base.width;
  var cy = base.center.dy + dy * base.height;
  cx = cx.clamp(w / 2, poster.width - w / 2);
  cy = cy.clamp(h / 2, poster.height - h / 2);
  return Rect.fromCenter(center: Offset(cx, cy), width: w, height: h);
}

/// يحدد الوضع المعتمد: اختيار المستخدم إن وُجد، وإلا اختيار المحرك.
PopoutMode resolveMode(PopoutMode? override, EngineCutout? cut) {
  if (cut == null) return PopoutMode.mask;
  if (override != null) return override;
  return chooseMode(
    foregroundFraction: cut.data.foregroundFraction,
    cutoutIsOneShape: cut.data.isOneShape,
  );
}

PosterDocument buildDocument({
  required ui.Image poster,
  required BuiltTemplate tpl,
  required EngineCutout? cut,
  required PopoutMode? override,
  required double scale,
  required double dx,
  required double dy,
  required double feather,
  double rotation = 0,
  LogoSpec logo = const LogoSpec(),
  CreditSpec credit = const CreditSpec(),
  ShadowSpec? folderShadow,
  ShadowSpec? popoutShadow,
  InnerShadowSpec? innerShadow,
  GradientFadeSpec? gradientFade,
  BlendSpec? blend,
  double? edgeSoft,
}) {
  final mode = resolveMode(override, cut);
  final win = computeWindow(
    poster: Size(poster.width.toDouble(), poster.height.toDouble()),
    face: tpl.shape.face,
    folderTop: tpl.shape.box.top,
    popout: mode != PopoutMode.mask,
    subjectTop: cut?.data.crop.top ?? 0,
    scale: scale,
    dx: dx,
    dy: dy,
  );
  return PosterDocument(
    poster: poster,
    folderTemplate: tpl.image,
    folder: tpl.shape,
    faceWindow: win,
    canvas: kCanvas,
    cutout: cut?.data,
    mode: mode,
    featherDepth: feather,
    rotation: rotation,
    logo: logo,
    credit: credit,
    folderShadow: folderShadow ?? const ShadowSpec(enabled: true, distance: 10, blur: 26, opacity: 0.38),
    popoutShadow: popoutShadow ?? const ShadowSpec(enabled: true, distance: 14, blur: 22, opacity: 0.5),
    innerShadow: innerShadow ?? const InnerShadowSpec(enabled: true),
    gradientFade: gradientFade ?? const GradientFadeSpec(),
    blend: blend ?? const BlendSpec(),
    edgeSoft: edgeSoft ?? 0.02,
  );
}

/// ما نقوله بالعربية عن اختيار الوضع.
List<String> modeExplanation({
  required PopoutMode? override,
  required EngineCutout? cut,
  required PosterDocument? doc,
}) {
  final lines = <String>[];
  if (override != null) {
    lines.add('${S.overrideNote}${modeName(override)}.');
    if (cut == null && override != PopoutMode.mask) lines.add(S.overrideNeedsCutout);
  } else if (cut == null) {
    lines.add('${S.autoChose}${S.modeMask}. ${S.autoWhyNoCutout}');
  } else if (cut.data.foregroundFraction >= 0.92) {
    lines.add('${S.autoChose}${S.modeMask}. ${S.autoWhyNotIsolated}');
  } else if (cut.data.isOneShape) {
    lines.add('${S.autoChose}${S.modeFeather}. ${S.autoWhyCrowd}');
  } else {
    lines.add('${S.autoChose}${S.modeCut}. ${S.autoWhyPerson}');
  }
  if (doc != null && doc.resolvedMode != PopoutMode.mask && doc.cutoutLimitedByTitle) {
    lines.add(S.limitedByTitle);
  }
  return lines;
}

/// يرسم المستند كما تراه الشاشة تمامًا، ويرجع PNG بخلفية شفافة.
Future<Uint8List> renderPng(PosterDocument doc, ui.Image? cutoutImage, int size) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.scale(size / doc.canvas.width);
  PosterPainter(doc: doc, plan: buildPlan(doc), cutoutImage: cutoutImage)
      .paint(canvas, Size(doc.canvas.width, doc.canvas.height));
  final pic = rec.endRecording();
  final img = await pic.toImage(size, size);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  pic.dispose();
  return data!.buffer.asUint8List();
}

/// وش الثيم: 300×220، الفولدر وحده على شفافية.
Future<Uint8List> renderFront(PosterDocument doc, ui.Image? cutoutImage) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  const w = 300.0, h = 220.0;
  final box = doc.folder.box;
  final k = (w / box.width) < (h / box.height) ? w / box.width : h / box.height;
  canvas.translate((w - box.width * k) / 2, (h - box.height * k) / 2);
  canvas.scale(k);
  canvas.translate(-box.left, -box.top);
  PosterPainter(doc: doc, plan: buildPlan(doc), cutoutImage: cutoutImage)
      .paint(canvas, Size(doc.canvas.width, doc.canvas.height));
  final pic = rec.endRecording();
  final img = await pic.toImage(w.round(), h.round());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  pic.dispose();
  return data!.buffer.asUint8List();
}

String stamp() {
  final n = DateTime.now();
  String t(int v, [int p = 2]) => v.toString().padLeft(p, '0');
  return '${n.year}${t(n.month)}${t(n.day)}_${t(n.hour)}${t(n.minute)}${t(n.second)}';
}

const icoSizes = [16, 24, 32, 48, 64, 128, 256];

class ExportChoice {
  bool png1024 = true;
  bool png256 = true;
  bool ico = true;
  bool get any => png1024 || png256 || ico;
}

/// يحفظ ما اختير. يرجع مكان الحفظ، أو null إذا فشل أي ملف.
Future<String?> exportFiles(
  PosterDocument doc,
  ui.Image? cutoutImage,
  ExportChoice c,
  String base,
) async {
  String? where;
  if (c.png1024) {
    where = await Native.saveFile('${base}_1024.png', await renderPng(doc, cutoutImage, 1024), 'image/png');
    if (where == null) return null;
  }
  if (c.png256) {
    where = await Native.saveFile('${base}_256.png', await renderPng(doc, cutoutImage, 256), 'image/png');
    if (where == null) return null;
  }
  if (c.ico) {
    final map = <int, Uint8List>{};
    for (final s in icoSizes) {
      map[s] = await renderPng(doc, cutoutImage, s);
    }
    where = await Native.saveFile('$base.ico', buildIco(map), 'image/x-icon');
    if (where == null) return null;
  }
  return where;
}

/// حالة شاشة الأيقونة.
class EditorSession extends ChangeNotifier {
  FolderStyle style = FolderStyles.gold;
  FolderSpec spec = FolderSpec.classic;
  BuiltTemplate? tpl;
  BuiltTemplate? customTpl;
  bool useCustom = false;

  String? modeKey; // null تلقائي
  double scale = 1, dx = 0, dy = 0, feather = 0.10;

  /// دوران الملصق داخل الوجه، بالدرجات.
  double rotation = 0;

  /// أدوات الصورة: ظل الفولدر، ظل البارز، ظل داخلي، تدرّج، دمج، تلاشي الحافة.
  ShadowSpec folderShadow = const ShadowSpec(enabled: true, distance: 10, blur: 26, opacity: 0.38);
  ShadowSpec popoutShadow = const ShadowSpec(enabled: true, distance: 14, blur: 22, opacity: 0.5);
  InnerShadowSpec innerShadow = const InnerShadowSpec(enabled: true);
  GradientFadeSpec gradient = const GradientFadeSpec();
  BlendSpec blend = const BlendSpec();
  double edgeSoft = 0.02;

  /// شعار الفيلم وسطر الاعتماد.
  LogoSpec logo = const LogoSpec();
  CreditSpec credit = const CreditSpec();

  /// المحرك المختار للقص: auto أو معرّف من CutEngines.
  String cutEngine = CutEngines.auto;

  ui.Image? poster;
  EngineCutout? cut;

  /// فرشاة القص: تعمل فوق ألفا المحرك، وترجعها «ابقِي» لما كان.
  MaskEditorController? mask;

  ui.Image? get maskImage => mask?.maskImage;
  SegState seg = SegState.idle;
  String? segEngine;
  String? message;
  bool busy = false;

  PopoutMode? get override => modeFromKey(modeKey);
  BuiltTemplate? get activeTemplate => useCustom && customTpl != null ? customTpl : tpl;

  PosterDocument? get document {
    final p = poster, t = activeTemplate;
    if (p == null || t == null) return null;
    return buildDocument(
      poster: p,
      tpl: t,
      cut: cut,
      override: override,
      scale: scale,
      dx: dx,
      dy: dy,
      feather: feather,
      rotation: rotation,
      logo: logo,
      credit: credit,
      folderShadow: folderShadow,
      popoutShadow: popoutShadow,
      innerShadow: innerShadow,
      gradientFade: gradient,
      blend: blend,
      edgeSoft: edgeSoft,
    );
  }

  Future<void> init() async {
    tpl = await buildStyleTemplate(style) ?? await buildTemplate(spec);
    notifyListeners();
  }

  /// يبدّل أسلوب الفولدر من التسعة ويبني قالبه.
  Future<void> setStyle(FolderStyle s) async {
    style = s;
    useCustom = false;
    tpl = await buildStyleTemplate(s) ?? await buildTemplate(FolderSpec.classic);
    notifyListeners();
  }

  void setRotation(double deg) {
    rotation = deg;
    notifyListeners();
  }

  void setLogo(LogoSpec l) {
    logo = l;
    notifyListeners();
  }

  void setCredit(CreditSpec c) {
    credit = c;
    notifyListeners();
  }

  /// يغيّر محرك القص ويعيد القص على نفس الملصق.
  Future<void> resegment(String engine) async {
    cutEngine = engine;
    final p = poster;
    if (p == null) {
      notifyListeners();
      return;
    }
    busy = true;
    seg = SegState.running;
    notifyListeners();
    final o = await segmentImage(p, engine: engine);
    _applyCut(o);
    busy = false;
    notifyListeners();
  }

  void _applyCut(SegOutcome o) {
    cut = o.cut;
    seg = o.state;
    segEngine = o.engine;
    final c = o.cut;
    if (c != null) {
      mask?.dispose();
      mask = MaskEditorController(
        width: c.data.width,
        height: c.data.height,
        baseAlpha: Uint8List.fromList(c.data.alpha),
      );
    } else {
      mask?.dispose();
      mask = null;
    }
  }

  void touch() => notifyListeners();

  Future<void> setSpec(FolderSpec s) async {
    spec = s;
    useCustom = false;
    tpl = await buildTemplate(s);
    notifyListeners();
  }

  Future<void> tweakSpec({double? radius, double? tabFrac, int? tabSide}) async {
    spec = spec.copyWith(radius: radius, tabFrac: tabFrac, tabSide: tabSide);
    tpl = await buildTemplate(spec);
    notifyListeners();
  }

  Future<bool> importTemplate(String path) async {
    final t = await buildCustomTemplate(await File(path).readAsBytes());
    if (t == null) return false;
    customTpl = t;
    useCustom = true;
    notifyListeners();
    return true;
  }

  Future<bool> loadPoster(String path) async {
    busy = true;
    seg = SegState.running;
    message = null;
    notifyListeners();
    try {
      final img = await decodeLimited(path);
      poster?.dispose();
      poster = img;
      cut = null;
      scale = 1;
      dx = 0;
      dy = 0;
      notifyListeners();
      final o = await segmentImage(img, engine: cutEngine);
      _applyCut(o);
      busy = false;
      notifyListeners();
      return true;
    } catch (_) {
      seg = SegState.idle;
      segEngine = null;
      busy = false;
      message = S.posterBad;
      notifyListeners();
      return false;
    }
  }

  /// القالب الجاهز يضبط الوضع والضبط فقط؛ شكل الفولدر بقى من التسعة،
  /// فالوصفة لا تغيّر شكل المستخدم.
  void applyPreset(Preset p) {
    modeKey = p.mode;
    scale = p.scale;
    dx = p.dx;
    dy = p.dy;
    feather = p.feather;
    notifyListeners();
  }

  Preset toPreset(String name) => Preset(
        name: name,
        templateId: spec.id,
        radius: spec.radius,
        tabFrac: spec.tabFrac,
        tabSide: spec.tabSide,
        mode: modeKey,
        scale: scale,
        dx: dx,
        dy: dy,
        feather: feather,
      );

  void resetAdjust() {
    scale = 1;
    dx = 0;
    dy = 0;
    feather = 0.10;
    notifyListeners();
  }
}
