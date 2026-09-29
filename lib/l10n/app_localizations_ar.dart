// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'رفيق';

  @override
  String get chooseCompanion => 'اختر رفيقك';

  @override
  String get giveName => 'أعطه اسماً...';

  @override
  String get petName => 'اسم الرفيق';

  @override
  String get nameRequired => 'من فضلك اختر اسمًا لرفيقك';

  @override
  String get start => 'ابدأ';

  @override
  String get feed => 'إطعام';

  @override
  String get play => 'لعب';

  @override
  String get pet => 'لمس';

  @override
  String get clean => 'تنظيف';

  @override
  String get drink => 'شرب';

  @override
  String get settings => 'الإعدادات';

  @override
  String get language => 'اللغة';

  @override
  String get languageSystem => 'لغة النظام';

  @override
  String get soundEffects => 'المؤثرات الصوتية';

  @override
  String get soundEffectsDesc => 'تشغيل أصوات الرفيق عند التفاعل';

  @override
  String get floatingPet => 'الحيوان العائم';

  @override
  String get floatingPetDesc => 'أظهر رفيقك فوق التطبيقات الأخرى';

  @override
  String get floatingPetPermission => 'مطلوب إذن لعرض الرفيق العائم';

  @override
  String get deleteAllData => 'حذف جميع البيانات';

  @override
  String get deleteAllDataDesc =>
      'هذا يحذف الرفيق المحلي ولا يمكن التراجع عنه.';

  @override
  String get deleteWarning => 'لا يمكن التراجع';

  @override
  String get privacyPolicy => 'سياسة الخصوصية';

  @override
  String get privacyDescription => 'جميع البيانات على جهازك';

  @override
  String get version => 'الإصدار';

  @override
  String get diagnostics => 'التشخيص';

  @override
  String get diagnosticsDesc => 'تقرير محلي قابل للنسخ لتبليغ الأخطاء';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get close => 'إغلاق';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get confirmDelete => 'حذف كل شيء؟';

  @override
  String get confirmDeleteBody => 'سيتم حذف رفيقك وجميع الذكريات نهائياً.';

  @override
  String missesYou(Object name) {
    return '$name يشتاق إليك';
  }

  @override
  String get comeBackSoon => 'عد قريباً، سأنتظرك';

  @override
  String grewUp(Object name) {
    return '$name كبر!';
  }

  @override
  String get lookHowBig => 'انظر كم أصبح كبيراً';

  @override
  String get chatLocally => 'دردشة محلية';

  @override
  String get manualTestControls => 'أدوات اختبار يدوية';

  @override
  String get localPetChat => 'دردشة الرفيق المحلية';

  @override
  String get chatHint => 'حدث رفيقك...';

  @override
  String get chatEmpty => 'قل مرحبًا لرفيقك لتبدأ.';

  @override
  String get sendMessage => 'إرسال الرسالة';

  @override
  String get stopResponse => 'إيقاف الرد';

  @override
  String get hudLoading => 'جارٍ التحميل';

  @override
  String get hudFallbackActive => 'النسخة الاحتياطية مفعّلة';

  @override
  String get hudPrototypeReady => 'النموذج الأولي جاهز';

  @override
  String get hudUnknown => 'غير معروف';

  @override
  String get localAiModel => 'نموذج الذكاء الاصطناعي المحلي';

  @override
  String get fastGpuInference => 'استنتاج سريع على المعالج الرسومي';

  @override
  String get fastGpuInferenceDesc =>
      'يستخدم المعالج الرسومي عند دعمه؛ قد يتعطل مع بعض بطاقات الرسوم. يُطبَّق بدءًا من الرسالة التالية.';

  @override
  String get activeModel => 'النموذج النشط';

  @override
  String get none => 'لا شيء';

  @override
  String get unavailable => 'غير متاح';

  @override
  String get installedModels => 'النماذج المثبّتة';

  @override
  String get noModelInstalled => 'لا يوجد نموذج محلي مثبّت.';

  @override
  String get modelStorageUsed => 'المساحة المستخدمة للنماذج';

  @override
  String get chooseLocalModel => 'اختر ملف .litertlm محليًا';

  @override
  String get installLocalFile => 'تثبيت ملف محلي';

  @override
  String get modelUrl => 'رابط النموذج';

  @override
  String get linkModel => 'ربط';

  @override
  String get download => 'تنزيل';

  @override
  String get downloadAndInstall => 'تنزيل وتثبيت';

  @override
  String get cancelInstallation => 'إلغاء التثبيت';

  @override
  String get confirmModelDownload => 'تأكيد تنزيل النموذج';

  @override
  String get estimatedDownloadSize => 'حجم التنزيل المتوقع';

  @override
  String get unknownDownloadSize =>
      'غير معروف (الخادم لم يقدّم Content-Length)';

  @override
  String get deleteModel => 'حذف النموذج';

  @override
  String get sharedModelVault =>
      'خزنة النماذج المشتركة (تبقى بعد إعادة تثبيت التطبيق)';

  @override
  String get saveSharedCopy => 'حفظ نسخة مشتركة (تبقى بعد إعادة التثبيت)';

  @override
  String get deleteVaultCopy => 'حذف نسخة الخزنة';

  @override
  String get vaultEmpty => 'الخزنة فارغة.';

  @override
  String get vaultExportNote =>
      'تبقى النسخ المصدَّرة في Download/RafiqModels. أندرويد لا يحذف شيئاً من هناك عند إزالة التثبيت — احذف النسخ صراحة عند الحاجة.';

  @override
  String get vaultReinstallHint =>
      'بعد إعادة التثبيت اربط نسخة بدل تنزيلها من جديد.';

  @override
  String get copyReport => 'نسخ التقرير';

  @override
  String get copyFullReport => 'نسخ التقرير الكامل';

  @override
  String get clear => 'مسح';

  @override
  String get diagnosticsCleared => 'تم مسح بيانات التشخيص.';

  @override
  String get diagnosticsCopied => 'تم نسخ التقرير — أرسله للمطوّر.';

  @override
  String get diagnosticsBuild => 'البناء';

  @override
  String get diagnosticsModel => 'النموذج';

  @override
  String get lastFrameworkError => 'آخر خطأ في إطار العمل';

  @override
  String get diagnosticsIntro =>
      'انسخ هذا التقرير بعد إعادة إنتاج الخطأ وأرسله للمطوّر.';

  @override
  String diagnosticsEvents(Object count) {
    return 'الأحداث ($count)';
  }

  @override
  String get localAiModelDesc =>
      'ثبّت نموذج ‎.litertlm تختاره؛ لا يُنزَّل شيء تلقائياً';

  @override
  String get modelDialogIntro =>
      'تبقى النماذج على هذا الجهاز. اختر ملفاً محلياً أو رابطاً بشكل صريح لتثبيته.';

  @override
  String storageLine(Object value) {
    return 'التخزين: $value';
  }

  @override
  String storageSummary(Object count, Object size) {
    return '$size ميغابايت في $count ملف';
  }

  @override
  String activeModelLine(Object model) {
    return 'النموذج النشط: $model';
  }

  @override
  String recommendedDefault(Object label, Object size) {
    return 'الافتراضي الموصى به (الأفضل جودة): $label (حوالي $size ميغابايت). لا يُرفق أي نموذج ولا يُنزَّل تلقائياً؛ تحقّق من رخصة أي ملف تثبّته.';
  }

  @override
  String get oneTapDownloadsNote =>
      'تنزيلات موثّقة بنقرة واحدة (تنطبق نفس نافذة التأكيد وتنبيه الواي فاي):';

  @override
  String get modelDiskWarning =>
      'قد تستخدم النماذج الكبيرة مساحة كبيرة وبيانات هاتف. يُنصح باستخدام الواي فاي.';

  @override
  String get confirmDownloadBody =>
      'هذا الإجراء ينزّل بيانات النموذج إلى هذا الجهاز. يُنصح بالواي فاي؛ قد تُستخدم بيانات هاتف ومساحة تخزين إضافية.';

  @override
  String get defaultModelFile => 'نموذج LiteRT-LM';

  @override
  String progressPercent(Object percent) {
    return 'التقدّم: $percent٪';
  }

  @override
  String get onboardingPrivacyNote =>
      'الخصوصية: جميع البيانات تبقى على جهازك. اقرأ سياسة الخصوصية والشروط.';

  @override
  String get speciesCat => 'قط';

  @override
  String get speciesDog => 'كلب';

  @override
  String get speciesBunny => 'أرنب';

  @override
  String chooseSpecies(Object name) {
    return 'اختر $name';
  }

  @override
  String get chatOfflineNote =>
      'على الجهاز فقط. يعمل بلا إنترنت؛ تتحسّن الردود عند تثبيت نموذج محلي من الإعدادات.';

  @override
  String statPercent(Object percent) {
    return '$percent بالمئة';
  }

  @override
  String hudMood(Object mood) {
    return 'المزاج: $mood';
  }

  @override
  String hudMotion(Object motion) {
    return 'الحركة: $motion';
  }

  @override
  String hud3d(Object status) {
    return 'ثلاثي الأبعاد: $status';
  }

  @override
  String get renderer2d => 'راسم ثنائي الأبعاد';

  @override
  String get moodNeutral => 'محايد';

  @override
  String get moodHappy => 'سعيد';

  @override
  String get moodExcited => 'متحمّس';

  @override
  String get moodSad => 'حزين';

  @override
  String get moodSleepy => 'نعسان';

  @override
  String get moodHungry => 'جائع';

  @override
  String get moodLonely => 'وحيد';

  @override
  String get moodStressed => 'متوتر';

  @override
  String remarkHungry(Object name) {
    return '$name ينظر إلى الوعاء الفارغ: هل صار وقت العشاء؟';
  }

  @override
  String remarkThirsty(Object name) {
    return '$name يلهث بهدوء: قليلاً من الماء من فضلك.';
  }

  @override
  String remarkTired(Object name) {
    return '$name يتثاءب: خمس دقائق من النوم ثم أعود نشيطاً.';
  }

  @override
  String remarkLonely(Object name) {
    return '$name يقترب منك: لقد تركتني وحيداً مدة طويلة.';
  }

  @override
  String remarkPlayful(Object name) {
    return '$name يقفز في مكانه: لنلعب معاً!';
  }

  @override
  String remarkContent(Object name) {
    return '$name سعيد لمجرد الجلوس بجانبك.';
  }

  @override
  String remarkJokeOne(Object name) {
    return '$name يقول: لماذا يخاف الكلب من الحاسوب؟ لأنه مليء بالفئران!';
  }

  @override
  String remarkJokeTwo(Object name) {
    return '$name يقول: ماذا قال القلم للورقة؟ سامحني فأنا لا أتوقف عن الكتابة!';
  }

  @override
  String remarkJokeThree(Object name) {
    return '$name يقول: لماذا ينام الليل مبكراً؟ لأنه أنهى واجباته!';
  }

  @override
  String remarkJokeFour(Object name) {
    return '$name يقول: ما الذي يمشي بلا أرجل؟ المطر... وأنا أكره أن ابتلله!';
  }
}
