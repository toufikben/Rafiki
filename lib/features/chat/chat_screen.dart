import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/chat_context.dart';
import '../../ai/chat_fallback_policy.dart';
import '../../ai/chat_memory.dart';
import '../../ai/speculative_reply.dart';
import '../../ai/voice_turn.dart';
import '../../ai/letter_store.dart';
import '../../ai/letter_writer.dart';
import '../../ai/weekly_memory.dart';
import '../../ai/local_model_manager.dart';
import '../../ai/pet_action.dart';
import '../../core/kids_mode.dart';
import '../../core/utils/diag_log.dart';
import '../../core/constants/pet_species.dart';
import '../../core/models/behavior_type.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../render/pet_2d/pet_emotion.dart';
import '../../wellbeing/habits_store.dart';
import '../../assistant/reminder_parser.dart';
import '../../data/database.dart';
import '../../features/documents/document_archive_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/habits_provider.dart';
import '../../providers/pet_provider.dart';
import '../../services/notification_service.dart';
import '../../services/voice_service.dart';
import '../../wellbeing/crisis_guard.dart';
import '../settings/settings_screen.dart';
import '../wellbeing/breathing_screen.dart';
import '../wellbeing/support_screen.dart';
import '../../services/haptics.dart';

/// A real conversation with the pet: history that survives restarts, the
/// reply appearing as it is written, voice in and out, and a view of what the
/// pet remembers about its person.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final VoiceService _voice = VoiceService.instance;
  StreamSubscription<String>? _reply;
  String? _streaming;
  bool _busy = false;

  /// Set for the whole `_send` call, including the local-command path that runs
  /// before `_busy` is raised. Without it a second tap during a reminder's
  /// permission prompt started a concurrent turn.
  bool _sending = false;

  bool _speak = true;
  String _jokeLevel = 'kids';

  /// Hands-free: after the pet speaks, the microphone opens again by itself.
  bool _handsFree = false;

  /// Whether the brain really is there, not merely remembered by the registry.
  ///
  /// Seeded from the registry answer in `initState` (so a phone with no model at
  /// all shows the banner immediately) and corrected by [_checkBrain], which
  /// asks the filesystem. The registry outlives the file it names — see
  /// `LocalModelManager.listInstalled` — and on this phone that meant no banner
  /// while every single answer came from the template fallback: the app thought
  /// it had a brain that had been gone for days.
  bool _brainReady = false;
  final ValueNotifier<Rect> _miniHit = ValueNotifier<Rect>(Rect.zero);

  /// The little dog in the header, reacting to the conversation.
  late final DogBrain _miniBrain = DogBrain(
    seed: 11,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  );

  /// Set when a message sounded like distress or danger: the support card
  /// stays above the input until the user closes it.
  CrisisLevel _support = CrisisLevel.none;

  /// The confirmation line for an action the model chose this turn, if any.
  /// It replaces the model's prose: the app knows what it actually did, and
  /// the model's own sentence would say it a second time.
  String? _actionLine;

  /// `O-05`: the answer the app would give on its own, prepared once before
  /// the model is asked and shown only if the model stays silent past its
  /// patience window.
  final SpeculativeReply _hedge = SpeculativeReply();
  Timer? _hedgeTimer;

  /// How much of the current streamed reply has already been handed to
  /// the speech queue, as an index into the cumulative streamed text.
  /// Reset per turn; sentences are spoken as they complete instead of
  /// waiting for the whole reply to finish generating.
  int _spokenUpTo = 0;

  /// Read once (first used in initState): `ref` may not be used in dispose,
  /// and a throw there leaves this screen's provider subscriptions alive.
  late final ChatMemory _memory = ref.read(petProvider.notifier).ai.memory;
  int _chatRevision = 0;
  ValueNotifier<int>? _chatRevisionNotifier;

  /// Runs the one-shot work that needs the localisation, at the first point
  /// the framework allows an inherited-widget lookup (not `initState`).
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Read the locale now, before the async gap: a BuildContext must not be
    // used after an await, and the chat screen can be left while memory loads.
    final letterInArabic = Localizations.localeOf(context).languageCode == 'ar';
    // Open the brain's session now, while the person is still reading and
    // typing: the first open (model load + prompt prefill) took ~15 s on
    // the test phone with the 1.2B brain, and paying it after send is what
    // made the first answer feel frozen. Kids mode answers from the local
    // brain only, so there is nothing to warm.
    if (!ref.read(kidsModeProvider).enabled) {
      final pet = ref.read(petProvider);
      if (pet != null) {
        unawaited(ref.read(petProvider.notifier).ai.localChat.warmUpSession(
              pet,
              userLanguage: letterInArabic ? 'ar' : 'en',
              preferGpu: pet.preferGpuChat,
            ));
      }
    }
    unawaited(_memory.load().then((_) async {
      // N-09: one letter per 30-day window, written from the facts the person
      // actually told the pet. Separate store, and a failure never blocks chat.
      final letters = LetterStore();
      await letters.load();
      await LetterWriter.writeIfDue(
        letters,
        _memory.facts,
        now: DateTime.now(),
        english: !letterInArabic,
      );
      await _greet();
    }));
  }

  @override
  void initState() {
    super.initState();
    final ai = ref.read(petProvider.notifier).ai;
    _brainReady = ai.localModelAvailable;
    _chatRevisionNotifier = ai.localChat.revision;
    _chatRevision = _chatRevisionNotifier!.value;
    _chatRevisionNotifier!.addListener(_onChatRevision);
    unawaited(_checkBrain());
    _memory.addListener(_onMemory);
    _voice.speaking.addListener(_onSpeaking);
    Database.getSettings().then((s) {
      if (mounted) {
        setState(() {
          _speak = s.speakReplies;
          _jokeLevel = s.jokeLevel;
        });
      }
    }).catchError((_) {});
  }

  /// Asks the filesystem whether the selected brain's bytes are still there.
  ///
  /// The banner exists to tell the person which brain is speaking. It used to
  /// be driven by the plugin registry alone, which answers "a model is
  /// installed" from metadata that survives the file being deleted — so the
  /// phone showed no banner at all while answering every message from the
  /// fallback. Correcting it costs one `stat` per chat-screen open.
  Future<void> _checkBrain() async {
    final manager = LocalModelManager();
    final name = manager.activeModelFileName;
    if (name == null) {
      if (mounted) setState(() => _brainReady = false);
      return;
    }
    final present = await manager.isPresent(name);
    if (!mounted || present == _brainReady) return;
    setState(() => _brainReady = present);
  }

  /// What the pet knows about the user's day right now.
  ChatContext _dayContext() {
    final habits = ref.read(habitsProvider);
    final planner = ref.read(plannerProvider);
    final next = planner.upcoming.isEmpty ? null : planner.upcoming.first;
    return ChatContext(
      now: DateTime.now(),
      waterToday: habits.waterToday,
      waterGoal: HabitsStore.waterGoal,
      stepsToday: habits.stepsEnabled ? habits.stepsToday : null,
      openTasks: [
        for (final t in planner.tasks)
          if (!t.done) t.text,
      ],
      nextReminder: next?.text,
      nextReminderAt: next?.at,
      moodToday: habits.moodToday,
    );
  }

  /// The pet speaks first after a quiet stretch.
  Future<void> _greet() async {
    if (!mounted) return;
    final line = ChatGreeter.greeting(
      memory: _memory,
      arabic: _arabic,
      now: DateTime.now(),
      context: _dayContext(),
    );
    if (line == null) return;
    await _memory.add(ChatMessage(fromUser: false, text: line));
    _miniBrain.perform(DogAction.wiggle);
    if (_speak) unawaited(_voice.speak(line, arabic: _arabic));
  }

  /// Hands-free: the pet finished talking, so it listens again.
  void _onSpeaking() {
    if (!mounted || !_handsFree || _busy) return;
    if (!_voice.speaking.value && !_voice.listening.value) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted && _handsFree && !_busy && !_voice.listening.value) {
          unawaited(_toggleMic());
        }
      });
    }
  }

  Future<void> _toggleHandsFree() async {
    setState(() {
      _handsFree = !_handsFree;
      if (_handsFree) _speak = true;
    });
    if (_handsFree) {
      if (!_voice.listening.value) await _toggleMic();
    } else {
      await _voice.stopListening();
    }
  }

  void _onMemory() {
    if (mounted) setState(() {});
    _scrollToEnd();
  }

  @override
  void dispose() {
    _hedgeTimer?.cancel();
    _chatRevisionNotifier?.removeListener(_onChatRevision);
    _memory.removeListener(_onMemory);
    _voice.speaking.removeListener(_onSpeaking);
    _reply?.cancel();
    unawaited(_voice.stopListening());
    unawaited(_voice.stopSpeaking());
    _input.dispose();
    _scroll.dispose();
    _miniHit.dispose();
    super.dispose();
  }

  void _onChatRevision() {
    final ai = ref.read(petProvider.notifier).ai;
    final rev = ai.localChat.revision.value;
    if (rev == _chatRevision) return;
    _chatRevision = rev;
    unawaited(_checkBrain());
  }

  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  /// Answers without the model: safety replies and assistant commands.
  Future<void> _answerLocally(String text, String reply) async {
    await _memory.add(ChatMessage(fromUser: true, text: text));
    await _memory.add(ChatMessage(fromUser: false, text: reply));
    if (_speak) unawaited(_voice.speak(reply, arabic: _arabic));
  }

  /// Carries out an action the model chose, in the middle of the turn that
  /// produced it.
  ///
  /// This replaces the old `_handleModelAction`, which ran *before* the reply
  /// as a separate model call. Now the action arrives on the reply stream
  /// itself, so acting costs no extra inference, and the app supplies the
  /// confirmation line ("Reminder set for …") because it knows what actually
  /// happened.
  ///
  /// Runs inside the reply stream, so it must not throw: an exception would
  /// end the turn and swap the confirmation for a canned line *after* the
  /// reminder was already scheduled. The one failure that is genuinely
  /// possible — scheduling refused — is caught at the call site and logged.
  Future<void> _runAction(PetAction action, String name) async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    switch (action) {
      case AddReminder(:final at, :final what):
        final reminder = await ref.read(plannerProvider).addReminder(at, what);
        await NotificationService.requestPermission();
        await NotificationService.scheduleOnce(
          id: reminder.notificationId,
          at: at,
          title: l10n.reminderNotifTitle(name),
          body: what,
        );
        if (!mounted) return;
        final now = DateTime.now();
        final time = TimeOfDay.fromDateTime(at).format(context);
        final sameDay =
            at.year == now.year && at.month == now.month && at.day == now.day;
        _showActionLine(
          l10n.reminderSet(
              sameDay ? time : l10n.reminderTomorrowAt(time), what),
        );
      case AddTask(:final what):
        await ref.read(plannerProvider).addTask(what);
        _showActionLine(l10n.taskAdded(what));
      case LogMood(:final level):
        await ref.read(habitsProvider).logMood(level);
        _showActionLine(action.describe(english: !_arabic));
      case StartBreathing():
        _showActionLine(action.describe(english: !_arabic));
        if (!mounted) return;
        unawaited(Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const BreathingScreen()),
        ));
      case RememberFact(:final kind, :final value):
        ref
            .read(petProvider.notifier)
            .ai
            .memory
            .remember(MemoryFact(kind: kind, value: value));
        _showActionLine(action.describe(english: !_arabic));
      case ChangeBehavior(:final behavior):
        // The pet does it rather than saying it: the home screen's engine
        // holds the behaviour for a few seconds.
        ref.read(petProvider.notifier).forceBehavior(behavior);
        _showActionLine(action.describe(english: !_arabic));
      case SearchFiles(:final query):
        // The app opens the search and the person reads what is actually on
        // the phone. The model is never allowed to name a file it has not been
        // shown, which is why this is a door rather than an answer.
        _showActionLine(action.describe(english: !_arabic));
        if (!mounted) return;
        unawaited(Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DocumentArchiveScreen(initialQuery: query),
          ),
        ));
    }
  }

  /// Publishes an action's confirmation: as the visible reply, and as the
  /// line the pet will speak and remember.
  void _showActionLine(String line) {
    _actionLine = line;
    if (mounted) setState(() => _streaming = line);
  }

  /// Safety first, then reminders and tasks; true when handled here.
  ///
  /// The model no longer gets a turn here: it is asked for an action and the
  /// reply in the same generation, so by the time this runs the appliance has
  /// already happened (or not) inside [_send]. What is left is the work that
  /// must happen *before* the model sees the message at all — a crisis reply
  /// must not be written by a language model — and the rule-based parser,
  /// which still catches the phrasings the model declines.
  Future<bool> _handleLocally(String text, String name) async {
    // `_send` awaited the voice before getting here, so the screen can be gone
    // by now; reading the localisation off a defunct context throws.
    if (!mounted) return true;
    final l10n = AppLocalizations.of(context)!;
    final crisis = CrisisGuard.detect(text);
    if (crisis != CrisisLevel.none) {
      final danger = crisis == CrisisLevel.danger;
      await _answerLocally(
        text,
        danger ? l10n.crisisReplyDanger(name) : l10n.crisisReplyDistress(name),
      );
      if (!mounted) return true;
      setState(() => _support = crisis);
      if (danger) {
        unawaited(Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SupportScreen()),
        ));
      }
      return true;
    }
    // The model is no longer asked separately: it reads the message once, and
    // either calls a tool or writes a reply. The rule-based parser still runs
    // for the phrasings a small model declines — and it runs *after* the
    // model has had its turn inside `_send`, so an action the model already
    // performed is not performed twice.
    final command = AssistantParser.parse(text, DateTime.now());
    switch (command) {
      case ReminderCommand(:final at, :final what):
        final reminder = await ref.read(plannerProvider).addReminder(at, what);
        await NotificationService.requestPermission();
        await NotificationService.scheduleOnce(
          id: reminder.notificationId,
          at: at,
          title: l10n.reminderNotifTitle(name),
          body: what,
        );
        if (!mounted) return true;
        final now = DateTime.now();
        final time = TimeOfDay.fromDateTime(at).format(context);
        final sameDay =
            at.year == now.year && at.month == now.month && at.day == now.day;
        await _answerLocally(
          text,
          l10n.reminderSet(
              sameDay ? time : l10n.reminderTomorrowAt(time), what),
        );
        return true;
      case TaskCommand(:final what):
        await ref.read(plannerProvider).addTask(what);
        await _answerLocally(text, l10n.taskAdded(what));
        return true;
      case null:
        return false;
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    final pet = ref.read(petProvider);
    if (text.isEmpty || _busy || _sending || pet == null) return;
    // `_busy` is only raised after `_handleLocally` has run, and that path
    // awaits `addReminder` plus a notification permission request. A second tap
    // in that window passed the `_busy` test and started a second turn over the
    // first one: the two streams fought over `_streaming`, `_reply` and the
    // spoken-sentence cursor. The suggestion chips send a fixed string, so they
    // could be tapped twice with the input box already empty.
    _sending = true;
    try {
      await _sendInner(text, pet);
    } finally {
      _sending = false;
    }
  }

  Future<void> _sendInner(String text, PetState pet) async {
    Sense.lightImpact();
    _input.clear();
    await _voice.stopSpeaking();
    unawaited(ref.read(diaryProvider).count('chat'));
    if (await _handleLocally(text, pet.name)) {
      unawaited(ref.read(petProvider.notifier).stroke());
      return;
    }
    setState(() {
      _busy = true;
      _streaming = '';
    });
    _scrollToEnd();
    // The little dog tilts its head while it thinks, and shows how the
    // message made it feel.
    _miniBrain.perform(DogAction.headTilt);
    final mood = ChatContext.moodOf(text);
    _miniBrain.flash(
      switch (mood) {
        UserMood.sad || UserMood.tired => PetEmotion.sadness,
        UserMood.anxious => PetEmotion.fear,
        UserMood.angry => PetEmotion.surprise,
        UserMood.happy => PetEmotion.joy,
        UserMood.neutral => PetEmotion.calm,
      },
      seconds: 4,
    );
    final ai = ref.read(petProvider.notifier).ai;
    final dayContext = _dayContext();
    // Read before the stream starts: the failure path below runs after an
    // await, where touching `context` again would be unsafe.
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final done = Completer<void>();
    var last = '';
    _actionLine = null;
    _spokenUpTo = 0;
    // A new reply supersedes every sentence still queued from the last
    // one: the voice must never read the previous answer over this one.
    unawaited(_voice.beginStreamTurn());
    // `O-05`: compute the app's own answer once, before the model is asked.
    // It is the same `ChatFallbackPolicy` text the failure path would use, so
    // showing it costs nothing extra and predicting the model's words is
    // never attempted.
    _hedge.begin(
      () => ChatFallbackPolicy.respond(
        pet: pet,
        text: text,
        memory: _memory,
        stable: ref.read(kidsModeProvider).enabled,
      ),
      // With a real brain the reply is worth waiting for: the first turn pays
      // for loading the model, and cancelling it after 900 ms made every
      // answer look like the canned fallback. Without a model the fallback is
      // already the answer, so the default window stays short. The window
      // itself is sized by the brain's tier (`firstTokenPatience`): a flat
      // 25 s cancelled 1.2B turns whose session open alone took ~15 s on
      // the test phone, so the bigger brain never got to answer at all.
      patience: ai.localModelAvailable || _brainReady
          ? ai.localChat.firstTokenPatience
          : const Duration(seconds: 2),
    );
    _hedgeTimer?.cancel();
    _hedgeTimer = Timer(_hedge.effectivePatience, () {
      // Kids mode answers synchronously from the local brain: there is no
      // silence to fill, and a hedge there would duplicate the reply.
      if (!mounted || !_busy || last.isNotEmpty) return;
      if (ref.read(kidsModeProvider).enabled) return;
      final hedge = _hedge.maybeShow(DateTime.now());
      if (hedge == null) return;
      DiagLog.event('chat: hedge shown (no token in '
          '${_hedge.effectivePatience.inSeconds}s)');
      // Stop the model turn: the hedge is a complete answer, not a prefix.
      unawaited(ref.read(petProvider.notifier).cancelChat());
      last = hedge;
      setState(() => _streaming = hedge);
      _scrollToEnd();
      if (!done.isCompleted) done.complete();
    });
    _reply = ai
        .chatStream(
      pet: pet,
      text: text,
      userLanguage: _arabic ? 'ar' : 'en',
      preferGpu: pet.preferGpuChat,
      context: dayContext,
      useModel: !ref.read(kidsModeProvider).enabled,
      jokeLevel: ref.read(kidsModeProvider).enabled ? 'kids' : _jokeLevel,
      onAction: (action) async {
        try {
          await _runAction(action, pet.name);
        } catch (error) {
          // The appliance may have half-happened. Say so rather than
          // pretending, and keep the turn alive.
          debugPrint('action failed: $error');
          _showActionLine(l10n.actionFailed);
        }
      },
    )
        .listen(
      (value) {
        last = value;
        if (mounted) setState(() => _streaming = value);
        _scrollToEnd();
        // Speak each sentence as it completes instead of waiting for the
        // whole reply: on a slow brain the first audible words then land
        // after the first sentence, not after the last token. Sentences
        // queue inside VoiceService and play back to back.
        if (_speak) {
          final lang = _voice.resolveSpeakLanguage(arabic: _arabic);
          for (final done in completedSentences(value, from: _spokenUpTo)) {
            _spokenUpTo = done.endIndex;
            _voice.speakStreamingSentence(done.sentence, lang: lang);
          }
        }
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
      onError: (_) {
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future;
    _hedgeTimer?.cancel();
    _hedge.clear();
    await _reply?.cancel();
    _reply = null;
    if (!mounted) return;
    var result = last.trim().isEmpty ? _actionLine ?? '' : last;
    if (result.trim().isEmpty) {
      // Never leave the user with no reply. This can happen if the stream
      // closed early, errored, or the model produced nothing usable and the
      // fallback path was skipped. Keep it local and deterministic.
      result = ChatFallbackPolicy.respond(
        pet: pet,
        text: text,
        memory: _memory,
        stable: ref.read(kidsModeProvider).enabled,
      );
      await _memory.add(ChatMessage(fromUser: false, text: result));
    } else {
      // Persist what the person actually read — streamed text, a hedge, or a
      // confirmation line. The old split stored the action line *instead of*
      // the streamed reply, so the next turn's history was missing it.
      if (_actionLine != null && _actionLine != result) {
        await _memory.add(ChatMessage(fromUser: false, text: _actionLine!));
      }
      await _memory.add(ChatMessage(fromUser: false, text: result));
    }
    setState(() {
      _busy = false;
      _streaming = null;
    });
    // Chatting counts as company for the pet.
    unawaited(ref.read(petProvider.notifier).stroke());
    if (mood == UserMood.neutral || mood == UserMood.happy) {
      _miniBrain.react('pet');
    }
    if (_speak && result.isNotEmpty) {
      // Most sentences were already spoken while streaming; only the tail
      // (from the last completed sentence to the end) remains. An action
      // line is the app's own words, never streamed, so it speaks whole.
      final lang = _voice.resolveSpeakLanguage(arabic: _arabic);
      if (_actionLine == null && _spokenUpTo > 0) {
        final tail = _spokenUpTo < result.length
            ? result.substring(_spokenUpTo).trim()
            : '';
        if (tail.isNotEmpty) {
          _voice.speakStreamingSentence(tail, lang: lang);
        }
      } else {
        _voice.speakStreamingSentence(result, lang: lang);
      }
      // The reply is complete: let the speech loop finish the queue and
      // exit instead of waiting for a next clause that is not coming.
      _voice.endStreamingSpeech();
    } else if (_handsFree) {
      _onSpeaking();
    }
  }

  Future<void> _stop() async {
    await ref.read(petProvider.notifier).cancelChat();
  }

  Future<void> _toggleMic() async {
    final l10n = AppLocalizations.of(context)!;
    if (_voice.listening.value) {
      await _voice.stopListening();
      return;
    }
    final ok = await _voice.listen(
      arabic: _arabic,
      onPartial: (words) {
        if (!mounted) return;
        _input.text = words;
        _input.selection = TextSelection.collapsed(offset: words.length);
      },
      onFinal: (words) {
        if (words.isNotEmpty) _send(words);
      },
      onError: (error) {
        // The recogniser could not run in this language at all (no network
        // and no offline pack). Say so, with the settings path, instead of
        // closing the mic in silence.
        if (!mounted) return;
        if (error.contains('network') ||
            error.contains('server') ||
            error.contains('language')) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(l10n.voiceNeedsNetwork),
            duration: const Duration(seconds: 7),
          ));
        }
      },
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.micUnavailable)),
      );
    }
  }

  Future<void> _toggleSpeak() async {
    setState(() => _speak = !_speak);
    if (!_speak) await _voice.stopSpeaking();
    try {
      final s = await Database.getSettings();
      s.speakReplies = _speak;
      await Database.saveSettings(s);
    } catch (_) {}
  }

  Future<void> _showMemory() async {
    final l10n = AppLocalizations.of(context)!;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final facts = _memory.facts;
          // O-06: this week's facts as one short paragraph. Built from the
          // stored records, never written by a model, so a fact cannot be
          // quietly changed into a different one on its way to the screen.
          final week = buildWeeklyMemory(facts, now: DateTime.now());
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.chatMemoryTitle,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.chatWeeklyMemoryTitle,
                    style: Theme.of(ctx).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    week.isEmpty
                        ? l10n.chatWeeklyMemoryEmpty
                        : week.lines.join(' · '),
                    style: TextStyle(
                      height: 1.4,
                      color: week.isEmpty
                          ? Theme.of(ctx).colorScheme.onSurfaceVariant
                          : null,
                    ),
                  ),
                  const Divider(height: 24),
                  if (facts.isEmpty)
                    Text(l10n.chatMemoryEmpty)
                  else
                    for (final fact in facts)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.lightbulb_outline),
                        title: Text(fact.value),
                        subtitle: Text(_kindLabel(l10n, fact.kind)),
                        trailing: IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: l10n.delete,
                          onPressed: () async {
                            await _memory.forgetFact(fact);
                            setSheet(() {});
                          },
                        ),
                      ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: Text(l10n.chatClearMemory),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: ctx,
                        builder: (d) => AlertDialog(
                          title: Text(l10n.chatClearMemory),
                          content: Text(l10n.chatClearConfirm),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(d, false),
                              child: Text(l10n.cancel),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(d, true),
                              child: Text(l10n.delete),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await _memory.clear();
                        if (ctx.mounted) Navigator.pop(ctx);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static String _kindLabel(AppLocalizations l10n, String kind) =>
      switch (kind) {
        'name' => l10n.memoryKindName,
        'likes' => l10n.memoryKindLikes,
        'dislikes' => l10n.memoryKindDislikes,
        'event' => l10n.memoryKindEvent,
        'birthday' => l10n.memoryKindBirthday,
        _ => kind,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    final name = pet?.name ?? '';
    final messages = _memory.messages;
    final hasModel = _brainReady;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            if (PetSpecies.all.contains(pet?.species ?? PetSpecies.dog))
              SizedBox(
                width: 64,
                height: 52,
                child: DogStage(
                  brain: _miniBrain,
                  look: pet?.look ?? DogLook.classic,
                  world: () => const Offset(0.5, 0),
                  velocity: () => Offset.zero,
                  behavior: () => BehaviorType.idle,
                  hitRegion: _miniHit,
                  scale: 0.95,
                  onTapPet: () => _miniBrain.react('pet'),
                ),
              ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                l10n.chatTitle(name),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.chatHandsFree,
            isSelected: _handsFree,
            icon: const Icon(Icons.record_voice_over_outlined),
            selectedIcon: const Icon(Icons.record_voice_over_rounded,
                color: Color(0xFFFFB870)),
            onPressed: _toggleHandsFree,
          ),
          IconButton(
            tooltip: l10n.chatSpeakReplies,
            icon: Icon(
                _speak ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            onPressed: _toggleSpeak,
          ),
          IconButton(
            tooltip: l10n.chatMemoryTitle,
            icon: const Icon(Icons.psychology_alt_outlined),
            onPressed: _showMemory,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!hasModel && !ref.read(kidsModeProvider).enabled)
              // Not a `MaterialBanner`: its internal row puts the action at its
              // natural width and lets the message wrap in whatever is left,
              // which at 360dp in Arabic squeezed the text to a 931dp column
              // and pushed the whole screen 336dp past the bottom edge. This
              // layout gives the message the flexible space and the button the
              // width it needs, in that order.
              _BrainBanner(
                message: l10n.chatBasicBrain,
                action: l10n.chatInstallBrain,
                onInstall: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(openBrain: true),
                  ),
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                itemCount: messages.length + (_streaming != null ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == messages.length) {
                    final text = _streaming ?? '';
                    return _Bubble(
                      text: text.isEmpty ? l10n.chatTyping(name) : text,
                      fromUser: false,
                      typing: text.isEmpty,
                    );
                  }
                  final m = messages[i];
                  return _Bubble(text: m.text, fromUser: m.fromUser);
                },
              ),
            ),
            if (messages.isEmpty && _streaming == null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(l10n.chatEmpty, textAlign: TextAlign.center),
              ),
            if (_support != CrisisLevel.none)
              _SupportCard(
                text: l10n.supportCardText,
                supportLabel: l10n.supportGetHelp,
                breatheLabel: l10n.breathTitle(name),
                onSupport: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const SupportScreen()),
                ),
                onBreathe: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const BreathingScreen()),
                ),
                onClose: () => setState(() => _support = CrisisLevel.none),
              ),
            _Suggestions(
              enabled: !_busy,
              items: [
                l10n.chatSuggestJoke,
                l10n.chatSuggestRiddle,
                l10n.chatSuggestHowAreYou,
                l10n.chatSuggestRemind,
                l10n.chatSuggestTask,
                l10n.chatSuggestHungry,
                l10n.chatSuggestLove,
              ],
              onTap: (s) {
                // Examples of commands go into the box to be edited first.
                if (s == l10n.chatSuggestRemind || s == l10n.chatSuggestTask) {
                  _input.text = s;
                  _input.selection = TextSelection.collapsed(offset: s.length);
                  return;
                }
                _send(s);
              },
            ),
            _InputBar(
              controller: _input,
              busy: _busy,
              voice: _voice,
              hint: l10n.chatHint,
              listeningHint: l10n.chatListening,
              sendLabel: l10n.sendMessage,
              stopLabel: l10n.stopResponse,
              micLabel: l10n.chatMic,
              onSend: _send,
              onStop: _stop,
              onMic: _toggleMic,
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(
      {required this.text, required this.fromUser, this.typing = false});
  final String text;
  final bool fromUser;
  final bool typing;

  @override
  Widget build(BuildContext context) {
    final bg = fromUser ? const Color(0xFFFFB870) : const Color(0xFF34365C);
    final fg = fromUser ? const Color(0xFF2A1D16) : Colors.white;
    return Align(
      alignment: fromUser
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(18),
            topEnd: const Radius.circular(18),
            bottomStart: Radius.circular(fromUser ? 18 : 4),
            bottomEnd: Radius.circular(fromUser ? 4 : 18),
          ),
        ),
        child: typing
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _TypingDots(),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(text,
                        style: TextStyle(color: fg.withValues(alpha: 0.7))),
                  ),
                ],
              )
            : Text(text,
                style: TextStyle(color: fg, fontSize: 15, height: 1.35)),
      ),
    );
  }
}

class _SupportCard extends StatelessWidget {
  const _SupportCard({
    required this.text,
    required this.supportLabel,
    required this.breatheLabel,
    required this.onSupport,
    required this.onBreathe,
    required this.onClose,
  });
  final String text;
  final String supportLabel;
  final String breatheLabel;
  final VoidCallback onSupport;
  final VoidCallback onBreathe;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      color: const Color(0xFF3B2F55),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.favorite_rounded,
                    color: Color(0xFFFF8FA3), size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(text)),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClose,
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.support_agent_rounded),
                  label: Text(supportLabel),
                  onPressed: onSupport,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.air_rounded),
                  label: Text(breatheLabel),
                  onPressed: onBreathe,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Opacity(
                opacity: 0.35 +
                    0.65 *
                        (((_c.value * 3 - i) % 3) < 1
                            ? 1 - ((_c.value * 3 - i) % 1)
                            : 0),
                child: const CircleAvatar(
                    radius: 3.5, backgroundColor: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

/// The "this phone is running the basic brain" strip.
///
/// Replaces `MaterialBanner` for this one case: the banner lays its action out
/// at its natural width and gives the message whatever is left, which at 360dp
/// in Arabic left the text a 931dp-tall column and overflowed the screen by
/// 336dp. Here the message is the flexible child, so the text keeps its width
/// and the button keeps its own.
class _BrainBanner extends StatelessWidget {
  const _BrainBanner({
    required this.message,
    required this.action,
    required this.onInstall,
  });

  final String message;
  final String action;
  final VoidCallback onInstall;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      color: theme.colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.smart_toy_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          // Both children take a share of the row rather than their natural
          // width: the Arabic action label is longer than the English one and
          // a fixed-width button overflowed the row by 2dp at 360dp in RTL.
          Expanded(
            flex: 3,
            child: Text(
              message,
              style: theme.textTheme.bodySmall,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 4),
          Flexible(
            flex: 2,
            child: TextButton(
              onPressed: onInstall,
              child: Text(action, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.items,
    required this.onTap,
    required this.enabled,
  });
  final List<String> items;
  final ValueChanged<String> onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: ActionChip(
                label: Text(s),
                onPressed: enabled ? () => onTap(s) : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.busy,
    required this.voice,
    required this.hint,
    required this.listeningHint,
    required this.sendLabel,
    required this.stopLabel,
    required this.micLabel,
    required this.onSend,
    required this.onStop,
    required this.onMic,
  });

  final TextEditingController controller;
  final bool busy;
  final VoiceService voice;
  final String hint;
  final String listeningHint;
  final String sendLabel;
  final String stopLabel;
  final String micLabel;
  final Future<void> Function([String?]) onSend;
  final VoidCallback onStop;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: ValueListenableBuilder<bool>(
        valueListenable: voice.listening,
        builder: (context, listening, _) => Row(
          children: [
            ValueListenableBuilder<double>(
              valueListenable: voice.level,
              builder: (context, level, _) => ValueListenableBuilder<double>(
                valueListenable: voice.silenceProgress,
                builder: (context, quiet, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    // `N-14`: the microphone is about to close on its own, so
                    // say so with a ring that fills as the silence grows. A
                    // microphone that closes without warning reads as a bug.
                    if (quiet > 0)
                      SizedBox(
                        width: 42,
                        height: 42,
                        child: CircularProgressIndicator(
                          value: quiet,
                          strokeWidth: 2.5,
                          backgroundColor:
                              Colors.redAccent.withValues(alpha: 0.18),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.redAccent.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: listening
                            ? Colors.redAccent
                                .withValues(alpha: 0.25 + level * 0.4)
                            : Colors.transparent,
                      ),
                      child: IconButton(
                        tooltip: micLabel,
                        icon: Icon(
                            listening ? Icons.mic : Icons.mic_none_rounded),
                        onPressed: busy ? null : onMic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                enabled: !busy,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
                decoration: InputDecoration(
                  hintText: listening ? listeningHint : hint,
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            IconButton.filled(
              tooltip: busy ? stopLabel : sendLabel,
              onPressed: busy ? onStop : () => onSend(),
              icon: Icon(busy ? Icons.stop_rounded : Icons.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}
