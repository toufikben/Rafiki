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
      'هذا يحذف الرفيق والمحادثة وكل ما حُفظ معهما، بما في ذلك الإعدادات. ولا يمكن التراجع عنه.';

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
  String get lastAsyncError => 'آخر خطأ غير مُلتقط غير متزامن';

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
  String noticeEventFollowUp(Object name, Object event) {
    return '$name تذكّر: قلت لي عن $event. كيف مرّ؟';
  }

  @override
  String noticeWelcomeBack(Object name, int days) {
    return '$name عدّ الأيام: غبت $days يوماً.';
  }

  @override
  String noticeLowMood(Object name) {
    return '$name يقترب بهدوء: أمس كان ثقيلاً… وأنا هنا اليوم أيضاً.';
  }

  @override
  String noticeWater(Object name, int count) {
    return '$name يدفع الكأس نحوك: شربت $count أكواب ماء اليوم. كأس أخرى؟';
  }

  @override
  String noticeSteps(Object name, int count) {
    return '$name ينظر إليك بفخر: مشيت $count خطوة اليوم.';
  }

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
  String get moreLettersDesc =>
      'رسائل حفظها لك الحيوان، مغلقة لمدة ثلاثين يوماً.';

  @override
  String get moreShowTellDesc => 'صورة بكلمة اخترتها. تبقى على هذا الهاتف.';

  @override
  String get showTellTitle => 'أرني وأخبرني';

  @override
  String get showTellIntro =>
      'التقط صورة وقل للحيوان ما الذي فيها. الحيوان يكرر كلمتك. لا ينظر إلى الصورة ولا يخمن ما بداخلها.';

  @override
  String get showTellTake => 'التقط صورة';

  @override
  String get showTellPick => 'ماذا أريتَه؟';

  @override
  String get showTellMissing => 'هذه الصورة لم تعد على الهاتف.';

  @override
  String get showTellPast => 'الصور التي أريتَها';

  @override
  String get showTellEmpty => 'لم تُعرض صور بعد.';

  @override
  String get showTellFunny => 'مضحك';

  @override
  String get showTellHappy => 'سعيد';

  @override
  String get showTellSad => 'حزين';

  @override
  String get showTellSoft => 'ناعم';

  @override
  String get showTellLoud => 'عالٍ';

  @override
  String get showTellQuiet => 'هادئ';

  @override
  String get showTellPetFunny => 'أريتني شيئاً مضحكاً. شكراً لأنك أخبرتني.';

  @override
  String get showTellPetHappy => 'أريتني شيئاً سعيداً. شكراً لأنك أخبرتني.';

  @override
  String get showTellPetSad => 'أريتني شيئاً حزيناً. شكراً لأنك أخبرتني.';

  @override
  String get showTellPetSoft => 'أريتني شيئاً ناعماً. شكراً لأنك أخبرتني.';

  @override
  String get showTellPetLoud => 'أريتني شيئاً عالياً. شكراً لأنك أخبرتني.';

  @override
  String get showTellPetQuiet => 'أريتني شيئاً هادئاً. شكراً لأنك أخبرتني.';

  @override
  String get lettersTitle => 'الرسائل';

  @override
  String get lettersIntro =>
      'مرة كل شهر يكتب لك الحيوان ما أخبرته به. يبقي الرسالة مغلقة ثلاثين يوماً ثم يمكنك قراءتها. لا يضاف شيء إلى كلماتك.';

  @override
  String get lettersEmpty =>
      'لا توجد رسائل بعد. أخبر الحيوان بشيء ثم عد بعد شهر.';

  @override
  String lettersWrittenOn(Object date) {
    return 'كُتبت في $date';
  }

  @override
  String lettersSealed(Object days) {
    return 'مغلقة لمدة $days يوماً أخرى';
  }

  @override
  String get moreGrowingDesc => 'اعرض المراحل الخمس والأيام الحقيقية بينها.';

  @override
  String get growingTitle => 'الكبر';

  @override
  String growingAge(Object days) {
    return '$days يوماً معاً';
  }

  @override
  String get growingNoPet => 'لا يوجد حيوان بعد.';

  @override
  String get growingIntro =>
      'الكبر يحتاج أياماً حقيقية غير العناية. لكل مرحلة وقتها وعدد أيامها. لا شيء هنا هدف يجب تحقيقه.';

  @override
  String growingInDays(Object days) {
    return 'حوالي $days يوماً أخرى';
  }

  @override
  String growingXpLeft(int xp) {
    return 'باقي $xp خبرة';
  }

  @override
  String get stageElder => 'مخضرم';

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

  @override
  String get statFood => 'الشبع';

  @override
  String get statWater => 'الماء';

  @override
  String get statEnergy => 'الطاقة';

  @override
  String get statHappy => 'السعادة';

  @override
  String get statClean => 'النظافة';

  @override
  String get statLove => 'الحب';

  @override
  String get statCalm => 'الهدوء';

  @override
  String petSemantics(Object name, Object behavior) {
    return '$name الآن $behavior';
  }

  @override
  String statSemantics(Object label, int percent) {
    return '$label $percent بالمئة';
  }

  @override
  String get dragHint => 'تلميح: اسحب الطعام أو الماء إلى رفيقك';

  @override
  String chatTitle(Object name) {
    return 'دردشة مع $name';
  }

  @override
  String chatTyping(Object name) {
    return '$name يكتب…';
  }

  @override
  String get chatListening => 'أستمع… تكلم الآن';

  @override
  String get chatMic => 'تحدث إلى رفيقك';

  @override
  String get chatSpeakReplies => 'قراءة الردود بصوت';

  @override
  String get chatClearMemory => 'مسح الذاكرة';

  @override
  String get chatClearConfirm => 'سينسى رفيقك المحادثة وكل ما تعلمه عنك.';

  @override
  String get chatSuggestHowAreYou => 'كيف حالك؟';

  @override
  String get chatSuggestJoke => 'احكِ لي نكتة';

  @override
  String get chatSuggestHungry => 'هل أنت جائع؟';

  @override
  String get chatSuggestLove => 'أحبك!';

  @override
  String get chatBasicBrain =>
      'العقل الأساسي: ردود بسيطة. ثبّت عقلاً ذكياً لمحادثات حقيقية.';

  @override
  String get chatInstallBrain => 'احصل على العقل الذكي';

  @override
  String get morePlaySection => 'اللعب';

  @override
  String get moreMemoryDesc =>
      'اعثر على ستة أزواج. لا وقت، لا نقاط، ولا شيء تخسره.';

  @override
  String get memoryTitle => 'أزواج متشابهة';

  @override
  String memoryProgress(Object found, Object total) {
    return 'الأزواج التي وجدتها: $found من $total';
  }

  @override
  String get memoryDone => 'وجدت كل الأزواج!';

  @override
  String get memoryAgain => 'العب مرة أخرى';

  @override
  String get chatWeeklyMemoryTitle => 'ما تذكرته هذا الأسبوع';

  @override
  String get chatWeeklyMemoryEmpty => 'لا شيء جديد هذا الأسبوع.';

  @override
  String get chatMemoryTitle => 'ما أتذكره';

  @override
  String get chatMemoryEmpty =>
      'لا شيء بعد. أخبرني باسمك وبما تحب وبما ينتظرك!';

  @override
  String get memoryKindName => 'اسمك';

  @override
  String get memoryKindLikes => 'تحب';

  @override
  String get memoryKindDislikes => 'لا تحب';

  @override
  String get memoryKindEvent => 'قادم';

  @override
  String get memoryKindBirthday => 'عيد ميلادك';

  @override
  String get micUnavailable => 'التعرف على الكلام غير متاح على هذا الهاتف.';

  @override
  String notifHungryTitle(Object name) {
    return '$name جائع';
  }

  @override
  String notifThirstyTitle(Object name) {
    return '$name عطشان';
  }

  @override
  String notifTiredBody(Object name) {
    return '$name يحب بعض الدلال قبل النوم.';
  }

  @override
  String get notifAskTitle => 'نبقى على تواصل؟';

  @override
  String get notifAskBody =>
      'يستطيع رفيقك إرسال تنبيه لطيف عندما يجوع أو يشتاق إليك. أبداً ليلاً.';

  @override
  String get allow => 'سماح';

  @override
  String get notNow => 'ليس الآن';

  @override
  String get rewardTreat => 'مكافأة ذهبية';

  @override
  String get rewardTreatDesc =>
      'شاهد فيديو قصيراً لتقديم مكافأة ذهبية (+سعادة، +خبرة)';

  @override
  String get brainTitle => 'عقل الرفيق';

  @override
  String get brainSubtitle =>
      'امنح رفيقك عقلاً أذكى على جهازك لمحادثات حقيقية ونكات من تأليفه. كل شيء يبقى على هاتفك.';

  @override
  String brainCurrent(Object name) {
    return 'العقل الحالي: $name';
  }

  @override
  String get brainBasic => 'أساسي (مدمج)';

  @override
  String get tierLight => 'خفيف';

  @override
  String get tierSmart => 'ذكي · موصى به';

  @override
  String get tierGenius => 'عبقري';

  @override
  String brainSize(int mb, int ram) {
    return '$mb م.ب · يحتاج $ram ج.ب ذاكرة';
  }

  @override
  String get brainInstall => 'تثبيت';

  @override
  String get brainInstalled => 'مثبّت';

  @override
  String get brainUseThis => 'استخدم هذا الدماغ';

  @override
  String get brainSwitching => 'جارٍ تبديل الدماغ…';

  @override
  String get brainActive => 'نشط';

  @override
  String get brainVerifying => 'جارٍ التحقق من الملف…';

  @override
  String brainDownloading(int percent) {
    return 'جارٍ التنزيل… $percent٪';
  }

  @override
  String brainConfirmTitle(Object name) {
    return 'تنزيل $name؟';
  }

  @override
  String brainConfirmBody(int mb) {
    return 'حوالي $mb م.ب. استخدم الواي فاي إن أمكن. يتم التحقق من الملف بعد التنزيل ولا يُرسل أي شيء.';
  }

  @override
  String get brainDeleteConfirm => 'حذف هذا العقل من الهاتف؟';

  @override
  String get brainAdvanced => 'خيارات متقدمة';

  @override
  String get errNoInternet =>
      'لا يوجد اتصال بالإنترنت. حاول مجدداً عند الاتصال.';

  @override
  String get errIntegrity => 'الملف المنزّل تالف وتم حذفه. حاول مرة أخرى.';

  @override
  String get errGeneric => 'حدث خطأ ما. حاول مرة أخرى.';

  @override
  String get renamePet => 'تغيير اسم الرفيق';

  @override
  String get save => 'حفظ';

  @override
  String get premiumTitle => 'AnimAi+';

  @override
  String get premiumSubtitle =>
      'بلا إعلانات، والدماغ المنزَّل، والخزانة كاملة.';

  @override
  String get premiumLifetime => 'مدى الحياة';

  @override
  String get premiumMonthly => 'شهري';

  @override
  String get premiumRestore => 'استعادة المشتريات';

  @override
  String get premiumActive => 'AnimAi+ مفعّل. شكراً لك!';

  @override
  String get premiumUnavailable => 'المتجر غير متاح حالياً.';

  @override
  String get premiumNoProducts =>
      'المتجر متاح، لكن هذه النسخة لا تعرض أي خطة للشراء بعد. لن يُخصم منك شيء، وكل ما يفعله التطبيق مجاناً يبقى يعمل.';

  @override
  String get notifications => 'تذكيرات الرعاية';

  @override
  String get notificationsDesc => 'تنبيه لطيف عندما يحتاجك رفيقك. أبداً ليلاً.';

  @override
  String get ramadanMode => 'وضع رمضان';

  @override
  String get ramadanModeDesc => 'زينة الفوانيس وتذكير الإفطار مع رفيقك.';

  @override
  String get windowRain => 'مطر على النافذة';

  @override
  String get windowRainDesc =>
      'قطرات تسيل على الزجاج. أنت تختاره، والتطبيق لا يخمّن الطقس أبداً.';

  @override
  String get privacyChoices => 'خيارات الخصوصية';

  @override
  String get genderMale => 'ذكر';

  @override
  String get genderFemale => 'أنثى';

  @override
  String get legalTitle => 'الخصوصية والشروط';

  @override
  String get legalOnDeviceTitle => 'ما يبقى على هاتفك';

  @override
  String get legalOnDeviceBody =>
      'رفيقك وعاداته المتعلَّمة وسجل محادثاتك وما يتذكره عنك تُحفظ على هذا الجهاز فقط ولا تُرفع أبداً. المحادثات مع العقل الذكي تعمل بالكامل على هاتفك.';

  @override
  String get legalVoiceTitle => 'الصوت';

  @override
  String get legalVoiceBody =>
      'عند الضغط على الميكروفون، تحوّل خدمة التعرف على الكلام في هاتفك صوتك إلى نص. حسب هاتفك قد تعالج هذه الخدمة الصوت على الجهاز أو ترسله إلى مزوّدها.';

  @override
  String get legalAdsTitle => 'الإعلانات والمشتريات';

  @override
  String get legalAdsBody =>
      'مقاطع الفيديو الاختيارية ذات المكافأة يقدمها Google AdMob الذي قد يستخدم معرّف الإعلانات في جهازك. نطلب موافقتك حيث يفرض القانون ذلك، والإعلانات آمنة للعائلة وغير مخصصة، وAnimAi+ يزيلها. المشتريات تتم عبر Google Play.';

  @override
  String get legalModelsTitle => 'تنزيل العقل الذكي';

  @override
  String get legalModelsBody =>
      'لا يُنزَّل أي نموذج إلا عند الضغط على تثبيت، من Hugging Face، ويُتحقق منه بمطابقة بصمته المنشورة قبل الاستخدام. لكل نموذج ترخيصه الخاص ويظهر قبل التنزيل.';

  @override
  String get legalDeleteTitle => 'حذف بياناتك';

  @override
  String get legalDeleteBody =>
      'الإعدادات › حذف جميع البيانات يزيل رفيقك وسجل المحادثات وكل ما يتذكره. تُحذف العقول المثبتة من صفحة عقل الرفيق.';

  @override
  String get legalTermsTitle => 'الشروط';

  @override
  String get legalTermsBody =>
      'AnimAi رفيق للمتعة والعافية. لا يقدم نصائح طبية أو قانونية أو مالية أو طارئة.';

  @override
  String get dailyTitle => 'يومي';

  @override
  String get dailySubtitle => 'عادات صغيرة تتشاركها مع رفيقك.';

  @override
  String get waterTitle => 'الماء';

  @override
  String waterProgress(int count, int goal) {
    return '$count من $goal أكواب اليوم';
  }

  @override
  String get waterDrank => 'شربت كوباً';

  @override
  String waterPetDrinks(Object name) {
    return '$name يشرب معك! 💧';
  }

  @override
  String get moodTitle => 'كيف تشعر اليوم؟';

  @override
  String get moodWeek => 'هذا الأسبوع';

  @override
  String moodReplyGreat(Object name) {
    return '$name يدور فرحاً معك!';
  }

  @override
  String moodReplyOk(Object name) {
    return '$name يجلس بجانبك. اليوم الهادئ يوم جميل.';
  }

  @override
  String moodReplyLow(Object name) {
    return '$name يقترب ويحضنك. أنا هنا من أجلك. 💛';
  }

  @override
  String get focusTitle => 'ركّز مع رفيقك';

  @override
  String get focusDesc =>
      'ينام رفيقك بجانبك بينما تدرس أو تعمل. ابقَ في التطبيق حتى ينتهي المؤقت.';

  @override
  String focusStart(int minutes) {
    return 'ابدأ $minutes دقيقة';
  }

  @override
  String get focusStop => 'استسلام';

  @override
  String focusDone(Object name) {
    return 'أحسنت! $name فخور بك.';
  }

  @override
  String focusBroken(Object name) {
    return 'غادرت مبكراً… استيقظ $name وحيداً.';
  }

  @override
  String focusSessions(int count) {
    return '$count جلسات تركيز مكتملة';
  }

  @override
  String get bedtimeTitle => 'وقت النوم';

  @override
  String get bedtimeDesc => 'يذكّرك رفيقك بترك الهاتف والنوم.';

  @override
  String get bedtimeOff => 'متوقف';

  @override
  String bedtimeNotifTitle(Object name) {
    return '$name بدأ ينعس';
  }

  @override
  String get bedtimeNotifBody => 'حان وقت الراحة. اترك الهاتف ونم جيداً! 🌙';

  @override
  String get ramadanTitle => 'رمضان';

  @override
  String get ramadanGreeting => 'رمضان كريم!';

  @override
  String get ramadanSuhoor => 'تذكير السحور';

  @override
  String get ramadanIftar => 'تذكير الإفطار';

  @override
  String ramadanSuhoorNotif(Object name) {
    return '$name: حان وقت السحور! 🌙';
  }

  @override
  String ramadanIftarNotif(Object name) {
    return '$name: حان وقت الإفطار، صحتين! 🏮';
  }

  @override
  String get setTime => 'اختر الوقت';

  @override
  String get stepsTitle => 'نزهات معاً';

  @override
  String get stepsDesc =>
      'كل 1000 خطوة تمشيها هي نزهة مع رفيقك. يستخدم مستشعر الخطوات في الهاتف.';

  @override
  String stepsProgress(int steps, int walks) {
    return '$steps خطوة اليوم · $walks نزهات';
  }

  @override
  String get stepsEnable => 'احسب نزهاتي';

  @override
  String stepsWalkEarned(Object name) {
    return 'نزهة مع $name! 🐾';
  }

  @override
  String get stepsPermissionDenied => 'احتساب الخطوات يحتاج إذن النشاط البدني.';

  @override
  String get supportTitle => 'لست وحدك';

  @override
  String get supportSubtitle => 'أشخاص يمكنهم المساعدة الآن';

  @override
  String supportIntro(Object name) {
    return 'ما تشعر به مهم، وأنت مهم جداً. $name هنا بجانبك، لكن الإنسان يستطيع أن يساعدك بطرق لا يقدر عليها حيوان صغير. تواصل من فضلك مع شخص تثق به، أو مع أحد هذه الأرقام.';
  }

  @override
  String supportEmergency(Object number) {
    return 'إذا كنت قد تؤذي نفسك أو كنت في خطر الآن، اتصل بالرقم $number.';
  }

  @override
  String supportCall(Object number) {
    return 'اتصل بـ $number';
  }

  @override
  String get supportDirectory => 'ابحث عن خط مساعدة مجاني في بلدك';

  @override
  String get supportTrusted =>
      'يمكنك أيضاً أن تتصل بصديق أو أحد أفراد عائلتك أو تراسله وتقول ببساطة: لست بخير، هل يمكننا أن نتحدث؟';

  @override
  String supportDisclaimer(Object name) {
    return '$name للرفقة والمرح، وهذا التطبيق ليس طبيباً ولا معالجاً نفسياً، ولا يغني عن المساعدة المتخصصة.';
  }

  @override
  String get supportCardText => 'أنا هنا معك. هل تريد بعض المساعدة؟';

  @override
  String get supportGetHelp => 'اطلب الدعم';

  @override
  String crisisReplyDanger(Object name) {
    return 'شكراً لأنك أخبرتني. أنت مهم جداً بالنسبة لي. أنا مجرد حيوان صغير ولا أستطيع حمايتك كما يستطيع إنسان، لذلك تحدث من فضلك مع شخص الآن. فتحت لك صفحة فيها من يستطيع المساعدة، و$name هنا بجانبك دائماً. 💛';
  }

  @override
  String crisisReplyDistress(Object name) {
    return 'يبدو هذا ثقيلاً جداً. $name هنا بجانبك. هل تريد أن نتنفس معاً دقيقة، أو تحكي لي ما حدث؟';
  }

  @override
  String get calmTitle => 'لنهدأ معاً';

  @override
  String get calmNow => 'أشعر بالقلق الآن';

  @override
  String calmNowDesc(Object name) {
    return 'تنفّس مع $name أو عُد إلى اللحظة الحاضرة، في دقيقة واحدة.';
  }

  @override
  String breathTitle(Object name) {
    return 'تنفّس مع $name';
  }

  @override
  String get breathSubtitle => 'التنفس البطيء يهدّئ الجسم في دقيقة تقريباً';

  @override
  String get breathShort => 'لنتنفس';

  @override
  String get breathIn => 'شهيق';

  @override
  String get breathHold => 'احبس';

  @override
  String get breathOut => 'زفير';

  @override
  String get breathCalm => 'هدوء (4·6)';

  @override
  String get breathBox => 'مربع (4·4·4·4)';

  @override
  String get breath478 => 'نوم (4·7·8)';

  @override
  String get breathReady => 'جاهز عندما تكون جاهزاً';

  @override
  String get breathStart => 'ابدأ';

  @override
  String get breathStop => 'توقف';

  @override
  String breathCycle(int current, int total) {
    return 'النَّفَس $current من $total';
  }

  @override
  String breathDone(Object name) {
    return 'أحسنت. أنتما الآن أهدأ، أنت و$name.';
  }

  @override
  String get groundTitle => 'هنا والآن';

  @override
  String get groundSubtitle => '5-4-3-2-1: أعِد ذهنك إلى المكان الذي أنت فيه';

  @override
  String get groundSee => 'اذكر 5 أشياء تراها';

  @override
  String get groundTouch => 'اذكر 4 أشياء يمكنك لمسها';

  @override
  String get groundHear => 'اذكر 3 أشياء تسمعها';

  @override
  String get groundSmell => 'اذكر شيئين يمكنك شمّهما';

  @override
  String get groundTaste => 'اذكر شيئاً واحداً تتذوقه';

  @override
  String groundTapHint(Object name) {
    return 'قل كل واحد في سرّك واضغط على بصمة، و$name معك في العدّ.';
  }

  @override
  String groundDone(Object name) {
    return 'أنت هنا الآن مع $name. أحسنت.';
  }

  @override
  String tasksTitle(Object name) {
    return 'اليوم مع $name';
  }

  @override
  String get tasksEmpty => 'لا مهام بعد. أضف شيئاً صغيراً لليوم.';

  @override
  String get tasksHint => 'أضف مهمة صغيرة…';

  @override
  String taskDoneCheer(Object name) {
    return 'أحسنت! $name في غاية الفخر بك! +5 XP';
  }

  @override
  String taskAdded(Object what) {
    return 'أضفتها إلى قائمة اليوم: $what ✅';
  }

  @override
  String get actionFailed =>
      'أردت أن أفعلها لكن حدث خطأ ما. اطلبها مني مرة أخرى؟';

  @override
  String get remindersTitle => 'التذكيرات';

  @override
  String get remindersHowTo =>
      'نصيحة: في الدردشة قل \"ذكرني بعد 20 دقيقة بشرب الماء\" أو \"أضف مهمة الاتصال بجدتي\".';

  @override
  String reminderNotifTitle(Object name) {
    return 'تذكير من $name 🐾';
  }

  @override
  String reminderSet(Object when, Object what) {
    return 'حسناً! سأذكّرك $when: $what ⏰';
  }

  @override
  String reminderTomorrowAt(Object time) {
    return 'غداً الساعة $time';
  }

  @override
  String get chatSuggestRemind => 'ذكرني بعد 10 دقائق بالتمدد';

  @override
  String get chatSuggestTask => 'أضف مهمة ';

  @override
  String get gratitudeTitle => 'عظام الامتنان';

  @override
  String gratitudeDesc(Object name) {
    return 'اكتب شيئاً جميلاً حدث اليوم. سيُدفن كعظمة ثمينة في حديقة $name، ويخرج لك في يوم صعب.';
  }

  @override
  String get gratitudeHint => 'شيء جميل اليوم…';

  @override
  String get gratitudeBury => 'ادفنها';

  @override
  String gratitudeBuried(Object name) {
    return 'عظمة جديدة في حديقة $name 🦴';
  }

  @override
  String gratitudeCount(int count) {
    return 'العظام المدفونة: $count';
  }

  @override
  String get gratitudeDig => 'احفر واحدة';

  @override
  String gratitudeDugTitle(Object name) {
    return 'ذكرى جميلة من حديقة $name';
  }

  @override
  String get gratitudeThanks => 'شكراً';

  @override
  String get floatingPetOnLeave =>
      'سيرافقك حيوانك على الشاشة عندما تخرج من التطبيق.';

  @override
  String get chatHandsFree => 'محادثة صوتية دون لمس';

  @override
  String get chatSuggestRiddle => 'أعطني لغزاً';

  @override
  String wardrobeTitle(Object name) {
    return 'خزانة $name';
  }

  @override
  String get wardrobeCoat => 'لون الفراء';

  @override
  String get wardrobeMarks => 'العلامات';

  @override
  String get wardrobeEars => 'الأذنان';

  @override
  String get wardrobeHats => 'القبعات';

  @override
  String get wardrobeNeck => 'حول الرقبة';

  @override
  String get wardrobeGlasses => 'النظارات';

  @override
  String get wardrobeCollar => 'لون الطوق';

  @override
  String get wardrobeNone => 'بدون';

  @override
  String wardrobeHint(int count) {
    return 'العبا معاً لتفتحا المزيد: $count لحظة مشتركة حتى الآن.';
  }

  @override
  String get coatCaramel => 'كراميل';

  @override
  String get coatChocolate => 'شوكولاتة';

  @override
  String get coatSnow => 'ثلجي';

  @override
  String get coatMidnight => 'ليلي';

  @override
  String get coatGolden => 'ذهبي';

  @override
  String get coatAsh => 'رمادي';

  @override
  String get markEyePatch => 'بقعة حول العين';

  @override
  String get markSpots => 'بقع على الظهر';

  @override
  String get markBlaze => 'خط على الجبين';

  @override
  String get earsFloppy => 'متدلية';

  @override
  String get earsPerky => 'منتصبة';

  @override
  String get hatParty => 'قبعة الحفلة';

  @override
  String get hatCrown => 'تاج';

  @override
  String get hatBeanie => 'قبعة شتوية';

  @override
  String get hatCap => 'قبعة رياضية';

  @override
  String get hatFlower => 'زهرة';

  @override
  String get neckBandana => 'منديل';

  @override
  String get neckBowtie => 'ربطة فراشة';

  @override
  String get neckScarf => 'وشاح';

  @override
  String get glassesRound => 'نظارة دائرية';

  @override
  String get glassesSun => 'نظارة شمسية';

  @override
  String get unlockPremium => 'مع AnimAi+';

  @override
  String unlockStage(Object stage) {
    return 'عند مرحلة $stage';
  }

  @override
  String unlockInteractions(int count) {
    return 'بعد $count لحظة معاً';
  }

  @override
  String senseDizzy(Object name, String gender) {
    String _temp0 = intl.Intl.selectLogic(
      gender,
      {
        'f': 'أووه! $name دائخة جداً… ترى ثلاث نسخ منك! 😵‍💫',
        'other': 'أووه! $name دائخ جداً… يرى ثلاث نسخ منك! 😵‍💫',
      },
    );
    return '$_temp0';
  }

  @override
  String senseDark(Object name) {
    return '$name: صار المكان مظلماً… هل حان وقت النوم؟ *تثاؤب*';
  }

  @override
  String senseLight(Object name) {
    return '$name: هيه! من أشعل الضوء؟ 👀';
  }

  @override
  String senseCharging(Object name) {
    return '$name: ممم، وجبة كهرباء للهاتف! ⚡';
  }

  @override
  String senseBatteryLow(Object name, int level) {
    return '$name: بطارية الهاتف $level%… كلانا يحتاج إلى شحن 🔋';
  }

  @override
  String senseMusic(Object name) {
    return 'موسيقى! $name والموسيقى… وقت الرقص! 🎶';
  }

  @override
  String get trickTrain => 'علّمه حركة بصوتك (اضغط مطولاً: دفتر الحركات)';

  @override
  String trickHint(Object name) {
    return '$name: قل أمراً مثل \"اجلس\" أو \"اقفز\"! أنا أسمعك 👂';
  }

  @override
  String trickUnknown(Object name, Object heard) {
    return '$name: \"$heard\"؟ لم أتعلم هذا الأمر بعد 🤔';
  }

  @override
  String trickConfused(Object name) {
    return '$name: أحاول أن أفهم… أعد المحاولة!';
  }

  @override
  String trickDone(Object name) {
    return '$name: هل فعلتها صحيحاً؟ ربّت عليّ إن كان كذلك! 🐾';
  }

  @override
  String trickPraised(Object name) {
    return '$name: يااي! سأتذكر ذلك! 💛';
  }

  @override
  String trickMastered(Object name, Object trick) {
    return 'أتقن $name حركة \"$trick\"! 🏆';
  }

  @override
  String get trickBookTitle => 'دفتر الحركات';

  @override
  String get trickBookHelp =>
      'اضغط الميكروفون وقل الأمر. ربّت على الكلب أو داعبه مباشرة بعد أن ينجح: هكذا يتعلم.';

  @override
  String get trickSit => 'اجلس';

  @override
  String get trickLieDown => 'تمدد';

  @override
  String get trickPaw => 'هات يدك';

  @override
  String get trickSpin => 'دُر';

  @override
  String get trickSpeak => 'انبح';

  @override
  String get trickJump => 'اقفز';

  @override
  String diaryTitle(Object name) {
    return 'يوميات $name';
  }

  @override
  String diaryCardDesc(Object name) {
    return 'كل يوم يكتب $name صفحة عن يومكما معاً.';
  }

  @override
  String get diaryWrite => 'اكتب صفحة اليوم';

  @override
  String get diaryRewrite => 'أعد كتابة اليوم';

  @override
  String diaryEmpty(Object name) {
    return 'لا صفحات بعد. اقضِ بعض الوقت مع $name ثم اطلب صفحة اليوم!';
  }

  @override
  String get diaryShare => 'مشاركة';

  @override
  String get diaryDreamt => 'تلك الليلة حلم بـ';

  @override
  String get diaryShareLine => 'كتبها حيواني الأليف في تطبيق AnimAi 🐾';

  @override
  String get alarmCardTitle => 'استيقظ مع رفيقك';

  @override
  String alarmCardDesc(Object name) {
    return 'رفيقك $name يبقى ينبح ويقفز حتى تربّت عليه خمس مرات. وداعاً للنوم الطويل!';
  }

  @override
  String get alarmTry => 'جرّبه الآن';

  @override
  String alarmTitle(Object name) {
    return '$name: حان وقت الاستيقاظ! ⏰';
  }

  @override
  String get alarmBody => 'صباح الخير! تعال وربّت عليّ 🐾';

  @override
  String alarmPatToStop(Object name, int count) {
    return 'ربّت على $name $count مرات أخرى لتستيقظ';
  }

  @override
  String get alarmSnooze => 'غفوة 9 دقائق';

  @override
  String alarmGoodMorning(Object name) {
    return 'صباح الخير! ☀️ $name في غاية السعادة لأنك استيقظت!';
  }

  @override
  String alarmTasksToday(int count) {
    return 'لديك $count من المهام اليوم. أنت قادر عليها!';
  }

  @override
  String get alarmStartDay => 'لنبدأ يومنا';

  @override
  String storyTitle(Object name) {
    return 'قصة قبل النوم مع $name';
  }

  @override
  String get storyGoodNight => 'تصبح على خير… 🌙';

  @override
  String screenBreak(Object name, int minutes) {
    return '$name: لنا $minutes دقيقة على الهاتف… ما رأيك أن نريح أعيننا قليلاً؟ 👀';
  }

  @override
  String get screenTitle => 'وقت الشاشة';

  @override
  String screenDesc(Object name) {
    return 'اسمح لـ $name بأن يرى كم تستعمل هاتفك كل يوم ليذكّرك بأخذ استراحات. يلزم السماح لتطبيق AnimAi بالوصول إلى بيانات الاستخدام.';
  }

  @override
  String get screenAllow => 'اسمح من الإعدادات';

  @override
  String screenToday(int hours, int minutes) {
    return 'اليوم: $hours س $minutes د';
  }

  @override
  String screenLow(Object name) {
    return '$name: توازن جميل اليوم! 🌿';
  }

  @override
  String screenMid(Object name) {
    return '$name: ما رأيك بنزهة قصيرة معاً؟ 🐾';
  }

  @override
  String screenHigh(Object name) {
    return '$name: الكثير من الشاشة اليوم… لنضع الهاتف جانباً قليلاً 💛';
  }

  @override
  String get kidsMode => 'وضع الأطفال';

  @override
  String get kidsModeDesc =>
      'رمز سري للوالدين للإعدادات، بلا إعلانات أو مشتريات، محادثة بسيطة وآمنة، وحدّ يومي اختياري للعب.';

  @override
  String get kidsModeOnNoLimit => 'مفعّل · بلا حدّ يومي';

  @override
  String kidsModeOn(int limit, int used) {
    return 'مفعّل · $limit دقيقة يومياً (استُعمل $used اليوم)';
  }

  @override
  String get kidsLimitTitle => 'وقت اللعب اليومي';

  @override
  String get kidsNoLimit => 'بلا حدّ';

  @override
  String kidsMinutes(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String kidsResting(Object name) {
    return 'انتهى وقت اللعب لهذا اليوم و$name في سبات عميق الآن. نلتقي غداً! 🌙';
  }

  @override
  String get kidsMoreTime => 'للوالدين: 15 دقيقة إضافية';

  @override
  String get pinCreate => 'أنشئ رمزاً سرياً للوالدين';

  @override
  String get pinForParents => 'الرمز السري للوالدين';

  @override
  String get pinEnter => 'رمز من 4 أرقام';

  @override
  String get pinRepeat => 'أعد كتابة الرمز';

  @override
  String get pinMismatch => 'الرمزان غير متطابقين';

  @override
  String get pinWrong => 'رمز خاطئ';

  @override
  String learnTitle(Object name) {
    return 'تعلّم الكلمات مع $name';
  }

  @override
  String learnCardDesc(Object name) {
    return 'لعبة صور: تعلّم كلمات بالإنجليزية أو العربية مع تشجيع $name.';
  }

  @override
  String get learnLanguage => 'تعلّم:';

  @override
  String get learnListen => 'استمع';

  @override
  String get learnAnimals => 'الحيوانات';

  @override
  String get learnFruits => 'الفواكه';

  @override
  String get learnColors => 'الألوان';

  @override
  String get learnHome => 'البيت';

  @override
  String get learnNumbers => 'الأرقام';

  @override
  String get playTitle => 'مواعيد اللعب';

  @override
  String playCardDesc(Object name) {
    return 'ادعُ كلب صديقك ليلعب مع $name، دون إنترنت.';
  }

  @override
  String playIntro(Object name) {
    return 'دع صديقك يمسح رمز $name بكاميرا هاتفه، أو أرسله في أي محادثة. والصق رمزه في الأسفل ليأتي كلبه ويلعب!';
  }

  @override
  String get playScanHint => 'امسحه بكاميرا الهاتف للزيارة';

  @override
  String get playShareCode => 'أرسل الرمز';

  @override
  String get playCopyCode => 'انسخ الرمز';

  @override
  String get playCopied => 'تم نسخ الرمز';

  @override
  String playShareText(Object name, Object link) {
    return '$name في انتظار كلبك ليلعبا معاً في AnimAi! 🐾 افتح هذا الرابط على هاتفك: $link';
  }

  @override
  String get playVisitTitle => 'رمز صديق';

  @override
  String get playPasteHint => 'الصق الرمز أو الرابط هنا';

  @override
  String get playCodeInvalid => 'هذا لا يبدو رمز كلب';

  @override
  String get playFriends => 'الأصدقاء';

  @override
  String playVisits(int count) {
    return 'مواعيد اللعب: $count';
  }

  @override
  String get playAgain => 'العبا مجدداً';

  @override
  String playSceneTitle(Object mine, Object friend) {
    return '$mine و$friend';
  }

  @override
  String get playPlaying => 'يلعبان معاً! 🐾';

  @override
  String get playFriendsNow => 'أصدقاء مقرّبون! 💛';

  @override
  String playNewFriend(Object name) {
    return '$name صديق جديد! +15 XP';
  }

  @override
  String playWelcomeBack(Object name, int count) {
    return '$name مجدداً! موعد اللعب رقم $count';
  }

  @override
  String personalityLine(Object name, Object trait) {
    return 'شخصية $name: $trait';
  }

  @override
  String get traitPlayful => 'مرحة 🎾';

  @override
  String get traitShy => 'خجولة قليلاً 🙈';

  @override
  String get traitLazy => 'كسولة ومحبة للدلال 😴';

  @override
  String get traitCurious => 'فضولية 🔍';

  @override
  String get traitCheeky => 'مشاغبة 😜';

  @override
  String get anotherPuppy => 'أرني واحداً آخر';

  @override
  String levelGrowsIn(Object stage, int days) {
    return '$stage · يكبر بعد $days يوم';
  }

  @override
  String get voiceCallToggle => 'النداء بالاسم';

  @override
  String voiceCallHint(Object name) {
    return '$name: نادِ اسمي ثم قل لي ماذا أفعل! مثل \"$name اقفز!\" 👂';
  }

  @override
  String voiceYes(Object name) {
    return '$name: نعم؟ أنا أسمعك 👂';
  }

  @override
  String voiceLove(Object name) {
    return '$name: وأنا أحبك أكثر! 💛';
  }

  @override
  String voiceComing(Object name) {
    return '$name: ها أنا آتٍ! 🐾';
  }

  @override
  String voiceSleepy(Object name) {
    return '$name: وقت القيلولة… *تثاؤب*';
  }

  @override
  String voiceHello(Object name) {
    return '$name: أهلاً أهلاً! 🐶';
  }

  @override
  String get trickRollOver => 'تدحرج';

  @override
  String get jokeStyle => 'نوع النكات';

  @override
  String get jokeKids => 'للأطفال: لطيفة وبسيطة';

  @override
  String get jokeWitty => 'ذكية: تلاعب بالكلمات للكبار';

  @override
  String get jokeSarcastic => 'ساخرة: جريئة ووقحة بلطف وتكسر الجدار الرابع';

  @override
  String get jokeKidsForced => 'وضع الأطفال يُبقي النكات للأطفال';

  @override
  String get coatOrangeTabby => 'برتقالي مخطط';

  @override
  String get coatGrayTabby => 'رمادي مخطط';

  @override
  String get coatCalico => 'ثلاثي الألوان';

  @override
  String get coatSiamese => 'سيامي';

  @override
  String get coatDutch => 'هولندي (أبيض وداكن)';

  @override
  String get markStripes => 'خطوط';

  @override
  String get markPoints => 'أطراف داكنة';

  @override
  String get markPatches => 'بقع ملونة';

  @override
  String get markSocks => 'جوارب بيضاء';

  @override
  String get markMask => 'قناع داكن';

  @override
  String get markTailTip => 'طرف ذيل ملوّن';

  @override
  String get markBelly => 'بطن فاتح';

  @override
  String get coatTortoiseshell => 'صدفي';

  @override
  String get coatTuxedo => 'توكسيدو';

  @override
  String get coatAgouti => 'أغوتي';

  @override
  String get coatChinchilla => 'شينشيلا';

  @override
  String get earsUpright => 'منتصبة';

  @override
  String get earsLop => 'متدلية';

  @override
  String voiceHeardNothing(String name) {
    return '$name: لم ألتقط أي كلمة 👂 اقترب قليلاً وقل مثلاً \"$name اقفز!\"';
  }

  @override
  String get voiceNeedsNetwork =>
      'التعرّف على الكلام يحتاج الإنترنت، أو حزمة اللغة دون اتصال (الإعدادات › Google › الصوت › التعرّف على الكلام بلا إنترنت).';

  @override
  String voiceHeard(String words) {
    return '👂 \"$words\"';
  }

  @override
  String whistleCome(String name) {
    return '$name: صفّرت لي! ها أنا قادم! 🐾';
  }

  @override
  String clapLook(String name) {
    return '$name: 👀 نعم؟';
  }

  @override
  String whistleHint(String name) {
    return 'صفّر أو صفّق و$name يأتي إليك راكضاً — يعمل دون إنترنت.';
  }

  @override
  String get wardrobeBed => 'مخدة النوم';

  @override
  String get bedCushion => 'وسادة';

  @override
  String get bedPlaid => 'مخدة مربعات';

  @override
  String get bedHeart => 'قلب';

  @override
  String get bedDonut => 'سرير دونات زغبي';

  @override
  String get bedCloud => 'غيمة الأحلام';

  @override
  String get bedRoyal => 'مخمل ملكي';

  @override
  String get bedNightSky => 'ليلة النجوم';

  @override
  String get bedStrawberry => 'فراولة';

  @override
  String voiceAwake(String name) {
    return '$name: *تمطّط* صحوت، صحوت! ☀️';
  }

  @override
  String voiceStay(String name) {
    return '$name: سأبقى هنا مكاني. 🐾';
  }

  @override
  String get freeAnswersTitle => 'إجابات حرة (بدون فلترة)';

  @override
  String get freeAnswersDesc =>
      'يرسل رسالتك إلى النموذج بدون شخصية الحيوان، ولا ردود جاهزة، ولا قائمة كلمات محظورة، ولا فحص لغة، ولا حد 320 حرفاً، فيجيب النموذج بحرية وكمال. إيقافه = الوضع الافتراضي الآمن للأطفال. لا يُستخدم في وضع الأطفال.';

  @override
  String get voiceLanguage => 'لغة الأوامر الصوتية';

  @override
  String get voiceLangAuto => 'تلقائي: العربية والإنجليزية معاً';

  @override
  String get voiceLangAr => 'العربية فقط';

  @override
  String get voiceLangEn => 'الإنجليزية فقط';

  @override
  String get waitTitle => 'مؤقت الانتظار';

  @override
  String get waitHowLong => 'كم بقي على الانتظار؟';

  @override
  String waitMinutes(String minutes) {
    return '$minutes دقيقة';
  }

  @override
  String waitRemainingLabel(String time) {
    return 'الوقت المتبقي: $time';
  }

  @override
  String get waitProgressLabel => 'كم مضى من الانتظار';

  @override
  String get waitPause => 'إيقاف مؤقت';

  @override
  String get waitResume => 'متابعة';

  @override
  String get waitPlusOne => '+1 دقيقة';

  @override
  String get waitPlusFive => '+5 دقائق';

  @override
  String get waitStop => 'إلغاء';

  @override
  String get waitAgain => 'ابدأ من جديد';

  @override
  String waitMinutesLeft(int minutes) {
    return 'بقي $minutes دقيقة.';
  }

  @override
  String get waitFinished => 'انتهى الوقت. انتهى الانتظار.';

  @override
  String get waitNothing => 'لا شيء يحتاج فعله الآن.';

  @override
  String get sensorySettings => 'الراحة الحسية';

  @override
  String get sensorySettingsDesc =>
      'تحكم في مقدار حركة الحيوان ووميضه واهتزازه.';

  @override
  String get reduceMotion => 'حركة أقل';

  @override
  String get reduceMotionDesc =>
      'يبقى الحيوان ساكناً ولا يتحرك سوى وجهه. مفيد عندما يصعب تجاهل حركة الخلفية.';

  @override
  String get dimFlashing => 'بلا وميض';

  @override
  String get dimFlashingDesc =>
      'يوقف الوميض الساطع وانفجارات الألوان. يظل الحيوان يمشي إن كانت الحركة مفعّلة.';

  @override
  String get hapticsLabel => 'الاهتزاز';

  @override
  String get hapticsDesc => 'دع الهاتف يهتز مع ردود فعل الحيوان.';

  @override
  String get touchDelay => 'تأخير استجابة اللمس';

  @override
  String get touchDelayDesc =>
      'انتظر لحظة قبل أن يتفاعل الحيوان، حتى لا تكون اللمسة العابرة رداً.';

  @override
  String get touchDelayNone => 'بلا تأخير';

  @override
  String get documents => 'المستندات';

  @override
  String get documentsDesc => 'اقرأ ملفاً واسأل عمّا يقول.';

  @override
  String get documentsEmpty => 'لا مستندات بعد.';

  @override
  String get documentsEmptyHint =>
      'استورد ملف PDF أو ملفاً نصياً. يمكن قراءة صفحة مصوّرة أيضاً، لكن النتيجة تخمين ويُوسم بأنها كذلك.';

  @override
  String get documentImport => 'استيراد ملف';

  @override
  String get archiveSearch => 'البحث في مجلداتي';

  @override
  String get archiveAllFilesTitle => 'البحث في كل ملفات الهاتف';

  @override
  String get archiveAllFilesNeedSettings =>
      'لم يتغيّر شيء. لم يفتح أندرويد صفحة الإعدادات على هذا الجهاز.';

  @override
  String get archiveAllFilesExplainTitle => 'السماح بكل الملفات؟';

  @override
  String get archiveAllFilesExplainBody =>
      'مُنتقي المجلدات يُبقي هذا التطبيق داخل المجلدات التي تختارها، وهذا يكفي لأكثر الناس. الوصول الكامل يغطي بقية المساحة المشتركة في بحث واحد بدل إضافة المجلدات مجلداً مجلداً. في الحالتين لا يقرأ التطبيق ملفاً إلا حين تبحث عن كلمة أو تفتح نتيجة.';

  @override
  String get archiveAllFilesExplainAllow => 'افتح صفحة الإعدادات';

  @override
  String get archiveAllFilesExplainCancel => 'ابقَ على المجلدات';

  @override
  String get archiveAllFilesOn => 'مفتوح. قد يصل البحث إلى أي مجلد مشترك.';

  @override
  String get archiveAllFilesOff =>
      'مغلق. يبقى البحث داخل المجلدات التي أضفتها.';

  @override
  String get archiveFolderTemporary =>
      '\u0623\u064f\u0636\u064a\u0641 \u0627\u0644\u0622\u0646. \u0631\u0641\u0636 \u0645\u0632\u0648\u0651\u062f \u0647\u0630\u0627 \u0627\u0644\u0645\u062c\u0644\u062f \u0645\u0646\u062d \u0625\u0630\u0646 \u062f\u0627\u0626\u0645\u060c \u0644\u0630\u0627 \u0642\u062f \u062a\u062d\u062a\u0627\u062c \u0625\u0644\u0649 \u0625\u0636\u0627\u0641\u062a\u0647 \u0645\u0631\u0629 \u0623\u062e\u0631\u0649 \u0628\u0639\u062f \u0625\u0639\u0627\u062f\u0629 \u062a\u0634\u063a\u064a\u0644 \u0627\u0644\u062a\u0637\u0628\u064a\u0642.';

  @override
  String get documentReading => 'يقرأ…';

  @override
  String get documentReadingScan =>
      'هذه الصفحة صورة. قراءة حروفها تستغرق لحظة، وقد لا تكون دقيقة تماماً.';

  @override
  String get documentReadingScanPdf =>
      'هذا الملف PDF بلا طبقة نص، صفحاته صور فقط. قراءة حروفه تستغرق لحظة، وقد لا تكون دقيقة تماماً.';

  @override
  String documentScanPartial(int count) {
    return 'لم تُقرأ إلا أول $count صفحة؛ بقية الصفحات لم تُقرأ.';
  }

  @override
  String get documentScanConfirm => 'اقرأها نصاً على أي حال';

  @override
  String get documentScanCancel => 'ليس الآن';

  @override
  String get documentPassword =>
      'هذا الملف مقفل. أزل كلمة مروره على حاسوب ثم استورده من جديد.';

  @override
  String get documentDamaged => 'تعذّر فتح هذا الملف. قد يكون تالفاً.';

  @override
  String get documentTooLarge => 'هذا الملف أكبر من أن يُفتح على هاتف.';

  @override
  String get documentUnsupported => 'يمكن استيراد ملفات PDF والنصوص فقط.';

  @override
  String get documentEmpty => 'لا شيء في هذا الملف.';

  @override
  String get documentMissing => 'هذا الملف لم يعد موجوداً.';

  @override
  String get documentUnreadable => 'تعذّرت قراءة هذا الملف.';

  @override
  String get documentNoLanguage => 'تلك اللغة غير مثبّتة.';

  @override
  String get documentNoText => 'لم يُعثر على نص في تلك الصورة.';

  @override
  String get documentGuess => 'مقروء من صورة';

  @override
  String get documentExact => 'من الملف نفسه';

  @override
  String documentPages(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صفحة',
      few: '$count صفحات',
      two: 'صفحتان',
      one: 'صفحة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get documentDelete => 'حذف';

  @override
  String get documentDeleteConfirm =>
      'أحذف هذا المستند؟ الملف الأصلي يبقى مكانه.';

  @override
  String get documentRename => 'إعادة تسمية';

  @override
  String get documentSearch => 'ابحث في الداخل';

  @override
  String get documentNoMatch => 'لا شيء في هذا المستند يطابق ذلك.';

  @override
  String get documentSource => 'المصدر';

  @override
  String get documentConfidence => 'مقدار التأكد';

  @override
  String get aacTitle => 'تحدّث بالصور';

  @override
  String get aacBack => 'العودة إلى اللوحة الأولى';

  @override
  String get aacSentenceHint => 'المس الصور لتكوين جملة';

  @override
  String get aacSpeak => 'قلها';

  @override
  String get aacBackspace => 'امسح الكلمة الأخيرة';

  @override
  String get aacClear => 'امسح الكل';

  @override
  String get boardHome => 'الكلمات الأولى';

  @override
  String get boardFood => 'الطعام والشراب';

  @override
  String get boardFeel => 'كيف أشعر';

  @override
  String get aacI => 'أنا';

  @override
  String get aacWant => 'أريد';

  @override
  String get aacMore => 'المزيد';

  @override
  String get aacStop => 'توقّف';

  @override
  String get aacHelp => 'ساعدني';

  @override
  String get aacYes => 'نعم';

  @override
  String get aacNo => 'لا';

  @override
  String get aacFinished => 'انتهيت';

  @override
  String get aacFood => 'طعام';

  @override
  String get aacFeel => 'أشعر';

  @override
  String get aacPlease => 'من فضلك';

  @override
  String get aacThanks => 'شكراً';

  @override
  String get aacWater => 'ماء';

  @override
  String get aacMilk => 'حليب';

  @override
  String get aacBread => 'خبز';

  @override
  String get aacRice => 'أرز';

  @override
  String get aacFruit => 'فاكهة';

  @override
  String get aacJuice => 'عصير';

  @override
  String get aacHot => 'حار';

  @override
  String get aacCold => 'بارد';

  @override
  String get aacHappy => 'سعيد';

  @override
  String get aacSad => 'حزين';

  @override
  String get aacTired => 'متعب';

  @override
  String get aacScared => 'خائف';

  @override
  String get aacAngry => 'غاضب';

  @override
  String get aacHurt => 'متألم';

  @override
  String get aacLoud => 'صوت عالٍ';

  @override
  String get aacQuiet => 'هادئ';

  @override
  String get feelingsTitle => 'سمّ ما أشعر به';

  @override
  String get feelingsPrompt => 'أيٌّ من هذه أقرب؟';

  @override
  String get feelingsAgain => 'سمّه من جديد';

  @override
  String get feelingsRecorded => 'سُجّل. لا يُطلب منك شيء آخر.';

  @override
  String get feelingsMightHelp => 'أحياناً يفيد أحد هذه';

  @override
  String get feelingHeavy => 'ثقل';

  @override
  String get feelingTense => 'مشدود';

  @override
  String get feelingTired => 'منهك القوى';

  @override
  String get feelingBody => 'في جسدي';

  @override
  String get feelingOkay => 'على ما يرام';

  @override
  String get feelingSad => 'حزين';

  @override
  String get feelingLonely => 'وحيد';

  @override
  String get feelingEmpty => 'فارغ';

  @override
  String get feelingHurt => 'مجرود';

  @override
  String get feelingAnxious => 'قلق';

  @override
  String get feelingAngry => 'غاضب';

  @override
  String get feelingOverwhelmed => 'غارق حتى أذني';

  @override
  String get feelingScared => 'خائف';

  @override
  String get feelingExhausted => 'منهار من التعب';

  @override
  String get feelingSleepy => 'نعسان';

  @override
  String get feelingNumb => 'مخدّر الإحساس';

  @override
  String get feelingRestless => 'لا أهدأ';

  @override
  String get feelingHungry => 'جائع';

  @override
  String get feelingThirsty => 'عطشان';

  @override
  String get feelingHot => 'حارّ جداً';

  @override
  String get feelingCold => 'بارد جداً';

  @override
  String get feelingCalm => 'هادئ';

  @override
  String get feelingOkayWord => 'بخير';

  @override
  String get feelingGrateful => 'ممتنّ';

  @override
  String get feelingHopeful => 'متفائل';

  @override
  String get needWater => 'ماء';

  @override
  String get needRest => 'راحة';

  @override
  String get needQuiet => 'هدوء';

  @override
  String get needCompany => 'رفقة';

  @override
  String get needAir => 'هواء نقي';

  @override
  String get needFood => 'طعام';

  @override
  String get needTalk => 'لنتكلّم';

  @override
  String get needMove => 'حركة';

  @override
  String get routineTitle => 'يومي';

  @override
  String get routineWake => 'أستيقظ';

  @override
  String get routineWash => 'أغتسل';

  @override
  String get routineBreakfast => 'الفطور';

  @override
  String get routineTeeth => 'أنظّف أسناني';

  @override
  String get routineOutside => 'أخرج';

  @override
  String get routineDinner => 'العشاء';

  @override
  String get routineBed => 'النوم';

  @override
  String get routineGap => 'لحظة هادئة';

  @override
  String get routineDone => 'انتهى اليوم';

  @override
  String get routineDoneBody => 'لا يُطلب منك شيء آخر اليوم.';

  @override
  String get routineOptional => 'يمكنك تجاوز هذه';

  @override
  String routineThen(String step) {
    return 'بعدها: $step';
  }

  @override
  String routineInMinutes(int minutes, String step) {
    return 'بعد $minutes دقيقة: $step';
  }

  @override
  String routineMinutesLeft(int minutes) {
    return 'بقي $minutes دقيقة';
  }

  @override
  String get routineNoScore => 'لا نقاط ولا سلسلة. هذه خريطة اليوم فقط.';

  @override
  String get routineEdit => 'عدّل اليوم';

  @override
  String get routineEditExplain =>
      'حدّد وقت بداية كل جزء من اليوم. يعرض الشريط الخطوات الثلاث المحيطة بالوقت الحالي. إيقاف خطوة يخفيها دون أن يفقد الوقت الذي اخترته، فتعيد تشغيلها متى شئت.';

  @override
  String get routineNeedsOneStep =>
      'أبقِ خطوة واحدة على الأقل. اليوم الفارغ يجعل الشريط يقول إن اليوم انتهى، حتى في الصباح.';

  @override
  String get routineResetDefault => 'عودة إلى اليوم المقترح';

  @override
  String get routineResetExplain =>
      'يعيد اليوم إلى المقترح في التطبيق. الاقتراح ليس قاعدة، ويمكنك تعديله متى شئت.';

  @override
  String get helpTitle => 'ساعدني أن أقولها';

  @override
  String get documentScanLanguage => 'بأي لغة الصفحة؟';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageFrench => 'الفرنسية';

  @override
  String get languageEnglish => 'الإنجليزية';

  @override
  String get languageTurkish => 'التركية';

  @override
  String get languageSpanish => 'الإسبانية';

  @override
  String get languageGerman => 'الألمانية';

  @override
  String get languagePersian => 'الفارسية';

  @override
  String get languageUrdu => 'الأوردو';

  @override
  String get soundCues => 'الأصوات المنفردة';

  @override
  String get soundCuesDesc =>
      'نباح، أنين، خرخرة عند اللمس. إطفاؤه يترك بقية الصوت كما هي.';

  @override
  String get soundBodyLoop => 'الصوت المستمر';

  @override
  String get soundBodyLoopDesc =>
      'تنفّس وخرخرة يعملان في الخلفية. إطفاؤه يوقف الأزيز ويُبقي الباقي.';

  @override
  String playTimeLeft(int minutes) {
    return 'بقي $minutes دقيقة';
  }

  @override
  String get playWarningFive => 'بدأ النعاس. خمس دقائق ثم أحتاج قيلولة.';

  @override
  String get playWarningOne => 'دقيقة واحدة. سأستلقي عندما يحين الوقت.';

  @override
  String get kidsBreatheTogether => 'تنفّس معي';

  @override
  String get soundSpontaneous => 'بلا أصوات مفاجئة';

  @override
  String get soundSpontaneousDesc =>
      'يمنع الحيوان من النباح من تلقاء نفسه. الأصوات التي تطلبها تعمل كما هي.';

  @override
  String get motionAmount => 'مقدار حركة الحيوان';

  @override
  String get motionNone => 'ساكن';

  @override
  String get motionHalf => 'نصف';

  @override
  String get motionFull => 'كامل';

  @override
  String get fixedRoomLight => 'ثبّت ضوء الغرفة';

  @override
  String get fixedRoomLightDesc =>
      'يمنع ضوء النافذة من الحركة مع تغيّر ساعات النهار.';

  @override
  String get emotionQuizTitle => 'بماذا يشعر الحيوان';

  @override
  String get emotionQuizAsk => 'انظر إلى الوجه. أيّ كلمة تناسبه';

  @override
  String get emotionQuizDone => 'هذا سؤال اليوم.';

  @override
  String get profileTitle => 'ملف الإعدادات الحسّية';

  @override
  String get profileExplain =>
      'الإعدادات التي استقررت عليها تُحفظ في ملف يمكنك الاحتفاظ به. إن أعدت تثبيت التطبيق، أو انتقلت إلى هاتف جديد، استعد الملف ليعود التطبيق كما يعرفه طفلك.';

  @override
  String get profileSave => 'حفظ الإعدادات في ملف';

  @override
  String get profileRestore => 'الاستعادة من ملف';

  @override
  String get profileSaved => 'حُفظ. الملف هنا:';

  @override
  String get profileRestored => 'أُعيدت الإعدادات.';

  @override
  String get profileExportFailed => 'لم يُحفظ الملف.';

  @override
  String get profileImportFailed => 'لم تُستعد الإعدادات من ذلك الملف.';

  @override
  String get profileWhatIsIncluded => 'ما يحتويه الملف';

  @override
  String get profileContents =>
      'الحركة، والأصوات، والاهتزاز، وضوء الغرفة، وتوقيت اللمس. لا يحتوي حيوان طفلك، ولا سجلّ المحادثة، ولا رمز القفل، ولا الوقت المستخدم اليوم.';

  @override
  String get weeklyTitle => 'هذا الأسبوع';

  @override
  String weeklyRange(Object from, Object to) {
    return 'من $from إلى $to';
  }

  @override
  String get weeklyEmpty => 'لا شيء مسجَّل هذا الأسبوع.';

  @override
  String get weeklyDaysRecorded => 'أيام فيها تسجيل';

  @override
  String get weeklyMoodsRecorded => 'أيام فيها مزاج';

  @override
  String get weeklyAverageMood => 'متوسط المزاج';

  @override
  String weeklyMoodValue(Object value, Object word) {
    return '$value ($word)';
  }

  @override
  String get weeklyCalmTools => 'أدوات الهدوء المستخدمة';

  @override
  String get weeklyGoodThings => 'أشياء جيدة كُتبت';

  @override
  String get weeklyDays => 'يوماً بيوم';

  @override
  String weeklyGoodThingsCount(Object count) {
    return '$count أشياء جيدة';
  }

  @override
  String get weeklyNoAdvice =>
      'هذه هي الأرقام التي سجّلتها، لا أكثر. هذا التطبيق لا يفسّرها ولا يقيّمها ولا ينصحك. اعرضها على مختص إن كانت ستفيد.';

  @override
  String get weeklyBreathing => 'التنفس';

  @override
  String get brainSwapModels => 'تحميل نموذج أفضل للكتابة الطويلة';

  @override
  String get brainSwapModelsDesc =>
      'حين تطلب قصة أو صفحة يوميات، قد ينتقل التطبيق إلى أكبر نموذج مثبَّت عندك. أطفئ هذا لإبقاء النموذج الذي اخترته.';

  @override
  String get brainSwapModelsOff => 'مطفأ: كل مهمة تستخدم النموذج الذي اخترته.';

  @override
  String get documentMore => 'المزيد';

  @override
  String get documentAsk => 'اسأل عن هذا المستند';

  @override
  String get documentAskHint => 'ماذا تريد أن تعرف؟';

  @override
  String get documentAskScope =>
      'الجواب مكتوب من بضع صفحات من هذا المستند، وكل جملة تذكر الصفحة التي جاءت منها.';

  @override
  String documentNothingFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لا شيء في هذه الصفحات ($count) يطابق سؤالك.',
      one: 'لا شيء في هذه الصفحة يطابق سؤالك.',
    );
    return '$_temp0';
  }

  @override
  String get documentNoModel =>
      'لا يوجد نموذج مثبَّت، فهذا يحتاج لحظة. نزّل واحدًا من شاشة النموذج أولًا.';

  @override
  String get documentToolFailed => 'لم يكتمل ذلك. المستند لم يتغير.';

  @override
  String get documentAnswerUnsourced =>
      'هذا الجواب لا يذكر صفحة قرأها، فاعتبره تخمينًا لا اقتباسًا.';

  @override
  String documentAnswerPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صفحات مطابقة لم تتسع لها المساحة، فقد يكون الجواب ناقصًا.',
      one: 'صفحة مطابقة واحدة لم تتسع لها المساحة، فقد يكون الجواب ناقصًا.',
    );
    return '$_temp0';
  }

  @override
  String get documentAnswerPages => 'الصفحات التي يستشهد بها الجواب';

  @override
  String documentPageNumber(int number) {
    return 'صفحة $number';
  }

  @override
  String documentPagesRead(String pages) {
    return 'قُرئ من الصفحات: $pages';
  }

  @override
  String get documentSummarize => 'لخّص';

  @override
  String get documentTranslate => 'ترجم';

  @override
  String get documentCompare => 'قارن بملف آخر';

  @override
  String get documentComparePick => 'تقارن بأي ملف؟';

  @override
  String get documentCompareNeedTwo =>
      'استورد نسخة ثانية من هذا الملف لتقارنهما.';

  @override
  String get documentCompareIdentical => 'المستندان متطابقان سطرًا بسطر.';

  @override
  String documentCompareSummary(int added, int removed) {
    return '$added مضاف، $removed محذوف';
  }

  @override
  String documentPartialRun(int done, int total) {
    return 'اكتمل $done من $total أجزاء. الباقي لم يرجع.';
  }

  @override
  String documentPageRange(String span) {
    return 'الصفحات $span';
  }

  @override
  String get documentTags => 'الوسوم';

  @override
  String get documentTagsHint => 'عمل، فواتير، مدرسة';

  @override
  String get documentTagsHelp =>
      'افصل الوسوم بفاصلة. هي لك لِتجد بها ما تريد، ولا شيء آخر يقرأها.';

  @override
  String get documentFilterAll => 'الكل';

  @override
  String get documentNoTagMatch => 'لا يوجد مستند بهذا الوسم.';

  @override
  String get companionMode => 'كيف يتصرف الحيوان';

  @override
  String get companionModeCompanion => 'رفيق';

  @override
  String get companionModeWork => 'عمل';

  @override
  String get companionModeCompanionDesc =>
      'يأتي إليك: يطلب اللعب، ويرحّب بك حين تعود، ويصدر أصواته الصغيرة من نفسه.';

  @override
  String get companionModeWorkDesc =>
      'ينتظرك: لا يحدث شيء إلا إذا فعلت شيئًا. ويظل يجيب كل لمسة.';

  @override
  String get storiesTitle => 'ماذا سيحدث بعد قليل';

  @override
  String get storiesIntro =>
      'قصة قصيرة عمّا سيحدث. نفس الكلمات في كل مرة تقرأها.';

  @override
  String get storyTapToTurn => 'المس الصورة لتقلب الصفحة';

  @override
  String get storyEnd => 'هذه نهاية القصة.';

  @override
  String get storyClose => 'إغلاق';

  @override
  String get storyBloodTest => 'تحليل دم';

  @override
  String get storyBloodTest1 => 'أدخل غرفة مع شخص كبير.';

  @override
  String get storyBloodTest2 => 'أجلس على كرسي وأمدّ ذراعي.';

  @override
  String get storyBloodTest3 => 'أشعر بوخزة صغيرة. تستمر وقتاً قصيراً.';

  @override
  String get storyBloodTest4 => 'ثم ينتهي الأمر وأضع لاصقاً. أستطيع أن أذهب.';

  @override
  String get storyPlanChanged => 'حين تتغيّر الخطة';

  @override
  String get storyPlanChanged1 => 'أعرف ما سنفعله اليوم.';

  @override
  String get storyPlanChanged2 =>
      'أحياناً تتغيّر الخطة. لم يفعل أحد شيئاً خطأً.';

  @override
  String get storyPlanChanged3 => 'قد أزعل. هذا الشعور مسموح.';

  @override
  String get storyPlanChanged4 => 'يخبرني شخص كبير بما سيحدث بدلاً من ذلك.';

  @override
  String get storyPlanChanged5 => 'ثم نفعل الشيء الجديد، وأنا بخير.';

  @override
  String get storyNewPlace => 'الذهاب إلى مكان جديد';

  @override
  String get storyNewPlace1 => 'نذهب إلى مكان لم أكن فيه من قبل.';

  @override
  String get storyNewPlace2 => 'يبدو مختلفاً. الاختلاف ليس خطراً.';

  @override
  String get storyNewPlace3 => 'شخص هناك يسلّم عليّ.';

  @override
  String get storyNewPlace4 => 'أنتظر. الانتظار ممل، وينتهي.';

  @override
  String get storyNewPlace5 => 'ثم أستطيع أن أنظر حولي. آخذ معي شيئاً أحبه.';

  @override
  String get storyMyTurn => 'انتظار دوري';

  @override
  String get storyMyTurn1 => 'شخص آخر يأخذ دوره الآن.';

  @override
  String get storyMyTurn2 => 'أريد أن يكون دوري الآن. أستطيع أن أقول ذلك.';

  @override
  String get storyMyTurn3 => 'أنظر، وأنتظر.';

  @override
  String get storyMyTurn4 => 'ثم يأتي دوري.';

  @override
  String storyCardCount(int count) {
    return '$count بطاقات';
  }

  @override
  String get diaryTemplateReason =>
      'هذه الصفحة مكتوبة من قالب. لا يوجد على هذا الهاتف نموذج قادر على كتابة نص طويل — نزّل نموذجاً أكبر من شاشة الدماغ.';

  @override
  String get naturalVoiceTitle => 'صوت عربي طبيعي';

  @override
  String get naturalVoiceDesc =>
      'كلام يُنتَج على الجهاز، أقرب إلى صوت إنسان من صوت الهاتف. تنزيل واحد بحجم ١٢٣ ميغابايت يغطي العربية والإنجليزية و٢٩ لغة أخرى.';

  @override
  String get naturalVoiceOn => 'مفعّل — الحيوان يتكلم بالصوت الطبيعي';

  @override
  String get naturalVoiceOff => 'موقوف — الحيوان يتكلم بصوت الهاتف';

  @override
  String get naturalVoiceInstall => 'تثبيت الصوت الطبيعي';

  @override
  String get naturalVoiceInstalling => 'جارٍ تثبيت الصوت…';

  @override
  String naturalVoiceInstallingPercent(int percent) {
    return 'جارٍ تثبيت الصوت… $percent٪';
  }

  @override
  String get voiceBackupExport => 'تصدير نسخة احتياطية للصوت';

  @override
  String get voiceBackupExportDesc =>
      'حفظ ملفات الصوت المنزّلة (١٢٣ ميغابايت) في ملف تحتفظ به';

  @override
  String get voiceBackupImport => 'استيراد نسخة احتياطية للصوت';

  @override
  String get voiceBackupImportDesc =>
      'استعادة الصوت من ملف نسخة احتياطية — بلا تنزيل';

  @override
  String get voiceBackupSaved => 'تم حفظ النسخة الاحتياطية للصوت';

  @override
  String get voiceBackupRestored => 'تمت استعادة الصوت من النسخة الاحتياطية';

  @override
  String get voiceBackupFailed =>
      'لم تنجح النسخة الاحتياطية للصوت. لم يتغيّر شيء.';

  @override
  String get naturalVoiceFailed =>
      'تعذّر تثبيت الصوت. الحيوان ما زال يتكلم بصوت الهاتف.';

  @override
  String get piperVoiceTitle => 'صوت سريع للمحادثة';

  @override
  String get piperVoiceArTitle => 'الصوت العربي السريع';

  @override
  String get piperVoiceEnTitle => 'الصوت الإنجليزي السريع';

  @override
  String get piperVoiceDesc =>
      'صوت أخف يبدأ النطق فور ظهور نص المحادثة تقريباً، بلا توقفات طويلة عند الفواصل. الصوت الطبيعي يبقى مسؤولاً عن كل الجمل الأخرى. تنزيل واحد 67 ميغابايت لكل لغة.';

  @override
  String get piperVoiceOn => 'مشغّل — ردود المحادثة بالصوت السريع';

  @override
  String get piperVoiceOff => 'متوقف — ردود المحادثة بالصوت الطبيعي';

  @override
  String get piperVoiceInstalling => 'جارٍ تثبيت الصوت السريع…';

  @override
  String piperVoiceInstallingPercent(int percent) {
    return 'جارٍ تثبيت الصوت السريع… $percent%';
  }

  @override
  String get piperVoiceFailed =>
      'تعذّر تثبيت الصوت السريع. الحيوان يتكلم كما كان من قبل.';

  @override
  String get piperVoiceFromFile => 'تثبيت من ملف';

  @override
  String get piperVoiceRemove => 'إزالة الصوت السريع';

  @override
  String get naturalVoiceNote => 'كلام الحيوان يُنتَجه نموذج على هذا الجهاز.';

  @override
  String get helpUnderstandTitle => 'ساعدني أفهم';

  @override
  String get legalSpeechTitle => 'صوت الحيوان';

  @override
  String get legalSpeechBody =>
      'كلام الحيوان يُولَّده نموذج، وليس تسجيلاً لشخص. الافتراضي هو صوت هاتفك. إن ثبّتت الصوت العربي الطبيعي الاختياري، فإن نموذجاً على هذا الجهاز يولّد الكلام، ولا يُرسل شيء إلى الخارج.';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navTalk => 'تحدّث';

  @override
  String get navCalm => 'هدوء';

  @override
  String get navDay => 'يومي';

  @override
  String get navMore => 'المزيد';

  @override
  String get calmIntro =>
      'أدوات لهذه اللحظة. كل واحدة شاشة واحدة، ولا شيء فيها مطلوب منك.';

  @override
  String get calmNowSection => 'الآن';

  @override
  String get calmSensesSection => 'حواسي';

  @override
  String get moreTitle => 'المزيد';

  @override
  String get moreAppSection => 'التطبيق';

  @override
  String get moreInfoSection => 'معلومات';

  @override
  String get moreWardrobeDesc => 'قبعات وأطواق ومعاطف.';

  @override
  String get moreWeeklyDesc => 'الأرقام التي سجّلتها هذا الأسبوع.';

  @override
  String get moreMedicineDesc => 'مواعيد دوائك، وهل أخذت كل جرعة.';

  @override
  String get settingsSubtitle =>
      'اللغة، الصوت، وضع الأطفال، البيانات، ورمز الوالدين.';

  @override
  String get speakLanguageTitle => 'لغة حديث الحيوان';

  @override
  String get speakLanguageAuto => 'اتبع لغة التطبيق';

  @override
  String get speakLanguageDesc =>
      'الصوت المحمّل يتحدث 31 لغة. اختر واحدة أو دعه يتبع التطبيق. أي لغة لا يعرفها الصوت المحمّل يقرأها صوت الهاتف.';

  @override
  String get speakLanguageFallback =>
      'غير موجودة في الصوت المحمّل. يقرأها صوت الهاتف.';

  @override
  String get speakLanguageInterfaceNote =>
      'قوائم التطبيق بالعربية والإنجليزية، ويمكن للحيوان أن يتحدث أي لغة في هذه القائمة.';

  @override
  String get speakLanguageAutoHint =>
      'يتبع لغة التطبيق، فتأخذ العربية حيواناً عربياً.';

  @override
  String get speakLanguageMore => 'لغات أخرى';

  @override
  String get introTitle => 'ما الذي يستطيع AnimAi فعله';

  @override
  String get introSubtitle => 'أربع صفحات قصيرة. يمكنك التخطي في أي وقت.';

  @override
  String get introNext => 'التالي';

  @override
  String get introSkip => 'تخطي';

  @override
  String get introDone => 'ابدأ';

  @override
  String get introCard1Title => 'حيوان يتحدث';

  @override
  String get introCard1Body =>
      'تحدث إلى AnimAi بالعربية أو الإنجليزية. يرد بصوت طبيعي بـ٣١ لغة.';

  @override
  String get introCard2Title => 'يتذكر يومك';

  @override
  String get introCard2Body =>
      'مفكرة، ورسائل مغلقة تفتحها بعد ٣٠ يوماً، وإجابات عن الماء والخطوات والتذكيرات من هذا الهاتف.';

  @override
  String get introCard3Title => 'لعب وهدوء';

  @override
  String get introCard3Body =>
      'ثلاث ألعاب بلا مؤقت ولا نقاط. وتبويب للهدوء، ومشية مشتركة، وتقرير أسبوعي لولي الأمر.';

  @override
  String get introCard4Title => 'خصوصية بالتصميم';

  @override
  String get introCard4Body =>
      'وضع الأطفال بمفتاح PIN وبلا إعلانات. المحادثة والصور والرسائل تبقى على الجهاز. بلا حساب.';

  @override
  String get introReopen => 'كيف يعمل AnimAi';

  @override
  String get storeLinkTitle => 'حمّل AnimAi من Google Play';

  @override
  String get storeLinkBody => 'افتح الرابط أو انسخه أو امسح رمز QR للمشاركة.';

  @override
  String get storeLinkCopy => 'نسخ الرابط';

  @override
  String get storeLinkCopied => 'تم نسخ الرابط';

  @override
  String get storeLinkOpen => 'فتح صفحة المتجر';

  @override
  String get storeLinkUnavailable => 'رابط المتجر غير مهيأ بعد.';

  @override
  String get trialTitle => 'جرّب AnimAi+ مجاناً ٢١ يوماً';

  @override
  String get trialBody =>
      'كل المزايا مفتوحة خلال التجربة. بعد ٢١ يوماً يحتفظ AnimAi+ بلا إعلانات والدماغ المنزَّل والخزانة كاملة. الحيوان والمحادثة والمفكرة تبقى مجانية.';

  @override
  String get trialBadge => 'تجربة مجانية · ٢١ يوماً';

  @override
  String trialRemaining(int days) {
    return 'بقي $days يوم من التجربة';
  }

  @override
  String get trialEnded => 'انتهت التجربة';

  @override
  String get premiumLimitsTitle => 'ما يضيفه AnimAi+';

  @override
  String get premiumLimitBrain => 'الدماغ المنزَّل، بإجابات أفضل';

  @override
  String get premiumLimitWardrobe => 'الخزانة كاملة، لا بضع قطع';

  @override
  String get premiumLimitAds => 'بلا إعلانات إطلاقاً';

  @override
  String get premiumNeverLocked =>
      'لا يقف خلف هذا أبداً: الحيوان، والمحادثة، والذاكرة، والرسائل، والمفكرة، والصوت الطبيعي، ووضع الأطفال، والهدوء، وكل تذكير.';

  @override
  String get premiumNotNow => 'ليس الآن';

  @override
  String get premiumSeePlans => 'انظر الخطط';

  @override
  String get premiumLimitSheetTitle => 'هذا يحتاج AnimAi+';

  @override
  String premiumLimitSheetBody(String feature) {
    return '$feature من AnimAi+. كل ما لديك الآن يبقى كما هو تماماً.';
  }

  @override
  String get careDiary => 'المفكرة';

  @override
  String get careFocus => 'تركيز';

  @override
  String get companionModeAdult => 'بالغ';

  @override
  String get companionModeAdultDesc =>
      'شريط الكبار: الأكل والماء أولاً، ثم ملفاتك وصفحة المفكرة ومؤقت تركيز.';

  @override
  String get documentListen => 'اقرأ بصوت';

  @override
  String get documentListenStop => 'أوقف القراءة';

  @override
  String get brainWhereUsed => 'أين يستعمله التطبيق';

  @override
  String get brainWhereUsedBody =>
      'ردود المحادثة، والتعليقات القصيرة، وصياغة ملخص يومك. لا شيء هنا يعمل على سيرفر.';

  @override
  String get brainWhereUsedLongForm =>
      'يكتب أيضاً صفحات المفكرة وحكايات النوم، وهذه تحتاج جملاً ما زالت تشير إلى بعضها حتى آخر سطر.';

  @override
  String brainRuntime(String runtime, String params) {
    return 'المحرّك: $runtime · $params بارامتر';
  }

  @override
  String get brainMemoryTitle => 'دماغ الذاكرة';

  @override
  String get brainMemoryBody =>
      'نوع ثانٍ من الأدمغة. لا يكتب جملاً، بل يحوّلها إلى نقاط، فيجد ما قصدته حتى لو استعملت كلمات مختلفة. يعمل كله على هذا الهاتف.';

  @override
  String get brainMemoryNotInstalled =>
      'غير مثبّت. حتى يُثبَّت، يتذكر الحيوان بمطابقة الكلمات، وهذا يفوّت إعادة الصياغة.';

  @override
  String brainMemoryInstalled(int lines, int dimensions) {
    return 'يعمل: $lines سطراً محفوظاً، $dimensions بُعداً.';
  }

  @override
  String get brainMemoryInstall => 'تثبيت دماغ الذاكرة';

  @override
  String get brainMemoryDelete => 'إزالة دماغ الذاكرة';

  @override
  String get brainMemoryDeleteConfirm =>
      'إزالة دماغ الذاكرة؟ السطور المحفوظة تبقى على الجهاز لكنها تتوقف عن البحث بالمعنى.';

  @override
  String get brainMemoryTokenTitle => 'يلزم رمز Hugging Face';

  @override
  String get brainMemoryTokenBody =>
      'EmbeddingGemma نموذج مقيّد: التحميل يحتاج حساب Hugging Face مجاني ورمز وصول بعد قبول رخصة Gemma. الرمز يُستعمل لهذا التحميل فقط ولا يُحفظ.';

  @override
  String get brainMemoryTokenField => 'رمز الوصول (hf_…)';

  @override
  String get brainMemoryUse => 'تحميل';

  @override
  String get brainMemoryUnavailable => 'تعذّر تحميل هذا الدماغ على هذا الجهاز.';

  @override
  String get medicineTitle => 'الدواء';

  @override
  String get medicineIntro =>
      'المواعيد التي أدخلتها أنت. التطبيق يذكّر فقط، ولا يقترح جرعة ولا يعرف الدواء.';

  @override
  String get medicineEmpty => 'لا يوجد دواء بعد.';

  @override
  String get medicineAdd => 'إضافة دواء';

  @override
  String get medicineName => 'الاسم';

  @override
  String get medicineNameHint => 'مثال: دواء الضغط';

  @override
  String get medicineTimes => 'المواعيد';

  @override
  String get medicineAddTime => 'إضافة موعد';

  @override
  String get medicineEveryHours => 'كل كم ساعة';

  @override
  String get medicineRemaining => 'الكمية المتبقية';

  @override
  String get medicineRemainingHint => 'اتركه فارغاً إن لم تكن تتابعها';

  @override
  String get medicineNextDose => 'الجرعة القادمة';

  @override
  String get medicineNoDose => 'لا موعد';

  @override
  String get medicineTaken => 'أخذتها';

  @override
  String get medicineUndo => 'تراجع';

  @override
  String get medicineTakenAt => 'أُخذت';

  @override
  String get medicineMissed => 'جرعات فائتة خلال ٢٤ ساعة';

  @override
  String get medicineNoneMissed => 'لا جرعة فائتة خلال ٢٤ ساعة.';

  @override
  String get medicineSupplyLow => 'الكمية على وشك الانتهاء';

  @override
  String get medicineRunsOut => 'تنتهي في';

  @override
  String get medicineDelete => 'حذف';

  @override
  String get medicineDeleteConfirm => 'حذف هذا الدواء وجدوله؟';

  @override
  String get medicineSave => 'حفظ';

  @override
  String get medicineCancel => 'إلغاء';

  @override
  String get medicineNeedsTime => 'أضف موعداً واحداً على الأقل.';

  @override
  String get medicineNeedsName => 'أدخل اسماً.';

  @override
  String get medicineScheduleDaily => 'في مواعيد ثابتة';

  @override
  String get medicineScheduleHourly => 'كل عدد من الساعات';

  @override
  String get medicineDisclosure =>
      'هذا تذكير وليس جهازاً طبياً. اتبع وصفة طبيبك.';

  @override
  String medicineNotifTitle(Object name) {
    return 'وقت الدواء: $name';
  }

  @override
  String get medicineNotifBody => 'حان موعد جرعتك. افتح التطبيق لتسجيلها.';

  @override
  String get invoiceConfirmTitle => 'راجع الأرقام';

  @override
  String get invoiceConfirmIntro =>
      'هذه الأرقام قُرئت من صورة، وكل واحد منها قد يكون خاطئاً. صحّح ما لا يطابق الورقة قبل التأكيد.';

  @override
  String get invoiceLines => 'الأسطر';

  @override
  String get invoiceAddLine => 'إضافة سطر';

  @override
  String get invoiceLineLabel => 'ما هو مكتوب';

  @override
  String get invoiceLineAmount => 'المبلغ';

  @override
  String get invoiceLineKind => 'ما يمثله هذا السطر';

  @override
  String get invoiceLineDelete => 'حذف هذا السطر';

  @override
  String get invoiceCurrency => 'العملة (اختياري)';

  @override
  String get invoicePrintedTotal => 'الإجمالي المطبوع على الفاتورة';

  @override
  String get invoicePrintedTotalHint =>
      'اتركه فارغاً إن لم يكن للفاتورة إجمالي';

  @override
  String get invoiceItemsSum => 'المشتريات';

  @override
  String get invoiceTaxSum => 'الضريبة';

  @override
  String get invoiceDiscountSum => 'الخصم';

  @override
  String get invoiceExpectedTotal => 'مجموع الأسطر';

  @override
  String get invoiceDeclaredTotal => 'الإجمالي المطبوع';

  @override
  String get invoiceMatches => 'الأسطر تطابق الإجمالي المطبوع.';

  @override
  String invoiceOverBy(Object amount) {
    return 'الفاتورة تطلب $amount أكثر مما تجمعه أسطرها.';
  }

  @override
  String invoiceUnderBy(Object amount) {
    return 'الفاتورة تطلب $amount أقل مما تجمعه أسطرها.';
  }

  @override
  String get invoiceNoTotal =>
      'لم يُعثر على إجمالي، فلا يوجد ما يُقارن به. أضفه أعلاه إن كان للفاتورة إجمالي.';

  @override
  String get invoiceCannotKnow =>
      'التطبيق يجمع فقط ما أكّدته أنت. لا يعرف نسب الضريبة ولا الأسعار ولا إن كان الخصم مقصوداً.';

  @override
  String get invoiceDiscard => 'تجاهل';

  @override
  String get invoiceConfirmAction => 'تأكيد هذه الأرقام';

  @override
  String get invoiceKindItem => 'مشترى';

  @override
  String get invoiceKindSubtotal => 'مجموع فرعي';

  @override
  String get invoiceKindTax => 'ضريبة';

  @override
  String get invoiceKindDiscount => 'خصم';

  @override
  String get invoiceKindTotal => 'إجمالي';

  @override
  String get invoiceKindOther => 'خارج المجموع';

  @override
  String get invoiceRowAction => 'راجع فاتورة';

  @override
  String get invoiceRowDesc =>
      'صوّر فاتورة وتحقّق من حسابها. كل رقم تؤكّده أنت أولاً.';

  @override
  String get invoiceCameraFailed =>
      'لم تُرجع الكاميرا صورة. حاول مرة أخرى، أو تأكّد أن التطبيق مسموح له بالكاميرا.';

  @override
  String get documentOtherScript => 'يبدو أنها بخط آخر';

  @override
  String documentOtherScriptBody(String found, String chosen) {
    return 'حروف هذه الصفحة تشبه $found، لكنها قُرئت على أنها $chosen. قراءة صفحة بخطأ في الخط لا تُخرج رموزاً ظاهرة، بل كلمات مختلفة تبدو صحيحة. أتريد قراءتها مرة أخرى بـ$found؟';
  }

  @override
  String get documentKeepReading => 'أبقِ هذه القراءة';

  @override
  String get documentReadAgain => 'اقرأها مرة أخرى';

  @override
  String get translateTitle => 'الترجمة';

  @override
  String get translateSubtitle => 'الصق نصاً أو اكتبه وترجمه على الهاتف.';

  @override
  String get translateFrom => 'من';

  @override
  String get translateTo => 'إلى';

  @override
  String get translateSameLanguage => 'اللغتان واحدة. اختر لغة أخرى.';

  @override
  String get translateAction => 'ترجم';

  @override
  String get translateClear => 'مسح';

  @override
  String get translateInputHint => 'النص المراد ترجمته';

  @override
  String get translatePackNote =>
      'كلماتك تُترجم على الهاتف ولا تُرسل إلى أي مكان. أول مرة تستعمل فيها لغة، تُنزَّل حزمة Google لتلك اللغة مرة واحدة، نحو ٣٠ ميغابايت لكل لغة.';

  @override
  String get translatePackAskTitle => 'أننزّل حزمة اللغة؟';

  @override
  String translatePackAskBody(String from, String to) {
    return 'الترجمة من $from إلى $to تحتاج حزمة Google على الجهاز لواحدة من اللغتين أو لكلتيهما، نحو ٣٠ ميغابايت لكل واحدة. تُنزَّل مرة واحدة ثم تعمل بلا اتصال. نصّك لا يُرسل.';
  }

  @override
  String get translatePackDownload => 'تنزيل';

  @override
  String get translatePackWait => 'بانتظار اتصال';

  @override
  String get translatePackMissing =>
      'لا ترجمة بعد: ما زال يلزم تنزيل حزمة اللغة.';

  @override
  String get translatePackFailed =>
      'تعذّر تنزيل الحزمة. تحقّق من الاتصال وحاول مرة أخرى.';

  @override
  String get translateUnchanged =>
      'أعاد الهاتف النص كما هو، أي أنه لم يستطع ترجمته. جرّب جزءاً أقصر.';

  @override
  String get translateUnsupported => 'إحدى اللغتين غير متاحة.';

  @override
  String get translateFailed =>
      'لم تكتمل الترجمة. حاول مرة أخرى، أو جرّب جزءاً أقصر.';

  @override
  String translatePartial(int done, int total) {
    return 'تُرجم $done من $total أجزاء. الباقي تعذّر.';
  }

  @override
  String get translateEmptyInput => 'لا يوجد نص للترجمة بعد.';

  @override
  String get translateResultTitle => 'الترجمة';

  @override
  String get translateRowAction => 'ترجمة نص';

  @override
  String translateRowDesc(int count) {
    return 'بين $count لغة، على الهاتف، دون أن يخرج النص منه.';
  }

  @override
  String get translatePackWaitWifi =>
      'حزمة اللغة تنتظر شبكة Wi-Fi. يمكنك السماح بتنزيلها عبر بيانات الجوال بدلاً من ذلك.';

  @override
  String get translatePackUseDataTitle => 'أننزّلها عبر بيانات الجوال؟';

  @override
  String get translatePackUseDataBody =>
      'حجم الحزمة نحو ٣٠ ميغابايت، وهذه بيانات جوالك لا شبكة Wi-Fi. تُنزَّل مرة واحدة.';

  @override
  String get translatePackUseData => 'استخدم بيانات الجوال';
}
