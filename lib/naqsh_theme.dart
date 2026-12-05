/// الملف الوحيد الذي فيه كل ألوان نقش وأحجام الخط والزوايا والمسافات
/// وتوقيتات الحركة وكل النصوص العربية. لا قيمة شكلية ولا نص يُكتب خارجه.
/// عمل الشاشة النهائي والشعار يتغيران من هنا فقط.
library;

import 'package:flutter/material.dart';

/// الألوان: ذهب على حبر. كلها صلبة، لا شفافية في أي شريط أو أيقونة.
class NC {
  const NC._();
  static const ink = Color(0xFF14110D); // خلفية الشاشة
  static const maroonTop = Color(0xFF4A0505); // مارون الهوية أعلى الشاشة
  static const maroonBottom = Color(0xFF240202); // مارون أعمق أسفلها
  static const panelSolid = Color(0xFF2A2320); // لوح صلب بلا شفافية
  static const goldEdge = Color(0xFF7A5C22); // حافة ذهبية خفيفة
  static const panel = Color(0xFF211B13); // لوح عميق
  static const tile = Color(0xFF2B2318); // بلاطة
  static const tileHi = Color(0xFF3A2F1F); // بلاطة مرفوعة/مختارة
  static const gold = Color(0xFFE2B455); // الذهب
  static const goldDeep = Color(0xFFB58628); // ذهب غامق للحافة
  static const goldInk = Color(0xFF1A1405); // نص فوق الذهب (تباين عالٍ)
  static const text = Color(0xFFF5EDDD); // نص أساسي
  static const textDim = Color(0xFFD1C4A8); // نص ثانوي (تباين أعلى من 4.5)
  static const good = Color(0xFF8FD694);
  static const warn = Color(0xFFFFC66B);
  static const bad = Color(0xFFFF9C8F);
  static const shadowDeep = Color(0xFF000000);
  static const scrim = Color(0xFF0B0906);
  static const checkerA = Color(0xFF2A2A2A);
  static const checkerB = Color(0xFF3A3A3A);
}

/// أحجام الخط.
class NT {
  const NT._();
  static const double display = 44;
  static const double title = 22;
  static const double body = 16;
  static const double small = 14;
  static const double tiny = 12.5;
  static const double button = 16;
}

/// الزوايا.
class NR {
  const NR._();
  static const double tile = 18;
  static const double chip = 14;
  static const double button = 16;
  static const double preview = 22;
  static const double sheet = 26;
}

/// المسافات.
class NS {
  const NS._();
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 36;
  static const double page = 18;
}

/// الحركة: سريعة ورخيصة على جهاز متوسط.
class NM {
  const NM._();

  /// يضبطه التطبيق من إعداد النظام (إيقاف الحركة).
  static bool reduceMotion = false;

  /// المدة الفعلية: صفر لما يكون إيقاف الحركة مفعّلًا في النظام.
  static Duration dur(Duration d) => reduceMotion ? Duration.zero : d;
  static const entrance = Duration(milliseconds: 1100);
  static const entranceHold = Duration(milliseconds: 250);
  static const page = Duration(milliseconds: 240);
  static const stagger = Duration(milliseconds: 55);
  static const item = Duration(milliseconds: 280);
  static const quick = Duration(milliseconds: 140);
  static const panelSwitch = Duration(milliseconds: 200);
  static const curve = Curves.easeOutCubic;
  static const curveIn = Curves.easeInCubic;
  static const slide = 0.035; // مسافة الانزلاق كنسبة من الارتفاع
}

/// الظلال: عميقة، كما طلب.
class NShadow {
  const NShadow._();
  static const tile = <BoxShadow>[
    BoxShadow(color: NC.shadowDeep, blurRadius: 18, offset: Offset(0, 9)),
    BoxShadow(color: NC.shadowDeep, blurRadius: 4, offset: Offset(0, 2)),
  ];
  static const lifted = <BoxShadow>[
    BoxShadow(color: NC.shadowDeep, blurRadius: 28, offset: Offset(0, 14)),
    BoxShadow(color: NC.shadowDeep, blurRadius: 6, offset: Offset(0, 3)),
  ];
  /// نص محفور: ظل أسود فوق وبريق ذهبي خفيف تحت.
  static const engraved = <Shadow>[
    Shadow(color: Color(0xFF000000), blurRadius: 0, offset: Offset(0, -1)),
    Shadow(color: Color(0xFF5A4A2A), blurRadius: 0, offset: Offset(0, 1)),
  ];
}

/// كل النصوص العربية. الأرقام غربية (0-9) في كل مكان.
class S {
  const S._();
  static const appName = 'نقش';
  static const appNameLatin = 'Naqsh';
  static const tagline = 'ملصق الفيلم يدخل. أيقونة المجلد تخرج.';

  // الرئيسية
  static const homeNew = 'أيقونة جديدة';
  static const homeNewSub = 'اختر ملصقًا وقالب مجلد';
  static const homePrepared = 'الطبقات الجاهزة';
  static const homePreparedSub = 'ثلاث طبقات من إعدادك، بلا قص تلقائي';
  static const homeBatch = 'دفعة ملصقات';
  static const homeBatchSub = 'عدة ملصقات مرة واحدة';
  static const homeRemover = 'إزالة الخلفية';
  static const homeRemoverSub = 'على الجهاز، بدون رفع';
  static const homePresets = 'القوالب الجاهزة';
  static const homePresetsSub = 'إعدادات محفوظة';
  static const offlineNote =
      'الصور تُعالج على جهازك ولا تُرفع إلى أي خادم. القص عبر Google ML Kit عند توفّر خدمات جوجل، وإلا بالنموذج المدمج في التطبيق. لا حساب، لا إعلانات.';

  // النموذج
  static const modelReady =
      'إزالة الخلفية تعمل على الجهاز: Google ML Kit عند توفّر خدمات جوجل، أو النموذج المدمج بدونها.';
  static const modelMissing =
      'تعذّر تحميل النموذج المدمج في التطبيق. الأيقونة تُصنع بوضع «داخل المجلد» بدون قص.';
  static const modelDownloading =
      'النموذج لم يجهز بعد. الأيقونة تُصنع بوضع «داخل المجلد» بدون قص.';
  static const modelUnavailable =
      'تعذّر تشغيل نموذج إزالة الخلفية على هذا الجهاز. الأيقونة تُصنع بوضع «داخل المجلد» بدون قص.';
  static const modelDownload = 'تحميل النموذج';
  static const modelRecheck = 'تحقق مرة أخرى';

  // نتيجة القص (ما حدث فعلًا)
  static const segIdle = 'لم يُختر ملصق بعد.';
  static const segRunning = 'جارٍ إزالة الخلفية على الجهاز...';
  static const segOk = 'النموذج عمل وفصل الموضوع عن الخلفية.';
  static const segOkMlkit = 'تم فصل الموضوع عن الخلفية عبر Google ML Kit (خدمات جوجل على الجهاز).';
  static const segOkU2net = 'تم فصل الموضوع عن الخلفية بنموذج U²-Netp المدمج في التطبيق، بدون خدمات جوجل.';
  static const segOkModnet = 'تم فصل الموضوع عن الخلفية بنموذج MODNet المدمج في التطبيق، بدون خدمات جوجل.';
  static const segOkSelfie = 'تم فصل الموضوع عن الخلفية بنموذج MediaPipe Selfie المدمج في التطبيق، بدون خدمات جوجل.';
  static const segDownloading =
      'النموذج لم يجهز، فلم يُجرَ قص. المجلد يأخذ الملصق كاملًا.';
  static const segUnavailable =
      'تعذّر تشغيل النموذج على هذا الجهاز، فلم يُجرَ قص. المجلد يأخذ الملصق كاملًا.';
  static const segEmpty =
      'النموذج لم يجد موضوعًا واضحًا في الصورة، فلم يُجرَ قص. المجلد يأخذ الملصق كاملًا.';
  static const segFailed =
      'فشل النموذج في هذه الصورة، فلم يُجرَ قص. المجلد يأخذ الملصق كاملًا.';

  // الأوضاع
  static const modeAuto = 'تلقائي';
  static const modeMask = 'داخل المجلد';
  static const modeFeather = 'بارز بنعومة';
  static const modeCut = 'بارز بقص حاد';
  static const modeMaskHelp = 'الملصق يُقصّ على شكل المجلد، ولا شيء يخرج منه.';
  static const modeFeatherHelp = 'الموضوع يخرج فوق المجلد ويذوب بنعومة في سطحه.';
  static const modeCutHelp = 'الموضوع يخرج فوق المجلد وينتهي بحافته الحقيقية.';
  static const autoChose = 'اختار التطبيق: ';
  static const autoWhyNoCutout = 'لا يوجد قص، فاخترت «داخل المجلد».';
  static const autoWhyNotIsolated =
      'الصورة لا تسمح بقص واضح، فالمجلد يأخذ الملصق كاملًا.';
  static const autoWhyCrowd =
      'القص هنا هو المجموعة كلها كشكل واحد، فاخترت «بارز بنعومة». لو أردت أشخاصًا منفصلين فهذا لا يتوفر هنا.';
  static const autoWhyPerson = 'القص هنا للشخص المحدد في الصورة، فاخترت «بارز بقص حاد».';
  static const limitedByTitle =
      'القص يتوقف داخل شريط العنوان، فالجزء الذي تحته لا يظهر بارزًا. الوضع الناعم يخفي هذا الحد.';
  static const overrideNote = 'اخترت أنت: ';
  static const overrideNeedsCutout = 'هذا الوضع يحتاج قصًا ناجحًا ولا يوجد قص لهذه الصورة.';

  // الصورة والقالب
  static const tabImage = 'الصورة والقالب';
  static const tabMode = 'الوضع';
  static const tabShape = 'شكل المجلد';
  static const tabAdjust = 'الضبط';
  static const tabPresets = 'جاهزة';
  static const tabExport = 'التصدير';
  static const exportIcon = 'صدّر الأيقونة';
  static const exportFive = 'صدّر 5 ملفات';
  static const styleApplied = 'الأسلوب اتطبق على الفولدرات العادية.';
  static const brushNeedsCut = 'الفرشاة تحتاج قصًا أولًا. اختر ملصقًا، وإن لم يجد المحرك موضوعًا استخدم «ابقِي» للرسم فوق الصورة كاملة.';
  static const engineRan = 'اللي اشتغل فعلًا: ';
  static const logoBad = 'تعذّر قراءة الشعار. اختر صورة PNG.';
  static const templateCustom = 'قالبك';
  static const templateHelp = 'القالب صورة PNG بألفا حقيقية؛ الألفا وحدها هي شكل الفولدر.';
  static const pickPoster = 'اختيار ملصق أو صورة';
  static const changePoster = 'تغيير الصورة';
  static const posterNone = 'اختر ملصقًا لتبدأ.';
  static const templateTitle = 'قالب المجلد';
  static const importTemplate = 'قالبي (صورة PNG بخلفية شفافة)';
  static const importedName = 'قالبي';
  static const tplClassic = 'كلاسيكي';
  static const tplWide = 'عريض';
  static const tplRound = 'مستدير';
  static const tplFlat = 'مسطّح';
  static const templateBad = 'تعذّر قراءة القالب. اختر صورة PNG بخلفية شفافة.';
  static const posterBad = 'تعذّر قراءة الصورة. جرّب صورة أخرى.';

  // الشكل
  static const shapeRadius = 'استدارة الزوايا';
  static const shapeTab = 'عرض اللسان';
  static const shapeTabSide = 'موضع اللسان';
  static const shapeLeft = 'يسار';
  static const shapeCenter = 'وسط';
  static const shapeRight = 'يمين';
  static const shapeCustomNote =
      'هذا قالبك. شكله وسطحه الأمامي يُقاسان من الشفافية في الصورة نفسها، فلا يمكن تعديلهما هنا.';

  // الضبط
  static const adjPosX = 'الموضع أفقيًا';
  static const adjPosY = 'الموضع رأسيًا';
  static const adjScale = 'التكبير';
  static const adjFeather = 'عمق النعومة';
  static const adjReset = 'إعادة الضبط';
  static const adjFeatherOnly = 'النعومة تعمل في وضع «بارز بنعومة» فقط.';

  // القوالب الجاهزة
  static const presetSave = 'حفظ الإعدادات الحالية';
  static const presetName = 'اسم القالب الجاهز';
  static const presetApply = 'تطبيق';
  static const presetDelete = 'حذف';
  static const presetBuiltin = 'مدمج';
  static const presetSaved = 'تم الحفظ.';
  static const presetNamesTaken = 'الاسم مستخدم.';
  static const presetPunch = 'بارز وواضح';
  static const presetSoft = 'ناعم وهادئ';
  static const presetPlain = 'داخل المجلد فقط';
  static const presetClose = 'تكبير قريب';

  // التصدير
  static const exportSizes = 'المقاسات';
  static const export1024 = 'PNG مقاس 1024';
  static const export256 = 'PNG مقاس 256';
  static const exportIco = 'ملف ICO متعدد المقاسات';
  static const exportIcoSub = '16 و24 و32 و48 و64 و128 و256';
  static const exportButton = 'حفظ على الجهاز';
  static const exporting = 'جارٍ التصدير...';
  static const exportDone = 'تم الحفظ في: ';
  static const exportFail = 'تعذّر الحفظ. تأكد من وجود مساحة ثم أعد المحاولة.';
  static const previewTitle = 'معاينة بالمقاسات الحقيقية';
  static const exportNeedsPoster = 'اختر ملصقًا أولًا.';
  static const exportNone = 'اختر مقاسًا واحدًا على الأقل.';

  // الدفعة
  static const batchTitle = 'دفعة ملصقات';
  static const batchPick = 'اختيار عدة ملصقات';
  static const batchRun = 'ابدأ الدفعة';
  static const batchCancel = 'إيقاف';
  static const batchUses = 'تستخدم الدفعة القالب والوضع والضبط المختارة في شاشة الأيقونة.';
  static const batchWaiting = 'في الانتظار';
  static const batchDoing = 'جارٍ العمل';
  static const batchDone = 'تم';
  static const batchDoneNoCut = 'تم بدون قص: ';
  static const batchFail = 'فشل';
  static const batchStopped = 'تم الإيقاف.';
  static const batchFinished = 'انتهت الدفعة.';

  // إزالة الخلفية
  static const rmTitle = 'إزالة الخلفية';
  static const rmHelp = 'يفصل الموضوع عن الخلفية على جهازك، بدون رفع أي شيء.';
  static const rmSave = 'حفظ PNG شفاف';
  static const rmUse = 'استخدمها في أيقونة';
  static const rmNone = 'لا نتيجة قص لهذه الصورة، فلا شيء يُحفظ.';

  // عام
  static const back = 'رجوع';
  static const cancel = 'إلغاء';
  static const ok = 'حسنًا';
  static const save = 'حفظ';
  static const working = 'جارٍ العمل...';
}

/// مظهر التطبيق من القيم أعلاه.
ThemeData buildNaqshTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true, fontFamily: 'Cairo');
  return base.copyWith(
    scaffoldBackgroundColor: NC.ink,
    colorScheme: const ColorScheme.dark(
      primary: NC.gold,
      onPrimary: NC.goldInk,
      surface: NC.panel,
      onSurface: NC.text,
      secondary: NC.gold,
    ),
    textTheme: base.textTheme
        .apply(fontFamily: 'Cairo', bodyColor: NC.text, displayColor: NC.text),
    sliderTheme: const SliderThemeData(
      activeTrackColor: NC.gold,
      inactiveTrackColor: NC.tileHi,
      thumbColor: NC.gold,
      overlayColor: Color(0x00000000),
      trackHeight: 5,
    ),
    splashFactory: NoSplash.splashFactory,
  );
}

TextStyle ntext(double size, {Color color = NC.text, FontWeight w = FontWeight.w600, bool engraved = false}) =>
    TextStyle(
      fontSize: size,
      color: color,
      fontWeight: w,
      height: 1.35,
      shadows: engraved ? NShadow.engraved : null,
    );
