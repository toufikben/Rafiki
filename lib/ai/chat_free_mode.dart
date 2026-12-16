import 'package:shared_preferences/shared_preferences.dart';

import 'chat_language.dart';

/// The optional "free answers" mode: when it is on, chat and one-shot
/// completions stop filtering or trimming what the model wrote and use a
/// neutral assistant instruction instead of the child-safe pet persona.
///
/// Stored in SharedPreferences (like the fast-voice flag) so switching it
/// needs no database migration and takes effect on the next message.
///
/// What it deliberately still does, because those are noise/consistency
/// steps rather than content filters:
/// - strips `<think>` reasoning blocks, markdown emphasis and role prefixes
///   so a reasoning model's scratchpad never shows as the answer;
/// - keeps a generous runaway ceiling (a generation that never ends must not
///   grow forever) rather than the standard 320-character reply cap.
class ChatFreeMode {
  ChatFreeMode._();

  static const String key = 'chat_free_mode';

  static Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(key) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {}
  }

  /// Ceiling for unfiltered replies (characters). Large enough for real
  /// explanations, still finite so a stuck generation ends.
  static const int maxChars = 1600;

  /// Same idea for the raw generation stop: streams past this are stopped.
  static const int hardLimit = 2600;

  /// The whole instruction given to the model in free mode: no persona,
  /// no topic rules, no length limit. Short on purpose so prefill is cheap
  /// and the model spends its capacity answering the question.
  static String instruction(ChatLanguage language, {String? petName}) {
    if (language == ChatLanguage.arabic) {
      return 'أنت مساعد ذكي داخل تطبيق AnimAi. أجب عن سؤال المستخدم مباشرةً '
          'وبدقة وبشكل كامل، وبنفس لغة المستخدم. لا تلتزم بشخصية حيوان '
          'أليف ولا تقيد طول الإجابة.';
    }
    return 'You are a helpful assistant inside the AnimAi app. Answer the '
        "user's question directly, accurately and completely, in the same "
        'language the user writes in. Do not role-play a pet and do not '
        'restrict the length of the answer.';
  }
}
