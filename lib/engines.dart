/// محرّكات القص الأربعة: أيها يعمل، وأيها يُجرَّب بعده.
///
/// كلها على الجهاز. ML Kit يحتاج خدمات جوجل؛ الثلاثة الأخرى مدمجة داخل
/// التطبيق وتعمل بدون إنترنت وبدون خدمات جوجل.
library;

class CutEngine {
  const CutEngine({
    required this.id,
    required this.name,
    required this.note,
    required this.sizeLabel,
    this.needsPlay = false,
  });

  /// المعرّف الذي يفهمه الجسر الأصلي.
  final String id;

  /// الاسم العربي كما يظهر في الاختيار.
  final String name;

  /// سطر واحد يقول متى يصلح.
  final String note;

  /// حجم الملف على القرص.
  final String sizeLabel;

  /// يحتاج خدمات جوجل (Play services) على الجهاز.
  final bool needsPlay;
}

class CutEngines {
  const CutEngines._();

  static const auto = 'auto';

  static const all = <CutEngine>[
    CutEngine(
      id: 'mlkit',
      name: 'Google ML Kit',
      note: 'الأنسب لصور الأشخاص. يحتاج خدمات جوجل على الجهاز، وإن لم تكن موجودة ينتقل للتالي.',
      sizeLabel: 'داخل خدمات جوجل',
      needsPlay: true,
    ),
    CutEngine(
      id: 'modnet',
      name: 'MODNet',
      note: 'قص ناعم لصور الأشخاص والبورتريه. الأفضل للحواف والشعر.',
      sizeLabel: '12.4 م.ب',
    ),
    CutEngine(
      id: 'u2net',
      name: 'U²-Netp',
      note: 'قص عام لأي صورة: أشخاص، حيوانات، أشياء. متوازن.',
      sizeLabel: '4.4 م.ب',
    ),
    CutEngine(
      id: 'selfie',
      name: 'MediaPipe Selfie',
      note: 'الأسرع والأخف، لصورة شخص واحد قريب. أقل دقة في التفاصيل.',
      sizeLabel: '0.24 م.ب',
    ),
  ];

  /// ترتيب السلسلة: المختار أولًا ثم الباقي بنفس هذا الترتيب.
  static const chain = <String>['mlkit', 'modnet', 'u2net', 'selfie'];

  static CutEngine byId(String? id) =>
      all.firstWhere((e) => e.id == id, orElse: () => all[1]);

  static String nameOf(String? id) => byId(id).name;

  /// سلسلة المحاولة لمحرّك مختار.
  static List<String> orderFor(String chosen) {
    if (chosen == auto) return chain;
    return <String>[chosen, ...chain.where((e) => e != chosen)];
  }
}
