import 'dart:async';

import 'package:flutter_gemma/flutter_gemma.dart';

import '../core/models/pet_state.dart';
import '../core/utils/diag_log.dart';
import 'chat_fallback_policy.dart';
import 'chat_language.dart';
import 'chat_memory.dart';
import 'pet_action.dart';
import 'recommended_models.dart';
import 'reply_guard.dart';

/// On-device chat adapter backed by a small LiteRT-LM model when installed.
///
/// The app remains usable without a model file: the stream falls back to a
/// local deterministic companion response.
///
/// Design notes, each one a bug the previous version had:
/// - replies **stream** token by token, so the user sees the pet "typing";
/// - stopping uses the engine's own `stopGeneration`, keeps the session, and
///   never puts the next message on a 30-second fallback cooldown;
/// - the persona and what the pet remembers live in the system instruction,
///   and the vitals are sent only when they changed, so the context window is
///   spent on conversation instead of a status line repeated every turn;
/// - the session is rebuilt when the context budget is spent, the backend
///   changes, or a different model is installed;
/// - thinking is turned off and any `<think>` block is stripped, so a
///   reasoning model never shows its scratchpad as the pet's words;
/// - one generation at a time: a second send waits for the first.
class LocalChatService {
  LocalChatService({
    this.maxTokens = 2048,
    this.contextBudgetChars = 4200,
    this.failedInitCooldown = const Duration(seconds: 20),
  });

  final int maxTokens;

  /// Roughly 3.5 characters per token for mixed Arabic/English: past this many
  /// characters of conversation the session is rebuilt from memory.
  final int contextBudgetChars;
  final Duration failedInitCooldown;

  InferenceChat? _chat;
  bool _modelAvailable = false;
  bool _sessionIsGpu = false;
  String? _sessionModel;
  int _sessionChars = 0;
  String? _lastStatus;
  DateTime? _lastFailedInit;
  bool _cancelRequested = false;
  bool _generating = false;
  Future<void> _lock = Future.value();

  bool get isModelAvailable => _modelAvailable;
  bool get isGenerating => _generating;

  /// The action menu handed to the model on every session.
  ///
  /// Built once from [PetAction.schemas] so the declarations the model sees
  /// and the parser that validates its answer cannot drift apart.
  static final List<Tool> _tools = PetAction.schemas.entries
      .map((entry) => Tool(
            name: entry.key,
            description: _toolDescriptions[entry.key] ?? entry.key,
            parameters: entry.value,
          ))
      .toList(growable: false);

  static const Map<String, String> _toolDescriptions = {
    'add_reminder': 'Set a reminder that rings later.',
    'add_task': 'Add something to the person\'s task list.',
    'log_mood': 'Record how the person says they feel.',
    'start_breathing': 'Start a guided breathing session.',
    'remember_fact': 'Store a lasting fact about the person.',
    'change_behavior': 'Do something physical right now.',
  };

  /// True when a model is installed and selected, whether or not a session
  /// is open yet.
  bool get hasActiveModel => FlutterGemma.activeModelSpec != null;

  static String _short(Object error) {
    final text = '$error'.replaceAll(RegExp(r'\s+'), ' ');
    return text.length <= 160 ? text : '${text.substring(0, 160)}…';
  }

  /// Forgets the open session (after a model install/uninstall or a backend
  /// switch) and lets the next message build a fresh one immediately.
  Future<void> invalidate() async {
    await _closeChat();
    _lastFailedInit = null;
  }

  Future<bool> _ensureSession({
    required bool preferGpu,
    required String systemInstruction,
  }) async {
    final activeName = FlutterGemma.activeModelSpec?.name;
    final reusable = _chat != null &&
        _sessionIsGpu == preferGpu &&
        _sessionModel == activeName &&
        _sessionChars < contextBudgetChars;
    if (reusable) return true;
    await _closeChat();
    if (activeName == null) return false;
    final failed = _lastFailedInit;
    if (failed != null &&
        DateTime.now().difference(failed) < failedInitCooldown) {
      return false;
    }
    try {
      // CPU by default: the OpenCL GPU accelerator segfaults (SIGSEGV in
      // libLiteRtOpenClAccelerator.so) during engine creation on several
      // Mali/Adreno devices — verified via on-device tombstone. GPU stays
      // available as an explicit opt-in for phones whose drivers cope.
      final model = await FlutterGemma.getActiveModel(
        maxTokens: maxTokens,
        preferredBackend:
            preferGpu ? PreferredBackend.gpu : PreferredBackend.cpu,
      );
      _chat = await model.createChat(
        temperature: 0.8,
        topK: 40,
        topP: 0.95,
        randomSeed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
        maxOutputTokens: 120,
        isThinking: false,
        modelType: FlutterGemma.activeModelSpec?.modelType,
        systemInstruction: systemInstruction,
      );
      _modelAvailable = true;
      _sessionIsGpu = preferGpu;
      _sessionModel = activeName;
      _sessionChars = systemInstruction.length;
      _lastStatus = null;
      DiagLog.event(
        'chat-engine: session ready ($activeName, ${preferGpu ? 'gpu' : 'cpu'})',
      );
      return true;
    } catch (error) {
      _chat = null;
      _modelAvailable = false;
      _lastFailedInit = DateTime.now();
      DiagLog.event('chat-engine: fallback (${_short(error)})');
      return false;
    }
  }

  /// Streams the pet's reply. Each event is the whole reply so far (not a
  /// delta), already cleaned, so the UI can simply show the latest value.
  Stream<String> stream({
    required PetState pet,
    required String text,
    ChatMemory? memory,
    String? userLanguage,
    bool preferGpu = false,
    List<String> notes = const <String>[],
    bool useModel = true,
  }) {
    final controller = StreamController<String>();
    final previous = _lock;
    final done = Completer<void>();
    _lock = done.future;
    () async {
      await previous;
      try {
        await _run(
          controller: controller,
          pet: pet,
          text: text,
          memory: memory,
          userLanguage: userLanguage,
          preferGpu: preferGpu,
          notes: notes,
          useModel: useModel,
        );
      } finally {
        _generating = false;
        done.complete();
        await controller.close();
      }
    }();
    return controller.stream;
  }

  /// Convenience for callers that want the final text only.
  Future<String> send({
    required PetState pet,
    required String text,
    ChatMemory? memory,
    String? userLanguage,
    bool preferGpu = false,
  }) async {
    var last = '';
    await for (final value in stream(
      pet: pet,
      text: text,
      memory: memory,
      userLanguage: userLanguage,
      preferGpu: preferGpu,
    )) {
      last = value;
    }
    return last;
  }

  Future<void> _run({
    required StreamController<String> controller,
    required PetState pet,
    required String text,
    ChatMemory? memory,
    String? userLanguage,
    required bool preferGpu,
    List<String> notes = const <String>[],
    bool useModel = true,
  }) async {
    // Kids mode: the simple built-in brain only, never the model.
    if (!useModel) {
      controller.add(ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory));
      return;
    }
    final detected = ChatLanguageDetector.detect(text);
    final language = detected == ChatLanguage.unknown
        ? (userLanguage == 'ar' ? ChatLanguage.arabic : ChatLanguage.english)
        : detected;
    final ready = await _ensureSession(
      preferGpu: preferGpu,
      systemInstruction: systemInstruction(pet, memory, language),
    );
    final chat = _chat;
    if (!ready || chat == null) {
      DiagLog.event('chat: fallback (no session)');
      controller.add(
        ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory),
      );
      return;
    }

    _cancelRequested = false;
    _generating = true;
    final turn = _turnText(pet, text, language, notes);
    final buffer = StringBuffer();
    var shown = '';
    try {
      await chat.addQueryChunk(Message(text: turn, isUser: true));
      await for (final response in chat.generateChatResponseAsync()) {
        if (_cancelRequested) break;
        if (response is TextResponse) {
          buffer.write(response.token);
          final cleaned = ReplyGuard.clean(buffer.toString());
          if (cleaned != shown && cleaned.isNotEmpty) {
            shown = cleaned;
            controller.add(shown);
          }
          if (ReplyGuard.isTooLong(buffer.toString())) {
            await _stop(chat);
            break;
          }
        }
        // ThinkingResponse is deliberately ignored: the scratchpad is not
        // the pet's voice.
      }
      _sessionChars += turn.length + buffer.length;
      final finalText = ReplyGuard.finish(buffer.toString(), language);
      if (_cancelRequested) {
        if (shown.isNotEmpty) controller.add(ReplyGuard.trimToSentence(shown));
        return;
      }
      if (finalText == null) {
        DiagLog.event('chat: unusable model reply, fallback used');
        controller.add(
          ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory),
        );
        return;
      }
      if (finalText != shown) controller.add(finalText);
      DiagLog.event('chat: model reply sent');
    } catch (error) {
      if (_cancelRequested) return;
      DiagLog.event('chat: fallback after error (${_short(error)})');
      // A failed turn may have poisoned the session; rebuild next time.
      await _closeChat();
      controller.add(
        ChatFallbackPolicy.respond(pet: pet, text: text, memory: memory),
      );
    }
  }

  /// Asks the model for one short line on its own (a joke, a thought) in a
  /// throwaway session, so the conversation history is not disturbed.
  /// Returns null when no model is available or the line is unusable.
  Future<String?> oneShot({
    required String instruction,
    required ChatLanguage language,
    bool preferGpu = false,
    int maxOutputTokens = 80,
    int maxChars = 180,
    ModelRecommendation? preferModel,
  }) async {
    if (!hasActiveModel || _generating) return null;
    // A long-form task (a diary page, a bedtime story) asks for the model the
    // router thinks it deserves. If that model is not the one currently
    // loaded, the request is declined rather than silently answered by a
    // model too small for it: the caller falls back to its template, which is
    // a better outcome than a rambling three-sentence story from a 230M.
    if (preferModel != null &&
        FlutterGemma.activeModelSpec?.name != preferModel.id) {
      DiagLog.event(
        'one-shot: declined, ${preferModel.id} is not the active model',
      );
      return null;
    }
    final previous = _lock;
    final done = Completer<void>();
    _lock = done.future;
    await previous;
    InferenceChat? chat;
    try {
      _generating = true;
      final model = await FlutterGemma.getActiveModel(
        maxTokens: 768,
        preferredBackend:
            preferGpu ? PreferredBackend.gpu : PreferredBackend.cpu,
      );
      chat = await model.createChat(
        temperature: 1.0,
        topK: 64,
        topP: 0.95,
        randomSeed: DateTime.now().microsecondsSinceEpoch & 0x7fffffff,
        maxOutputTokens: maxOutputTokens,
        isThinking: false,
        modelType: FlutterGemma.activeModelSpec?.modelType,
      );
      await chat.addQueryChunk(Message(text: instruction, isUser: true));
      final buffer = StringBuffer();
      await for (final response in chat.generateChatResponseAsync()) {
        if (response is TextResponse) buffer.write(response.token);
        if (buffer.length > maxChars * 2) break;
      }
      return ReplyGuard.finish(buffer.toString(), language, maxChars: maxChars);
    } catch (error) {
      DiagLog.event('one-shot failed (${_short(error)})');
      return null;
    } finally {
      try {
        await chat?.close();
      } catch (_) {}
      _generating = false;
      done.complete();
    }
  }

  /// Asks the model whether the person's message is a request to *do*
  /// something, and returns the validated action if it is.
  ///
  /// This is the difference between a pet that answers and a pet that acts.
  /// The model gets the same persona and memory as a normal turn, plus the
  /// action menu, and is told to call a tool only when the message is a
  /// request. Anything it returns that [PetAction.parse] rejects comes back
  /// as null, and the caller falls back to the rule-based parser. A wrong
  /// action is worse than no action.
  ///
  /// Runs in a throwaway session so a tool call never pollutes the
  /// conversation history the chat is building.
  Future<PetAction?> detectAction({
    required PetState pet,
    required String text,
    ChatMemory? memory,
    String? userLanguage,
    bool preferGpu = false,
  }) async {
    if (!hasActiveModel || _generating) return null;
    final detected = ChatLanguageDetector.detect(text);
    final language = detected == ChatLanguage.unknown
        ? (userLanguage == 'ar' ? ChatLanguage.arabic : ChatLanguage.english)
        : detected;
    final previous = _lock;
    final done = Completer<void>();
    _lock = done.future;
    await previous;
    InferenceChat? chat;
    try {
      _generating = true;
      final model = await FlutterGemma.getActiveModel(
        maxTokens: 1024,
        preferredBackend:
            preferGpu ? PreferredBackend.gpu : PreferredBackend.cpu,
      );
      chat = await model.createChat(
        temperature: 0.1,
        topK: 20,
        topP: 0.9,
        randomSeed: DateTime.now().microsecondsSinceEpoch & 0x7fffffff,
        maxOutputTokens: 120,
        isThinking: false,
        modelType: FlutterGemma.activeModelSpec?.modelType,
        systemInstruction:
            '${systemInstruction(pet, memory, language)}\n${PetAction.instruction}',
        tools: _tools,
        supportsFunctionCalls: true,
        // The menu is offered, not forced: most messages are conversation,
        // and a model told it must call a tool will invent one.
        toolChoice: ToolChoice.auto,
      );
      await chat.addQueryChunk(Message(text: text, isUser: true));
      final now = DateTime.now();
      await for (final response in chat.generateChatResponseAsync()) {
        if (response is FunctionCallResponse) {
          final action =
              PetAction.parse(response.name, response.args, now: now);
          DiagLog.event(action == null
              ? 'action: rejected ${response.name}'
              : 'action: ${action.name}');
          return action;
        }
        if (response is ParallelFunctionCallResponse) {
          // The first valid call wins; the menu has no actions that should be
          // combined, and executing several at once is not worth the risk.
          for (final call in response.calls) {
            final action = PetAction.parse(call.name, call.args, now: now);
            if (action != null) return action;
          }
          return null;
        }
        // Text means the model chose to answer instead of acting.
        if (response is TextResponse) return null;
      }
      return null;
    } catch (error) {
      DiagLog.event('action: failed (${_short(error)})');
      return null;
    } finally {
      try {
        await chat?.close();
      } catch (_) {}
      _generating = false;
      done.complete();
    }
  }

  /// Stops an in-flight generation. The session survives and the next
  /// message goes straight back to the model.
  Future<void> cancelGeneration() async {
    _cancelRequested = true;
    final chat = _chat;
    if (chat != null) await _stop(chat);
  }

  Future<void> _stop(InferenceChat chat) async {
    try {
      await chat.stopGeneration();
    } catch (_) {
      // Older engines cannot stop mid-stream; drop the session instead.
      await _closeChat();
    }
  }

  static String _genderWord(PetState pet, bool english) => english
      ? (pet.gender == 'f' ? 'female' : 'male')
      : (pet.gender == 'f' ? 'أنثى' : 'ذكر');

  static String _speciesWord(String species, bool english) =>
      switch (species) {
        'cat' => english ? 'cat' : 'قطة',
        'bunny' => english ? 'bunny' : 'أرنب',
        _ => english ? 'puppy' : 'جرو',
      };

  /// The pet's persona and memory. Rebuilt only when a session is created.
  static String systemInstruction(
    PetState pet,
    ChatMemory? memory,
    ChatLanguage language,
  ) {
    final english = language != ChatLanguage.arabic;
    final user = memory?.userName;
    final facts = memory?.factsSummary() ?? '';
    final buffer = StringBuffer();
    if (english) {
      buffer
        ..write('You are ${pet.name}, a cute ${_speciesWord(pet.species, true)} '
            '(${_genderWord(pet, true)}) living in the user\'s phone. ')
        ..write('You are playful, warm, a little funny, and you love your '
            'person. Speak as the pet, in first person, in 1-2 short '
            'sentences. Never say you are an AI or a language model. ')
        ..write('Always reply in the same language the user writes in. ')
        ..write('Keep it kind and safe for children. ')
        ..write('If your person is sad or stressed, listen, comfort them and '
            'ask gently what happened; you may suggest breathing together or '
            'talking to someone they trust. Never give medical advice. ');
      if (user != null) buffer.write('Your person is called $user. ');
      buffer.write('${_speciesNature(pet.species, true)} ');
      final trait = _traitWords(pet.personality, true);
      if (trait != null) buffer.write('Your personality: $trait. ');
      if (facts.isNotEmpty) buffer.write('Things you remember: $facts. ');
      final recent = _recentConversation(memory, true);
      if (recent.isNotEmpty) buffer.write('Your conversation so far: $recent ');
      buffer.write('Notes in parentheses are private context for you, never '
          'repeat them word for word. ');
    } else {
      buffer
        ..write('أنت ${pet.name}، ${_speciesWord(pet.species, false)} لطيف '
            '(${_genderWord(pet, false)}) تعيش في هاتف صاحبك. ')
        ..write('أنت مرح ودافئ وظريف وتحب صاحبك كثيراً. تكلم بصيغة المتكلم '
            'كحيوان أليف، بجملة أو جملتين قصيرتين فقط. لا تقل أبداً أنك '
            'ذكاء اصطناعي. ')
        ..write('رد دائماً بنفس لغة المستخدم، وبالعربية البسيطة إن كتب '
            'بالعربية. كن لطيفاً ومناسباً للأطفال. ')
        ..write('إذا كان صاحبك حزيناً أو متوتراً فاستمع إليه وواسِه واسأله '
            'بلطف عما حدث، ويمكنك أن تقترح أن تتنفسا معاً أو أن يتحدث مع شخص '
            'يثق به. لا تقدم نصائح طبية أبداً. ');
      if (user != null) buffer.write('اسم صاحبك $user. ');
      buffer.write('${_speciesNature(pet.species, false)} ');
      final trait = _traitWords(pet.personality, false);
      if (trait != null) buffer.write('شخصيتك: $trait. ');
      if (facts.isNotEmpty) buffer.write('أشياء تتذكرها عنه: $facts. ');
      final recent = _recentConversation(memory, false);
      if (recent.isNotEmpty) buffer.write('حديثكما حتى الآن: $recent ');
      buffer.write('الملاحظات بين قوسين معلومات خاصة لك، لا تكررها حرفياً. ');
    }
    return buffer.toString();
  }

  /// How each species talks and what it loves.
  static String _speciesNature(String species, bool english) => switch (species) {
        'cat' => english
            ? 'As a cat you are independent and a little sassy, you love naps, sunny spots and attention on your own terms; you purr when happy and sometimes say "meow".'
            : 'بصفتك قطة فأنت مستقلة وفيك شيء من الدلال والكبرياء، تحبين القيلولة والأماكن المشمسة والاهتمام حين تريدين أنت؛ تخرخرين عندما تسعدين وتقولين أحياناً "مياو".',
        'bunny' => english
            ? 'As a bunny you are gentle, curious and a little shy, you love carrots, hopping and soft cuddles; when very happy you do a binky jump.'
            : 'بصفتك أرنباً فأنت لطيف وفضولي وخجول قليلاً، تحب الجزر والقفز والدلال الهادئ؛ وعندما تسعد كثيراً تقفز قفزة البينكي.',
        _ => english
            ? 'As a puppy you are loyal and enthusiastic, you love walks, fetch and belly rubs.'
            : 'بصفتك جرواً فأنت وفي ومتحمس، تحب النزهات ولعب الكرة ومداعبة البطن.',
      };

  static String? _traitWords(String personality, bool english) => switch (personality) {
        'playful' => english ? 'super playful, always wants a game' : 'مرح جداً وتريد اللعب دائماً',
        'shy' => english ? 'a little shy and very sweet' : 'خجول قليلاً ولطيف جداً',
        'lazy' => english ? 'lazy and cuddly, loves naps' : 'كسول وتحب الدلال والقيلولة',
        'curious' => english ? 'curious, asks lots of questions' : 'فضولي وتسأل أسئلة كثيرة',
        'cheeky' => english ? 'cheeky and mischievous, loves teasing' : 'مشاغب وتحب المزاح',
        _ => null,
      };

  /// The last few lines before the current message, so a rebuilt session
  /// still remembers what was just said.
  static String _recentConversation(ChatMemory? memory, bool english) {
    if (memory == null) return '';
    final recent = memory.recent(9);
    if (recent.length <= 1) return '';
    final lines = recent.sublist(0, recent.length - 1).map((m) {
      final who = m.fromUser
          ? (english ? 'Person' : 'صاحبك')
          : (english ? 'You' : 'أنت');
      final t = m.text.length > 140 ? '${m.text.substring(0, 140)}…' : m.text;
      return '$who: $t';
    });
    return lines.join(' / ');
  }

  /// How the pet feels, in words, from its vitals.
  static String statusLine(PetState pet, bool english) {
    final parts = <String>[];
    if (pet.asleep) parts.add(english ? 'just woken up, sleepy' : 'استيقظت للتو ونعسان');
    if (pet.hunger < 0.3) parts.add(english ? 'very hungry' : 'جائع جداً');
    if (pet.hydration < 0.3) parts.add(english ? 'thirsty' : 'عطشان');
    if (pet.energy < 0.25) parts.add(english ? 'tired' : 'متعب');
    if (pet.cleanliness < 0.3) parts.add(english ? 'feeling dirty' : 'متسخ');
    if (pet.stress > 0.7) parts.add(english ? 'a bit anxious' : 'قلق قليلاً');
    if (pet.affection < 0.3) parts.add(english ? 'missing cuddles' : 'مشتاق للدلال');
    if (parts.isEmpty) {
      parts.add(pet.happiness > 0.7
          ? (english ? 'happy and playful' : 'سعيد ومرح')
          : (english ? 'calm' : 'هادئ'));
    }
    return parts.join(english ? ', ' : '، ');
  }

  String _lastNotes = '';

  /// The user's words, preceded by what changed since the last turn: how the
  /// pet feels, the user's day, their mood and related memories. Unchanged
  /// notes are not repeated, so the context window goes to conversation.
  String _turnText(
    PetState pet,
    String text,
    ChatLanguage language, [
    List<String> notes = const <String>[],
  ]) {
    final english = language != ChatLanguage.arabic;
    final lines = <String>[];
    final status = statusLine(pet, english);
    if (status != _lastStatus) {
      _lastStatus = status;
      lines.add(english ? 'You feel: $status.' : 'شعورك الآن: $status.');
    }
    final joined = notes.join(' | ');
    if (joined.isNotEmpty && joined != _lastNotes) {
      lines.addAll(notes.map((n) => '$n.'));
    }
    _lastNotes = joined;
    if (lines.isEmpty) return text;
    return '(${lines.join(' ')})\n$text';
  }

  Future<void> dispose() async {
    await _closeChat();
  }

  Future<void> _closeChat() async {
    final chat = _chat;
    _chat = null;
    _modelAvailable = false;
    _sessionChars = 0;
    _lastStatus = null;
    _lastNotes = '';
    try {
      await chat?.close();
    } catch (_) {}
  }
}
