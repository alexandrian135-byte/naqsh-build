/// كل نصوص الواجهة بالعربية، من اليمين إلى اليسار.
///
/// لا كلمة إنجليزية واحدة في الواجهة. الأرقام غربية (0-9) في كل الشاشات،
/// وهذا الاختيار ثابت ولا يتغير بين شاشة وأخرى.
library;

class Ar {
  const Ar._();

  // الأدوات الست
  static const brush = 'الفرشاة';
  static const brushErase = 'مسح';
  static const brushRestore = 'إرجاع';
  static const brushSize = 'حجم الفرشاة';
  static const brushHardness = 'نعومة الحافة';
  static const undo = 'تراجع';
  static const redo = 'إعادة';

  static const shadow = 'الظل';
  static const shadowDistance = 'المسافة';
  static const shadowBlur = 'التمويه';
  static const shadowOpacity = 'الشفافية';
  static const shadowAngle = 'الاتجاه';
  static const shadowOnFolder = 'ظل المجلد';
  static const shadowOnPopout = 'ظل الجزء البارز';

  static const innerShadow = 'الظل الداخلي';
  static const innerShadowOn = 'تشغيل الظل الداخلي';

  static const gradient = 'التدرج';
  static const gradientFrom = 'بداية التدرج';
  static const gradientTo = 'نهاية التدرج';
  static const gradientStrength = 'قوة التدرج';

  static const blend = 'الدمج';
  static const blendNormal = 'عادي';
  static const blendMultiply = 'تضاعف';
  static const blendScreen = 'إضاءة';
  static const blendSoftLight = 'ضوء ناعم';
  static const blendOpacity = 'قوة الدمج';

  static const color = 'اللون';
  static const brightness = 'السطوع';
  static const contrast = 'التباين';
  static const saturation = 'التشبع';

  // الأوضاع
  static const modeMask = 'داخل المجلد';
  static const modePopoutFeather = 'بارز بنعومة';
  static const modePopoutCutout = 'بارز بقص حاد';
  static const modeAuto = 'تلقائي';

  /// سطر الوضع: يقول الحقيقة عن القص قبل أن يجربه.
  static const cutoutOneShape =
      'القص هنا هو المجموعة كلها كشكل واحد. لو أردت أشخاصًا منفصلين، امسحهم بالفرشاة.';
  static const cutoutPerSubject = 'القص هنا للشخص المحدد في الصورة.';
  static const cutoutNotIsolated =
      'الصورة لا تسمح بقص واضح، فالمجلد يأخذ الملصق كاملًا.';

  /// القص توقف داخل شريط العنوان: ما تحت العنوان لا يظهر بارزًا.
  static const cutoutLimitedByTitle =
      'القص يتوقف داخل شريط العنوان، فالجزء الذي تحت العنوان لا يظهر بارزًا. '
      'الوضع البارز الناعم هو الذي يخفي هذا الحد.';

  static const exportPng = 'حفظ';
  static const batch = 'دفعة واحدة';
  static const presets = 'القوالب';
}
