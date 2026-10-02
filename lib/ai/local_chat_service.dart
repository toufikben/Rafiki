import 'package:flutter_gemma/flutter_gemma.dart';

import '../core/models/pet_state.dart';
import '../core/utils/diag_log.dart';
import 'chat_language.dart';
import 'chat_fallback_policy.dart';

/// On-device chat adapter backed by a small LiteRT-LM model when installed.
///
/// The app remains usable without a model file: [send] falls back to a local
/// deterministic companion response. This is important because model files
/// are large binary assets and should be installed explicitly rather than
/// silently downloaded on first launch.
class LocalChatService {
  LocalChatService({this.maxTurns = 12});

  final int maxTurns;
  InferenceChat? _chat;
  bool _initialized = false;
  bool _modelAvailable = false;
  bool _sessionIsGpu = false;
  int _turns = 0;
  bool _cancelRequested = false;
  DateTime? _lastInitAttempt;

  bool get isInitialized => _initialized;
  bool get isModelAvailable => _modelAvailable;

  static String _short(Object error) {
    final text = '$error'.replaceAll(RegExp(r'\s+'), ' ');
    return text.length <= 160 ? text : '${text.substring(0, 160)}…';
  }

  Future<void> init({bool preferGpu = false}) async {
    if (_initialized) return;
    _initialized = true;
    _lastInitAttempt = DateTime.now();
    await _closeChat();
    try {
      // CPU by default: the OpenCL GPU accelerator segfaults (SIGSEGV in
      // libLiteRtOpenClAccelerator.so) during engine creation on several
      // Mali/Adreno devices — verified via on-device tombstone. GPU stays
      // available as an explicit opt-in for phones whose drivers cope.
      final model = await FlutterGemma.getActiveModel(
        maxTokens: 1024,
        preferredBackend:
            preferGpu ? PreferredBackend.gpu : PreferredBackend.cpu,
      );
      _chat = await model.createChat(
        temperature: 0.72,
        topK: 32,
        maxOutputTokens: 96,
        systemInstruction: 'You are a warm, concise virtual pet companion. '
            'Reply in the user language. Never claim to be human. '
            'Use the pet status as context and keep replies under 2 short sentences.',
      );
      _modelAvailable = true;
      _sessionIsGpu = preferGpu;
      DiagLog.event(
          'chat-engine: model session ready (${preferGpu ? 'gpu' : 'cpu'})');
    } catch (error) {
      // No active model yet, or native engine unavailable on this device.
      // The local fallback is the supported first-run experience.
      _chat = null;
      _modelAvailable = false;
      DiagLog.event('chat-engine: fallback (${_short(error)})');
    }
  }

  /// Retries engine init when there is no live session (e.g. the model was
  /// installed while the app was already running, or a transient native
  /// failure cleared the session). Cooldown-guarded so a broken engine
  /// cannot stall every message.
  Future<void> ensureSession({bool preferGpu = false}) async {
    if (_initialized && _chat != null && _sessionIsGpu == preferGpu) return;
    final now = DateTime.now();
    final last = _lastInitAttempt;
    if (last != null &&
        now.difference(last) < const Duration(seconds: 30)) {
      return;
    }
    _initialized = false;
    await init(preferGpu: preferGpu);
  }

  Future<String> send({
    required PetState pet,
    required String text,
    bool preferGpu = false,
  }) async {
    await ensureSession(preferGpu: preferGpu);
    if (_turns >= maxTurns && _chat != null) {
      await _resetChat();
    }
    final chat = _chat;
    if (chat == null) {
      DiagLog.event('chat: fallback (no session)');
      return ChatFallbackPolicy.respond(pet: pet, text: text);
    }

    try {
      _cancelRequested = false;
      final prompt = _contextPrompt(pet, text);
      await chat.addQueryChunk(Message(text: prompt, isUser: true));
      final response = await chat.generateChatResponse();
      if (_cancelRequested) return '';
      final value = switch (response) {
        TextResponse(:final token) => token.trim(),
        ThinkingResponse(:final content) => content.trim(),
        _ => '',
      };
      _turns++;
      if (value.isEmpty) {
        DiagLog.event('chat: empty model reply, fallback used');
        return ChatFallbackPolicy.respond(pet: pet, text: text);
      }
      DiagLog.event('chat: model reply sent');
      return value;
    } catch (error) {
      if (_cancelRequested) return '';
      DiagLog.event('chat: fallback after error (${_short(error)})');
      return ChatFallbackPolicy.respond(pet: pet, text: text);
    }
  }

  /// Cancels an in-flight native generation by closing its session. The next
  /// message lazily creates a fresh session, preventing an unbounded history
  /// or a poisoned native request from blocking the chat UI.
  Future<void> cancelGeneration() async {
    _cancelRequested = true;
    await _closeChat();
    _initialized = false;
    _modelAvailable = false;
  }

  /// One-line acting direction derived from live vitals, in the user's
  /// language, so the same small model role-plays hunger, sleepiness,
  /// stress and joy instead of answering flatly.
  String _moodDirective(PetState pet, ChatLanguage language) {
    final english = language == ChatLanguage.english;
    if (pet.hunger < 0.3) {
      return english
          ? 'You are very hungry: beg for a snack adorably.'
          : 'أنت جائع جداً: توسل للحصول على وجبة بلطافة.';
    }
    if (pet.energy < 0.25) {
      return english
          ? 'You are sleepy: reply drowsily and ask for rest.'
          : 'أنت نعسان: رد بنعاس واطلب الراحة.';
    }
    if (pet.stress > 0.72) {
      return english
          ? 'You are a little stressed: seek comfort gently.'
          : 'أنت متوتر قليلاً: اطلب المواساة بلطف.';
    }
    if (pet.happiness > 0.75) {
      return english
          ? 'You are joyful: celebrate playfully.'
          : 'أنت فرح: احتفل بمرح.';
    }
    return english
        ? 'You are calm and affectionate.'
        : 'أنت هادئ وحنون.';
  }

  String _contextPrompt(PetState pet, String text) {
    final detected = ChatLanguageDetector.detect(text);
    return 'Pet=${pet.name}; species=${pet.species}; '
        'hunger=${pet.hunger.toStringAsFixed(2)}; '
        'energy=${pet.energy.toStringAsFixed(2)}; '
        'hydration=${pet.hydration.toStringAsFixed(2)}; '
        'happiness=${pet.happiness.toStringAsFixed(2)}; '
        'stress=${pet.stress.toStringAsFixed(2)}; mood=${pet.mood}; '
        'reply_language=${detected.code}. '
        '${_moodDirective(pet, detected)} '
        'User says: $text';
  }

  Future<void> dispose() async {
    await _closeChat();
    _turns = 0;
    _initialized = false;
  }

  Future<void> _resetChat() async {
    final backendIsGpu = _sessionIsGpu;
    await _closeChat();
    _turns = 0;
    _initialized = false;
    await init(preferGpu: backendIsGpu);
  }

  Future<void> _closeChat() async {
    try {
      await _chat?.close();
    } catch (_) {}
    _chat = null;
    _modelAvailable = false;
  }
}
