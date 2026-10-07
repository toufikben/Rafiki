// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'AnimAi';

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
  String get behaviorIdle => 'يرتاح';

  @override
  String get behaviorWalking => 'يمشي';

  @override
  String get behaviorRunning => 'يجري';

  @override
  String get behaviorSleeping => 'نائم';

  @override
  String get behaviorEating => 'يأكل';

  @override
  String get behaviorPlaying => 'يلعب';

  @override
  String get behaviorFollowingCursor => 'يتبع إصبعك';

  @override
  String get behaviorHiding => 'يختبئ';

  @override
  String get behaviorBegging => 'يطلب طعامًا';

  @override
  String get behaviorCelebrating => 'يحتفل';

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

  @override
  String reactionGreetWarmOne(Object name) {
    return 'يجري $name نحوك ويدلّك بنفسه.';
  }

  @override
  String reactionGreetWarmTwo(Object name) {
    return 'يصدر $name صوتًا فرحًا: لقد اشتقت إليك!';
  }

  @override
  String reactionGreetWarmThree(Object name) {
    return 'ينظر $name إليك بعينين تلمعان.';
  }

  @override
  String reactionGreetShyOne(Object name) {
    return 'يراقبك $name من قريب بحذر.';
  }

  @override
  String reactionGreetShyTwo(Object name) {
    return 'يحيّيك $name بصوت خافت.';
  }

  @override
  String reactionGreetShyThree(Object name) {
    return 'يقترب $name ببطء ليقول مرحبًا.';
  }

  @override
  String reactionIgnoredHungry(Object name) {
    return 'ينظر $name إلى وعاء الطعام ثم إليك.';
  }

  @override
  String reactionIgnoredWaiting(Object name) {
    return 'ينتظرك $name بهدوء.';
  }

  @override
  String reactionIgnoredTired(Object name) {
    return 'يتكور $name على نفسه وهو ينتظرك.';
  }

  @override
  String reactionIgnoredNudge(Object name) {
    return 'يدفع $name يدك برفق.';
  }

  @override
  String reactionFeedOne(Object name) {
    return 'لقد كان شهيًّا! يلحس $name أنفه.';
  }

  @override
  String reactionFeedTwo(Object name) {
    return 'يهدأ $name ويرتاح بعد الوجبة اللذيذة.';
  }

  @override
  String reactionFeedThree(Object name) {
    return 'يبدو على $name الرضا ويدفعك شكرًا.';
  }

  @override
  String reactionPlayOne(Object name) {
    return 'يقفز $name إلى الأمام مستعدًا للعب!';
  }

  @override
  String reactionPlayTwo(Object name) {
    return 'يقوم $name بقفزة صغيرة مرحة.';
  }

  @override
  String reactionPlayThree(Object name) {
    return 'يحدق $name في الهدف المتحرك بعين مركّزة.';
  }

  @override
  String reactionPetOne(Object name) {
    return 'يسترخي $name تحت يدك.';
  }

  @override
  String reactionPetTwo(Object name) {
    return 'يغلق $name عينيه ويستمتع باللمسة الناعمة.';
  }

  @override
  String reactionPetThree(Object name) {
    return 'يدنو $name أكثر: هذا ممتع.';
  }

  @override
  String reactionCleanOne(Object name) {
    return 'يشعر $name بالنظافة والفخر.';
  }

  @override
  String reactionCleanTwo(Object name) {
    return 'يهزّ $name جسده ويبدو نظيفًا لامعًا.';
  }

  @override
  String reactionDrinkOne(Object name) {
    return 'يشرب $name رشفة منعشة ويبدو أريح بال.';
  }

  @override
  String reactionDrinkTwo(Object name) {
    return 'يشرب $name الماء بسعادة.';
  }

  @override
  String reactionEvolvedOne(Object name) {
    return 'لقد كبر $name! انظر كم صار قويًّا.';
  }

  @override
  String reactionEvolvedTwo(Object name) {
    return 'يحتفل $name بخطوته الجديدة.';
  }

  @override
  String reactionIdleCheerful(Object name) {
    return 'يبدو $name مبتهجًا ومليئًا بالطاقة.';
  }

  @override
  String reactionIdleClose(Object name) {
    return 'يبقى $name قريبًا منك.';
  }

  @override
  String reactionLearned(Object name, Object action) {
    return 'يبدو $name أكثر حماسًا عندما تختار «$action».';
  }

  @override
  String get sleep => 'نوم';

  @override
  String reactionSleep(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name تتكور وتغمض عينيها… zzz',
        'other': '$name يتكور ويغمض عينيه… zzz',
      },
    );
    return '$_temp0';
  }

  @override
  String reactionStrokeOne(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name تميل نحو يدك وتهز ذيلها بسعادة.',
        'other': '$name يميل نحو يدك ويهز ذيله بسعادة.',
      },
    );
    return '$_temp0';
  }

  @override
  String reactionStrokeTwo(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name تغمض عينيها: المزيد من فضلك!',
        'other': '$name يغمض عينيه: المزيد من فضلك!',
      },
    );
    return '$_temp0';
  }

  @override
  String reactionRefuseFull(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name تشم الوعاء وتبتعد: «أنا شبعانة!»',
        'other': '$name يشم الوعاء ويبتعد: «أنا شبعان!»',
      },
    );
    return '$_temp0';
  }

  @override
  String reactionRefuseTired(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name تتثاءب: متعبة جداً للعب الآن… قيلولة أولاً؟',
        'other': '$name يتثاءب: متعب جداً للعب الآن… قيلولة أولاً؟',
      },
    );
    return '$_temp0';
  }

  @override
  String reactionRefuseClean(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name نظيفة ولامعة بالفعل!',
        'other': '$name نظيف ولامع بالفعل!',
      },
    );
    return '$_temp0';
  }

  @override
  String reactionRefuseNotThirsty(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name ترشف رشفة واحدة بأدب وتبتعد.',
        'other': '$name يرشف رشفة واحدة بأدب ويبتعد.',
      },
    );
    return '$_temp0';
  }

  @override
  String reactionRefuseNotTired(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name متحمسة جداً للنوم — هيا نلعب!',
        'other': '$name متحمس جداً للنوم — هيا نلعب!',
      },
    );
    return '$_temp0';
  }

  @override
  String xpGained(int xp) {
    return '+$xp خبرة';
  }

  @override
  String get stageBaby => 'رضيع';

  @override
  String get stageChild => 'صغير';

  @override
  String get stageTeen => 'يافع';

  @override
  String get stageAdult => 'بالغ';

  @override
  String levelProgress(Object stage, int xp, int next) {
    return '$stage · $xp/$next خبرة';
  }

  @override
  String levelMax(Object stage) {
    return '$stage · اكتمل النمو';
  }

  @override
  String evolvedTitle(Object name, Object stage, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': '$name أصبحت $stage!',
        'other': '$name أصبح $stage!',
      },
    );
    return '$_temp0';
  }

  @override
  String get asleepTapToWake => 'نائم… المس للإيقاظ';
}
