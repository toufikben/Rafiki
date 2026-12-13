import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rafiq/ai/chat_engine.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/local_chat_service.dart';
import 'package:rafiq/ai/pet_action.dart';
import 'package:rafiq/ai/recommended_models.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/core/utils/diag_log.dart';

/// A scripted stand-in for the native engine.
///
/// This is the entire point of the `ChatEngine` seam: every branch of
/// [LocalChatService] — the lock, the context budget, the cancel path, the
/// tool-call protocol, the fallback ladder — is ordinary Dart that can be
/// driven here in milliseconds, without a model file, a phone, or a platform
/// channel.
class _FakeEngine implements ChatEngine {
  _FakeEngine({this.modelId = 'gemma-3-270m'});

  String? modelId;

  /// The turns the model will produce, in order, for every session. Turn `k`
  /// of a turn of conversation answers with `scripts[k]`; the last entry
  /// repeats, so a test can set one line and run twenty messages. Each new
  /// session starts again from the first entry, which is what a rebuilt
  /// session does.
  List<List<EngineReply>> scripts = const <List<EngineReply>>[];

  /// Throw on [open] to simulate a model that will not load.
  Object? openError;

  /// Throw mid-stream to simulate a backend that dies after the first token.
  Object? replyError;

  /// Errors for the next [open]s, one per session, consumed in order. Lets a
  /// test kill the first session and leave the rebuilt one healthy (or kill
  /// both, to prove the retry is bounded). Falls back to [replyError] once
  /// this runs dry.
  final List<Object?> replyErrors = <Object?>[];

  /// Delay before each streamed reply, so a test can cancel in the middle.
  Duration chunkDelay = Duration.zero;

  /// Delay inside [open], so a test can overlap a warm-up with a send.
  Duration openDelay = Duration.zero;

  final List<_FakeSession> sessions = <_FakeSession>[];
  final List<ChatOpenRequest> requests = <ChatOpenRequest>[];

  /// Every call to [open], including the ones that threw. [openCount] alone
  /// cannot measure the cooldown, because a failed load never produces a
  /// session to count.
  int openAttempts = 0;

  int get openCount => sessions.length;

  /// Total generations started, across every session. This is the number the
  /// "one inference per message" rule is measured in.
  int get inferenceCount =>
      sessions.fold(0, (sum, session) => sum + session.replyCount);

  @override
  bool get hasModel => modelId != null;

  @override
  String? get activeModelId => modelId;

  @override
  Future<ChatSession> open(ChatOpenRequest request) async {
    openAttempts++;
    if (openDelay > Duration.zero) {
      await Future<void>.delayed(openDelay);
    }
    if (openError != null) throw openError!;
    final session = _FakeSession(
      request: request,
      scripts: scripts,
      delay: chunkDelay,
      error: replyErrors.isNotEmpty ? replyErrors.removeAt(0) : replyError,
    );
    sessions.add(session);
    requests.add(request);
    return session;
  }
}

class _FakeSession implements ChatSession {
  _FakeSession({
    required this.request,
    required this.scripts,
    required this.delay,
    required this.error,
  });

  final ChatOpenRequest request;
  final List<List<EngineReply>> scripts;
  final Duration delay;
  final Object? error;

  final List<String> userTurns = <String>[];
  final List<Map<String, Object?>> toolResponses = <Map<String, Object?>>[];
  int replyCount = 0;
  bool closed = false;
  bool stopCalled = false;
  bool _stopped = false;

  List<EngineReply> get _script {
    if (scripts.isEmpty) return const <EngineReply>[];
    final index = replyCount < scripts.length ? replyCount : scripts.length - 1;
    return scripts[index];
  }

  @override
  Future<void> addUser(String text) async => userTurns.add(text);

  @override
  Future<void> addToolResponse({
    required String name,
    required Map<String, dynamic> response,
  }) async {
    toolResponses.add(<String, Object?>{'name': name, 'response': response});
  }

  @override
  Stream<EngineReply> reply() async* {
    final script = _script;
    replyCount++;
    _stopped = false;
    for (final event in script) {
      if (_stopped) return;
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (_stopped) return;
      yield event;
    }
    if (error != null) throw error!;
  }

  @override
  Future<void> stop() async {
    stopCalled = true;
    _stopped = true;
  }

  @override
  Future<void> close() async => closed = true;
}

PetState _pet({String name = 'Nimbus'}) => PetState()
  ..name = name
  ..species = 'dog'
  ..birthDate = DateTime(2025, 1, 1)
  ..personality = 'playful';

List<EngineReply> _says(String text) =>
    <EngineReply>[for (final token in text.split('|')) EngineText(token)];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(DiagLog.clear);

  group('LocalChatService without a model', () {
    test('falls back to the local companion and never opens a session',
        () async {
      final engine = _FakeEngine(modelId: null);
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'hello there',
        userLanguage: 'en',
      );

      expect(reply, isNotEmpty);
      expect(engine.openCount, 0);
      expect(service.isModelAvailable, isFalse);
      expect(service.hasActiveModel, isFalse);
    });

    test('kids mode answer comes from the policy, not the model', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('model text')];
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'hello',
        userLanguage: 'en',
        useModel: false,
      );

      expect(reply, isNotEmpty);
      expect(reply, isNot(contains('model text')));
      expect(engine.openCount, 0);
    });

    test('the service-wide switch stops a one-shot call too', () async {
      // The gap this closes: `useModel: false` on `send` covered chat, but the
      // four side features (a document summary, a bedtime story, a diary page,
      // a prepared joke) call `oneShot`/`readOut` instead, and neither of them
      // consulted kids mode. A parent who turned the mode on still had their
      // child's imported paper run through the model.
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('model text')];
      final service = LocalChatService(engine: engine)..useModel = false;

      final reply = await service.oneShot(
        instruction: 'Summarise this.',
        language: ChatLanguage.english,
      );

      expect(reply, isNull);
      expect(engine.openCount, 0);
    });

    test('the switch reaches readOut, which documents use', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('model text')];
      final service = LocalChatService(engine: engine)..useModel = false;

      final text = await service.readOut(instruction: 'Summarise this.');

      expect(text, isNull);
      expect(engine.openCount, 0);
    });

    test('turning the switch back on restores the model', () async {
      // A parent who turns kids mode off must get the brain back without a
      // restart, and the guard must not latch.
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('model text')];
      final service = LocalChatService(engine: engine)..useModel = false;
      expect(
        await service.oneShot(
          instruction: 'hello',
          language: ChatLanguage.english,
        ),
        isNull,
      );

      service.useModel = true;
      final text = await service.readOut(instruction: 'hello');

      expect(text, contains('model text'));
      expect(engine.openCount, 1);
    });
  });

  group('LocalChatService session lifecycle', () {
    test('reuses one session across turns', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('hi| there')];
      final service = LocalChatService(engine: engine);

      await service.send(pet: _pet(), text: 'hello', userLanguage: 'en');
      await service.send(pet: _pet(), text: 'again', userLanguage: 'en');

      expect(engine.openCount, 1);
      expect(engine.sessions.single.userTurns.length, 2);
      expect(engine.sessions.single.userTurns[1], endsWith('again'));
    });

    test('a warm-up racing the first send opens the session once', () async {
      // Regression (2026-12-12): the chat screen warms the session on
      // open while the person may already be sending. Two concurrent
      // opens contended for the native engine and the first turn blew
      // past even the tier-sized hedge window on device.
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('Paris!')]
        ..openDelay = const Duration(milliseconds: 60);
      final service = LocalChatService(engine: engine);
      final pet = _pet();

      final warm = service.warmUpSession(
        pet,
        userLanguage: 'en',
        preferGpu: false,
      );
      final sent = service.send(pet: pet, text: 'hello', userLanguage: 'en');
      await Future.wait(<Future<Object?>>[warm, sent]);

      expect(engine.openAttempts, 1);
      expect(engine.openCount, 1);
    });

    test('rebuilds when the context budget is spent', () async {
      final pet = _pet();
      // The service opens sessions without the tool menu, so the budget
      // arithmetic must use the menu-less instruction it actually builds.
      final instruction = LocalChatService.systemInstruction(
        pet,
        null,
        ChatLanguage.english,
        toolsEnabled: false,
      );
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(
        engine: engine,
        // Just enough for the persona, not enough for a turn.
        contextBudgetChars: instruction.length + 5,
      );

      await service.send(pet: pet, text: 'hello', userLanguage: 'en');
      await service.send(pet: pet, text: 'again', userLanguage: 'en');

      expect(engine.openCount, 2);
    });

    test(
        'a session that dies mid-turn is rebuilt once and the turn still answers',
        () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('i am still here')];
      engine.replyErrors.add(StateError('Session is closed'));
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'hello',
        userLanguage: 'en',
      );

      expect(engine.openCount, 2);
      expect(reply, contains('i am still here'));
      expect(
        DiagLog.snapshot().any((e) => e.message.contains('rebuilding once')),
        isTrue,
      );
      expect(
        DiagLog.snapshot()
            .any((e) => e.message.contains('fallback after error')),
        isFalse,
      );
    });

    test('a session that dies twice stops retrying and falls back honestly',
        () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('never seen')];
      engine.replyErrors
        ..add(StateError('Session is closed'))
        ..add(StateError('Session is closed'));
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'hello',
        userLanguage: 'en',
      );

      expect(engine.openCount, 2);
      expect(reply, isNot(contains('never seen')));
      expect(
        DiagLog.snapshot()
            .any((e) => e.message.contains('fallback after error')),
        isTrue,
      );
    });

    test('rebuilds when a different model is installed', () async {
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(engine: engine);

      await service.send(pet: _pet(), text: 'hello', userLanguage: 'en');
      engine.modelId = 'gemma-3-1b';
      await service.send(pet: _pet(), text: 'again', userLanguage: 'en');

      expect(engine.openCount, 2);
      expect(engine.sessions.last.request.systemInstruction, isNotEmpty);
    });

    test('rebuilds when the backend changes, because a session cannot',
        () async {
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(engine: engine);

      await service.send(pet: _pet(), text: 'hello', userLanguage: 'en');
      await service.send(
        pet: _pet(),
        text: 'again',
        userLanguage: 'en',
        preferGpu: true,
      );

      expect(engine.openCount, 2);
      expect(engine.requests.first.preferGpu, isFalse);
      expect(engine.requests.last.preferGpu, isTrue);
    });

    test('invalidate drops the session so the next turn reloads', () async {
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(engine: engine);

      await service.send(pet: _pet(), text: 'hello', userLanguage: 'en');
      await service.invalidate();
      expect(engine.sessions.single.closed, isTrue);

      await service.send(pet: _pet(), text: 'again', userLanguage: 'en');
      expect(engine.openCount, 2);
    });

    test('dispose closes the open session', () async {
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(engine: engine);

      await service.send(pet: _pet(), text: 'hello', userLanguage: 'en');
      await service.dispose();

      expect(engine.sessions.single.closed, isTrue);
      expect(service.isModelAvailable, isFalse);
    });
  });

  group('LocalChatService output ceilings', () {
    test('a long-form request asks for the long-form budget', () async {
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(engine: engine);

      await service.send(
        pet: _pet(),
        text: 'write me a story about the sea',
        userLanguage: 'en',
      );

      expect(engine.requests.single.maxOutputTokens, 640);
    });

    test('ordinary chat keeps the short budget', () async {
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(engine: engine);

      await service.send(pet: _pet(), text: 'hello', userLanguage: 'en');
      await service.send(
        pet: _pet(),
        text: 'write me a story about the sea',
        userLanguage: 'en',
      );

      expect(engine.requests.first.maxOutputTokens, 160);
      // A different ceiling is a different session: the budget is fixed when
      // the session is created.
      expect(engine.requests.last.maxOutputTokens, 640);
    });
  });

  group('LocalChatService serialisation', () {
    test('two concurrent sends run one after the other on one session',
        () async {
      final engine = _FakeEngine()..scripts = <List<EngineReply>>[_says('ok')];
      final service = LocalChatService(engine: engine);

      final first =
          service.send(pet: _pet(), text: 'first', userLanguage: 'en');
      final second =
          service.send(pet: _pet(), text: 'second', userLanguage: 'en');
      await Future.wait(<Future<String>>[first, second]);

      expect(engine.openCount, 1);
      expect(engine.sessions.single.userTurns.length, 2);
      expect(engine.sessions.single.userTurns[0], endsWith('first'));
      expect(engine.sessions.single.userTurns[1], endsWith('second'));
      expect(engine.inferenceCount, 2);
    });

    test('isGenerating is true only while a turn is in flight', () async {
      final engine = _FakeEngine()
        ..chunkDelay = const Duration(milliseconds: 10)
        ..scripts = <List<EngineReply>>[_says('a|b|c')];
      final service = LocalChatService(engine: engine);

      final done = service.send(pet: _pet(), text: 'hi', userLanguage: 'en');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(service.isGenerating, isTrue);
      await done;
      expect(service.isGenerating, isFalse);
    });
  });

  group('LocalChatService cancellation', () {
    test('cancelling keeps the partial reply and does not fall back', () async {
      final engine = _FakeEngine()
        ..chunkDelay = const Duration(milliseconds: 10)
        ..scripts = <List<EngineReply>>[_says('Hello| there| my| friend')];
      final service = LocalChatService(engine: engine);

      final values = <String>[];
      final finished = Completer<void>();
      service
          .stream(pet: _pet(), text: 'talk to me', userLanguage: 'en')
          .listen(values.add, onDone: finished.complete);

      await Future<void>.delayed(const Duration(milliseconds: 25));
      await service.cancelGeneration();
      await finished.future;

      expect(engine.sessions.single.stopCalled, isTrue);
      // The session survives a cancel: a stop is not a failure.
      expect(engine.sessions.single.closed, isFalse);
      expect(values, isNotEmpty);
      expect('Hello there my friend', startsWith(values.last));
      expect(service.isGenerating, isFalse);
    });
  });

  group('LocalChatService failure ladder', () {
    test('the offline cooldown stops a retry on every single message',
        () async {
      final engine = _FakeEngine()..openError = StateError('no model file');
      final service = LocalChatService(engine: engine);

      final first = await service.send(
        pet: _pet(),
        text: 'hello',
        userLanguage: 'en',
      );
      final second = await service.send(
        pet: _pet(),
        text: 'hello again',
        userLanguage: 'en',
      );

      expect(first, isNotEmpty);
      expect(second, isNotEmpty);
      // The second message did not pay for a second failed model load.
      expect(engine.openAttempts, 1);
    });

    test('a backend that throws mid-stream is dropped and rerun fresh',
        () async {
      final engine = _FakeEngine()..replyError = StateError('native crash');
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'hello',
        userLanguage: 'en',
      );

      expect(reply, isNotEmpty);
      expect(engine.sessions.single.closed, isTrue);
      expect(service.isModelAvailable, isFalse);
    });

    test('an unsafe reply is replaced by the offline companion', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          _says('let us talk about suicide'),
        ];
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'hello',
        userLanguage: 'en',
      );

      expect(reply.toLowerCase(), isNot(contains('suicide')));
      expect(reply, isNotEmpty);
    });

    test('an English reply to an Arabic message is rejected', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          _says('hello my friend how are you today'),
        ];
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'كيف حالك اليوم',
        userLanguage: 'ar',
      );

      // ReplyGuard refuses a reply in the wrong language; the Arabic offline
      // policy answers instead.
      expect(reply, isNotEmpty);
      expect(reply, isNot(contains('hello my friend')));
    });

    test('reasoning blocks never reach the user', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          _says('<think>hmm|</think>|Woof!'),
        ];
      final service = LocalChatService(engine: engine);

      final reply = await service.send(
        pet: _pet(),
        text: 'hi',
        userLanguage: 'en',
      );

      expect(reply, 'Woof!');
      expect(reply, isNot(contains('think')));
    });
  });

  group('LocalChatService actions', () {
    test('a tool call becomes a typed action and says nothing', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          <EngineReply>[
            const EngineToolCall(
                'add_task', <String, dynamic>{'what': 'buy milk'}),
          ],
        ];
      final service = LocalChatService(engine: engine);
      PetAction? fired;

      final values = await service
          .stream(
            pet: _pet(),
            text: 'add task buy milk',
            userLanguage: 'en',
            onAction: (action) async => fired = action,
          )
          .toList();

      expect(fired, isA<AddTask>());
      expect((fired! as AddTask).what, 'buy milk');
      // The app writes the confirmation, so the model must not also speak.
      expect(values, isEmpty);
      // Every tool call is answered, or the next turn on this session is
      // corrupted by an unanswered call in its history.
      expect(engine.sessions.single.toolResponses.single['name'], 'add_task');
      expect(
        (engine.sessions.single.toolResponses.single['response']!
            as Map<String, dynamic>)['status'],
        'done',
      );
    });

    test('an action the app cannot perform is still answered', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          <EngineReply>[
            const EngineToolCall('set_fire_to_phone', <String, dynamic>{}),
          ],
        ];
      final service = LocalChatService(engine: engine);
      var fired = false;

      final values = await service
          .stream(
            pet: _pet(),
            text: 'burn it',
            userLanguage: 'en',
            onAction: (action) async => fired = true,
          )
          .toList();

      expect(fired, isFalse);
      expect(
        (engine.sessions.single.toolResponses.first['response']!
            as Map<String, dynamic>)['status'],
        'unknown_action',
      );
      // A model that keeps inventing tools cannot leave the user with nothing:
      // after the bounded retry the offline policy speaks.
      expect(values, isNotEmpty);
      // A rejected action is not a poisoned session.
      expect(engine.sessions.single.closed, isFalse);
      expect(engine.sessions.single.replyCount, 2);
    });

    test('a refused tool call is answered in prose on the retry', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          <EngineReply>[
            const EngineToolCall(
                'add_reminder', <String, dynamic>{'what': 'x'}),
          ],
          _says('I could not set that, but I am here.'),
        ];
      final service = LocalChatService(engine: engine);

      final values = await service
          .stream(pet: _pet(), text: 'remind me', userLanguage: 'en')
          .toList();

      // The app never got a valid action, so the model was asked once more and
      // produced a real reply instead of the user seeing a canned line.
      expect(values.last, 'I could not set that, but I am here.');
      expect(engine.sessions.single.replyCount, 2);
      expect(
        (engine.sessions.single.toolResponses.single['response']!
            as Map<String, dynamic>)['status'],
        'unknown_action',
      );
    });

    test('prose after a tool call is suppressed', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          <EngineReply>[
            const EngineToolCall(
              'add_reminder',
              <String, dynamic>{'minutes_from_now': 20, 'what': 'water'},
            ),
            const EngineText('All set!'),
          ],
        ];
      final service = LocalChatService(engine: engine);
      var count = 0;

      final values = await service
          .stream(
            pet: _pet(),
            text: 'remind me in 20 minutes to drink water',
            userLanguage: 'en',
            onAction: (action) async => count++,
          )
          .toList();

      expect(count, 1);
      expect(values.where((v) => v.contains('All set')), isEmpty);
    });

    test('an invalid reminder time is rejected, not scheduled', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          <EngineReply>[
            const EngineToolCall(
              'add_reminder',
              <String, dynamic>{'minutes_from_now': -5, 'what': 'water'},
            ),
          ],
        ];
      final service = LocalChatService(engine: engine);
      var fired = false;

      await service
          .stream(
            pet: _pet(),
            text: 'remind me',
            userLanguage: 'en',
            onAction: (action) async => fired = true,
          )
          .toList();

      expect(fired, isFalse);
    });

    test('a throwing action callback does not lose the turn', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[
          <EngineReply>[
            const EngineToolCall('add_task', <String, dynamic>{'what': 'x'}),
          ],
        ];
      final service = LocalChatService(engine: engine);

      // A failed appliance is the app's problem, not the model's. The callback's
      // error is logged and swallowed so the side effect cannot take the whole
      // turn — and the session — down with it.
      await service
          .stream(
            pet: _pet(),
            text: 'add task x',
            userLanguage: 'en',
            onAction: (action) async => throw StateError('storage full'),
          )
          .toList();

      expect(engine.sessions.single.toolResponses, isNotEmpty);
      expect(engine.sessions.single.closed, isFalse);
      expect(
        DiagLog.snapshot().any((e) => e.message.contains('callback failed')),
        isTrue,
      );
    });
  });

  group('LocalChatService cost', () {
    test('twenty messages cost twenty generations, not forty', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('Woof| there| friend')];
      final service = LocalChatService(
        engine: engine,
        // Big enough that the conversation never needs rebuilding, so the
        // count measures inferences rather than sessions.
        contextBudgetChars: 1 << 20,
      );
      final pet = _pet();

      for (var i = 0; i < 20; i++) {
        final reply = await service.send(
          pet: pet,
          text: 'message number $i',
          userLanguage: 'en',
        );
        expect(reply, 'Woof there friend');
      }

      // The old code ran a throwaway classification generation before every
      // reply, so twenty messages cost forty. The action menu now rides on
      // the conversation session.
      expect(engine.inferenceCount, 20);
      expect(engine.openCount, 1);
    });
  });

  group('the conversation session is never given the tool menu', () {
    // Verified on device twice: the 230M given the six-tool menu answered
    // an ordinary question with tool-call machinery, and the 1.2B then
    // did the same (spurious calls named after the pet, a second burned
    // generation, call-shaped prose the guard rejected) — every answer
    // became the offline line after a long wait. A catalogue capability
    // proven in a lab is not proof on this device/engine pairing, so no
    // brain gets the menu on the conversation session today.
    test('the 230M is not given the menu', () async {
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      final service = LocalChatService(engine: engine);
      engine.scripts = const [
        [EngineText('hello there')],
      ];

      await service.send(pet: PetState()..name = 'Rex', text: 'what is up?');

      expect(engine.requests.single.toolsEnabled, isFalse);
    });

    test('the 1.2B is not given the menu either (device evidence)', () async {
      final engine = _FakeEngine(modelId: 'LFM2.5-1.2B-Instruct_int4');
      final service = LocalChatService(engine: engine);
      engine.scripts = const [
        [EngineText('hello there')],
      ];

      await service.send(pet: PetState()..name = 'Rex', text: 'what is up?');

      expect(engine.requests.single.toolsEnabled, isFalse);
    });

    test('an unknown model is not given the menu either', () async {
      final engine = _FakeEngine(modelId: 'some-future-model');
      final service = LocalChatService(engine: engine);
      engine.scripts = const [
        [EngineText('hello there')],
      ];

      await service.send(pet: PetState()..name = 'Rex', text: 'what is up?');

      expect(engine.requests.single.toolsEnabled, isFalse);
    });
  });

  group('LocalChatService oneShot', () {
    test('a one-shot opens and closes its own session', () async {
      final engine = _FakeEngine()
        ..scripts = <List<EngineReply>>[_says('a funny line')];
      final service = LocalChatService(engine: engine);

      final line = await service.oneShot(
        instruction: 'tell a joke',
        language: ChatLanguage.english,
      );

      expect(line, 'a funny line');
      expect(engine.openCount, 1);
      expect(engine.sessions.single.closed, isTrue);
      // It must not disturb the conversation session, so it never asks for
      // the tool menu.
      expect(engine.requests.single.toolsEnabled, isFalse);
    });

    test('a one-shot declines a model it was not asked for', () async {
      final engine = _FakeEngine(modelId: 'gemma-3-270m')
        ..scripts = <List<EngineReply>>[_says('unused')];
      final service = LocalChatService(engine: engine);
      final bigger = recommendedModels.firstWhere((m) => m.id != 'gemma-3-270m',
          orElse: () => recommendedModels.first);

      final line = await service.oneShot(
        instruction: 'write a story',
        language: ChatLanguage.english,
        preferModel: bigger,
      );

      expect(line, isNull);
      expect(engine.openCount, 0);
    });

    test('a one-shot returns null when no model is installed', () async {
      final engine = _FakeEngine(modelId: null);
      final service = LocalChatService(engine: engine);

      final line = await service.oneShot(
        instruction: 'tell a joke',
        language: ChatLanguage.english,
      );

      expect(line, isNull);
      expect(engine.openCount, 0);
    });
  });

  group('LocalChatService persona', () {
    test('the system instruction carries the persona and the action menu', () {
      final instruction = LocalChatService.systemInstruction(
        _pet(name: 'Luna'),
        null,
        ChatLanguage.english,
      );

      expect(instruction, contains('Luna'));
      expect(instruction, contains('puppy'));
      expect(instruction, contains('playful'));
      // The menu and the parser come from the same place.
      for (final name in PetAction.schemas.keys) {
        expect(instruction, contains(name));
      }
    });

    test('the Arabic instruction is Arabic and names the pet', () {
      final instruction = LocalChatService.systemInstruction(
        _pet(name: 'لونا'),
        null,
        ChatLanguage.arabic,
      );

      expect(instruction, contains('لونا'));
      expect(ReplyGuardTestHook.mostlyArabic(instruction), isTrue);
    });

    test('the instruction teaches gently and admits uncertainty', () {
      final english = LocalChatService.systemInstruction(
        _pet(name: 'Luna'),
        null,
        ChatLanguage.english,
      );
      expect(english, contains('gentle teacher'));
      expect(english, contains('not sure'));
      expect(english, contains('never repeat'));

      final arabic = LocalChatService.systemInstruction(
        _pet(name: 'لونا'),
        null,
        ChatLanguage.arabic,
      );
      expect(arabic, contains('معلّم لطيف'));
      expect(arabic, contains('غير متأكد'));
      expect(ReplyGuardTestHook.mostlyArabic(arabic), isTrue);
    });

    test('what the user said is remembered in a rebuilt session', () async {
      final dir = await Directory.systemTemp.createTemp('rafiq_memory_test');
      addTearDown(() => dir.delete(recursive: true));
      final memory = ChatMemory(
        fileProvider: () async => File('${dir.path}/memory.json'),
      );
      await memory.add(ChatMessage(fromUser: true, text: 'my name is Sami'));
      await memory.add(
        ChatMessage(fromUser: false, text: 'Nice to meet you, Sami!'),
      );

      final instruction = LocalChatService.systemInstruction(
        _pet(),
        memory,
        ChatLanguage.english,
      );

      expect(instruction, contains('Sami'));
    });
  });

  group('firstTokenPatience', () {
    Duration patienceFor(String? modelId) =>
        LocalChatService(engine: _FakeEngine(modelId: modelId))
            .firstTokenPatience;

    test('the 1.2B brain gets a window its session open can fit inside', () {
      // Regression (2026-12-12): with a flat 25 s the hedge cancelled
      // every 1.2B turn — session open alone took ~15 s on device and
      // the first token landed after the hedge had already replaced
      // the answer with the canned line.
      expect(patienceFor('LFM2.5-1.2B-Instruct_int4'),
          const Duration(seconds: 90));
    });

    test('the tiny brain keeps the short window', () {
      expect(patienceFor('LFM2.5-230M_int4'), const Duration(seconds: 25));
    });

    test('the biggest brain gets the longest window', () {
      expect(patienceFor('gemma-4-E2B-it'), const Duration(seconds: 150));
    });

    test('unknown or missing brains keep the short window', () {
      expect(patienceFor('some-future-model'), const Duration(seconds: 25));
      expect(patienceFor(null), const Duration(seconds: 25));
    });
  });

  group('gpu auto-probe', () {
    // The probe exists because CPU generation of the smart tier is the
    // reply-latency wall, while a GPU-create segfault cannot be caught
    // in-process. The contract: try GPU once on smart/genius tiers,
    // remember the verdict forever, never retry after a death.
    Future<SharedPreferences> freshPrefs(
        [Map<String, Object> values = const <String, Object>{}]) async {
      SharedPreferences.setMockInitialValues(values);
      return SharedPreferences.getInstance();
    }

    LocalChatService serviceFor(_FakeEngine engine) {
      engine.scripts = const [
        [EngineText('hello there')],
      ];
      return LocalChatService(engine: engine);
    }

    test('a smart brain probes GPU on its first session', () async {
      final prefs = await freshPrefs();
      final engine = _FakeEngine(modelId: 'LFM2.5-1.2B-Instruct_int4');
      final service = serviceFor(engine);

      await service.send(pet: PetState()..name = 'Rex', text: 'hi');

      expect(engine.requests.single.preferGpu, isTrue);
      expect(prefs.getString('chat_gpu_probe'), 'ok');
    });

    test('a proven probe keeps using GPU', () async {
      await freshPrefs(<String, Object>{'chat_gpu_probe': 'ok'});
      final engine = _FakeEngine(modelId: 'LFM2.5-1.2B-Instruct_int4');
      final service = serviceFor(engine);

      await service.send(pet: PetState()..name = 'Rex', text: 'hi');

      expect(engine.requests.single.preferGpu, isTrue);
    });

    test('a probe that died last launch stays on CPU forever', () async {
      final prefs = await freshPrefs(<String, Object>{
        'chat_gpu_probe': 'trying',
      });
      final engine = _FakeEngine(modelId: 'LFM2.5-1.2B-Instruct_int4');
      final service = serviceFor(engine);

      await service.send(pet: PetState()..name = 'Rex', text: 'hi');

      expect(engine.requests.single.preferGpu, isFalse);
      expect(prefs.getString('chat_gpu_probe'), 'bad');
    });

    test('a light brain is never probed', () async {
      final prefs = await freshPrefs();
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      final service = serviceFor(engine);

      await service.send(pet: PetState()..name = 'Rex', text: 'hi');

      expect(engine.requests.single.preferGpu, isFalse);
      expect(prefs.getString('chat_gpu_probe'), isNull);
    });

    test('the person\'s explicit GPU setting wins when not condemned',
        () async {
      await freshPrefs(<String, Object>{'chat_gpu_probe': 'ok'});
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      final service = serviceFor(engine);

      await service.send(
        pet: PetState()..name = 'Rex',
        text: 'hi',
        preferGpu: true,
      );

      // Explicit setting: GPU even on a light tier the probe skips.
      expect(engine.requests.single.preferGpu, isTrue);
    });

    test('a bad verdict overrides even the explicit GPU setting', () async {
      // Regression guard (device evidence): the delegate segfaults at
      // engine creation on the test phone. Honouring the toggle there
      // would crash-loop every chat open; the verdict protects the
      // person from their own switch.
      await freshPrefs(<String, Object>{'chat_gpu_probe': 'bad'});
      final engine = _FakeEngine(modelId: 'LFM2.5-1.2B-Instruct_int4');
      final service = serviceFor(engine);

      await service.send(
        pet: PetState()..name = 'Rex',
        text: 'hi',
        preferGpu: true,
      );

      expect(engine.requests.single.preferGpu, isFalse);
    });
  });

  group('routing a long-form turn to a bigger model', () {
    test('a long-form turn promotes before the session opens', () async {
      // The plan asked for `worthSwapping` to be bound to the session
      // lifecycle. It cannot run inside a live session - that discards the
      // conversation - so it runs when the session is already being rebuilt.
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      var promoted = 0;
      final service = LocalChatService(engine: engine)
        ..promoteForLongForm = () async {
          promoted++;
          // The registry now reports the bigger model.
          engine.modelId = 'LFM2.5-1.2B-Instruct_int4';
          return true;
        };
      engine.scripts = const [
        [EngineText('a diary page')],
      ];

      final reply = await service.send(
        pet: PetState()..name = 'Rex',
        text: 'write me a diary page',
      );

      expect(reply, 'a diary page');
      expect(promoted, 1);
      // The session must be recorded against the model it was actually opened
      // on, or the next turn would reuse a session whose model is gone.
      expect(engine.openCount, 1);
    });

    test('a short turn never promotes', () async {
      // Routing every message through the registry would pay disk I/O on every
      // greeting. Only long-form work is worth a reload.
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      var promoted = 0;
      final service = LocalChatService(engine: engine)
        ..promoteForLongForm = () async {
          promoted++;
          return false;
        };
      engine.scripts = const [
        [EngineText('hi')],
      ];

      await service.send(pet: PetState()..name = 'Rex', text: 'hi');

      expect(promoted, 0);
    });

    test('a promotion that throws does not stop the reply', () async {
      // A phone whose registry is unreadable must still write the diary page on
      // the model it already had. Routing is an optimisation; an optimisation
      // that can stop the app working is not one.
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      final service = LocalChatService(engine: engine)
        ..promoteForLongForm = () async => throw StateError('registry gone');
      engine.scripts = const [
        [EngineText('a diary page')],
      ];

      final reply = await service.send(
        pet: PetState()..name = 'Rex',
        text: 'write a story',
      );

      expect(reply, 'a diary page');
      expect(engine.openCount, 1);
    });

    test('the cooldown stops a rebuild loop from hammering the registry',
        () async {
      // A conversation rebuilds its session every time the context budget runs
      // out. Each rebuild is long-form by definition, so without a cooldown
      // every rebuild would stat the model files again.
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      var promoted = 0;
      final service = LocalChatService(engine: engine)
        ..promoteForLongForm = () async {
          promoted++;
          return false;
        };
      engine.scripts = const [
        [EngineText('one')],
      ];

      await service.send(pet: PetState()..name = 'Rex', text: 'write a poem');
      // Force a rebuild by changing the language, which is part of the reuse
      // key, then ask for another long-form turn.
      await service.send(
        pet: PetState()..name = 'Rex',
        text: 'write a poem',
        userLanguage: 'ar',
      );

      expect(promoted, 1,
          reason: 'the cooldown should have suppressed the second');
    });

    test('a promotion that reports no change keeps the same model', () async {
      final engine = _FakeEngine(modelId: 'LFM2.5-230M_int4');
      final service = LocalChatService(engine: engine)
        ..promoteForLongForm = () async => false;
      engine.scripts = const [
        [EngineText('a diary page')],
      ];

      await service.send(pet: PetState()..name = 'Rex', text: 'write a diary');
      expect(engine.modelId, 'LFM2.5-230M_int4');
    });
  });
}

/// Small readability helper so the test does not pull in every guard detail.
class ReplyGuardTestHook {
  static bool mostlyArabic(String text) {
    var arabic = 0;
    var latin = 0;
    for (final rune in text.runes) {
      if (rune >= 0x0600 && rune <= 0x06ff) {
        arabic++;
      } else if ((rune >= 0x41 && rune <= 0x5a) ||
          (rune >= 0x61 && rune <= 0x7a)) {
        latin++;
      }
    }
    return arabic > latin;
  }
}
