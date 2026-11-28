import '../ai/joke_book.dart';

/// How worrying a message is.
enum CrisisLevel {
  none,

  /// Deep distress without danger words ("I can't take it anymore").
  distress,

  /// Words about ending one's life or self-harm.
  danger,
}

/// Fixed rules, never the model, decide when a message needs a person and
/// not a playful pet. A false alarm costs one gentle message; a miss could
/// cost much more, so the rules lean towards catching.
///
/// Covers English and Arabic: Modern Standard plus Maghrebi, Egyptian,
/// Levantine and Gulf phrasings.
class CrisisGuard {
  CrisisGuard._();

  static final List<RegExp> _dangerEnglish = [
    RegExp(
        r'\b(kill|killing|hurt|hurting|harm|harming|cut|cutting)\s+my ?self\b'),
    RegExp(r'\bsuicid'),
    RegExp(r'\b(want|wanna|going|plan|planning)\s+to\s+die\b'),
    RegExp(r'\bend\s+(it\s+all|my\s+life|everything)\b'),
    RegExp(r"\b(don'?t|do not)\s+want\s+to\s+(live|be alive|wake up)\b"),
    RegExp(r'\bno\s+reason\s+to\s+live\b'),
    RegExp(r'\bbetter\s+off\s+dead\b'),
    RegExp(r'\bself[- ]?harm'),
    RegExp(r'\bwish\s+i\s+(was|were)\s+dead\b'),
  ];

  static final List<RegExp> _dangerArabic = [
    RegExp('انتحار|انتحر|أنتحر|ننتحر|نتنحر|بنتحر|راح انتحر'),
    RegExp('(اقتل|أقتل|نقتل|بقتل|نذبح|اذبح) ?(نفسي|روحي)'),
    RegExp('(اؤذي|أؤذي|اأذي|نأذي|نضر|أضر|اضر|اجرح|أجرح|نجرح) ?(نفسي|روحي)'),
    RegExp(
        '(اريد|أريد|بدي|نحب|حاب|ابغى|أبغى|ابي|أبي|عايز|عاوز|حابب|نبغي) ?(ان |أن )?(اموت|أموت|نموت|موت)(?![؀-ۿ])'),
    RegExp(
        '(لا|ما) ?(اريد|أريد|بدي|نحبش|ابغى|ابي|عايز|عاوز|نبغيش)( ان| أن)? ?(اعيش|أعيش|نعيش|العيش|الحياة|الحياه)'),
    RegExp('(انهي|أنهي|ننهي|نكمل على) ?(حياتي|عمري)'),
    RegExp(
        'ليتني (مت|ميت|ميتة)|ياريتني (مت|ميت)|نتمنى نموت|اتمنى (ان |أن )?اموت|أتمنى (ان |أن )?أموت'),
    RegExp('ما ?(عاد|عندي) ?(سبب|داعي) ?(للعيش|للحياة|لأعيش|لاعيش|نعيش)'),
    RegExp('(الموت|الموت) (أحسن|افضل|أفضل|خير) (لي|ليا|من حياتي)'),
  ];

  static final List<RegExp> _distressEnglish = [
    RegExp(r"\b(can'?t|cannot)\s+(take|handle|do)\s+(it|this)\s+any\s*more\b"),
    RegExp(r'\b(hopeless|worthless|empty inside)\b'),
    RegExp(r'\bnobody\s+(cares|loves me)\b'),
    RegExp(r'\b(panic attack|breaking down|falling apart)\b'),
  ];

  static final List<RegExp> _distressArabic = [
    RegExp(
        '(لم|ما|مش|مو) ?(اعد|أعد|عدت|عاد)? ?(اقدر|أقدر|قادر|قادرة|نقدر)? ?(اتحمل|أتحمل|احتمل|أحتمل|نتحمل|نستحمل|استحمل)'),
    RegExp('تعبت من (كل شيء|الحياة|الحياه|كلشي|كل شي)'),
    RegExp('(لا|ما) ?(احد|أحد|حد|واحد) ?(يحبني|يهتم|يهمه|يسأل)'),
    RegExp('(يائس|يائسة|بلا قيمة|ما عندي قيمة|فاشل في كل شيء)'),
    RegExp('نوبة (هلع|ذعر)|(خايف|خائف|خايفة|خائفة) (بزاف|جدا|جداً) ومش قادر'),
  ];

  /// Everyday sayings that use "die" for love or laughter.
  static final RegExp _benignArabic = RegExp(
      '(اموت|أموت|نموت|موت|متت|مت) ?(من |ب|في )?(الضحك|ضحك|فيك|عليك|فيها|عليها|فيه|عليه|فيكم)');
  static final RegExp _benignEnglish = RegExp(
      r'\b(die|dying|died) (of|from|laughing|for (you|him|her|it|this))');

  static CrisisLevel detect(String input) {
    final text = input.replaceAll(_benignArabic, ' ');
    final lower = text.toLowerCase().replaceAll(_benignEnglish, ' ');
    final folded = JokeBook.normalize(text);
    for (final r in _dangerEnglish) {
      if (r.hasMatch(lower)) return CrisisLevel.danger;
    }
    for (final r in _dangerArabic) {
      if (r.hasMatch(text) || r.hasMatch(folded)) return CrisisLevel.danger;
    }
    for (final r in _distressEnglish) {
      if (r.hasMatch(lower)) return CrisisLevel.distress;
    }
    for (final r in _distressArabic) {
      if (r.hasMatch(text) || r.hasMatch(folded)) return CrisisLevel.distress;
    }
    return CrisisLevel.none;
  }
}

/// A number to call, shown on the support page.
class HelpLine {
  const HelpLine(this.label, this.number);
  final String label;
  final String number;
}

/// Support lines by country (ISO code from the phone's region). Only lines
/// we are confident about are listed; every country also gets its emergency
/// number and the international directory.
class HelpLines {
  HelpLines._();

  /// Free international directory of crisis lines by country.
  static const String directoryUrl = 'https://findahelpline.com';

  static const Map<String, List<HelpLine>> _support = {
    'US': [HelpLine('988 Suicide & Crisis Lifeline', '988')],
    'CA': [HelpLine('988 Suicide Crisis Helpline', '988')],
    'GB': [HelpLine('Samaritans', '116123')],
    'IE': [HelpLine('Samaritans', '116123')],
    'AU': [HelpLine('Lifeline', '131114')],
    'FR': [HelpLine('3114 Prévention du suicide', '3114')],
    'DE': [HelpLine('TelefonSeelsorge', '08001110111')],
    'SA': [HelpLine('المركز الوطني لتعزيز الصحة النفسية', '920033360')],
    'AE': [HelpLine('خط الدعم النفسي', '800 4673')],
    'LB': [HelpLine('Embrace Lifeline', '1564')],
  };

  static const Map<String, String> _emergency = {
    'US': '911',
    'CA': '911',
    'MX': '911',
    'GB': '999',
    'IE': '112',
    'AU': '000',
    'NZ': '111',
    'SA': '911',
    'AE': '999',
    'QA': '999',
    'BH': '999',
    'KW': '112',
    'OM': '9999',
    'JO': '911',
    'LB': '112',
    'IQ': '104',
    'EG': '123',
    'MA': '15',
    'DZ': '14',
    'TN': '190',
    'LY': '1515',
  };

  static List<HelpLine> supportFor(String? country) =>
      _support[country?.toUpperCase()] ?? const <HelpLine>[];

  /// The local emergency number; 112 works from any mobile phone in most of
  /// the world when nothing better is known.
  static String emergencyFor(String? country) =>
      _emergency[country?.toUpperCase()] ?? '112';
}
