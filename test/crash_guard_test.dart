import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/utils/crash_guard.dart';

/// The difference between "the pet froze and nobody knows why" and "the pet
/// froze and the report says exactly which plugin threw".
void main() {
  group('crashHandler', () {
    test('handles the error instead of letting the isolate die', () {
      // The contract of PlatformDispatcher.onError is enforced by its return
      // value: `false` terminates the process. This test exists so nobody can
      // "simplify" the handler into a void callback and silently restore the
      // crash.
      final handler = crashHandler(record: (_, __) async {}, log: (_) {});
      final handled = handler(
        StateError('the platform channel is not registered'),
        StackTrace.current,
      );
      expect(handled, isTrue,
          reason:
              'returning false kills the app, which is the bug being fixed');
    });

    test('records the error message and the stack', () async {
      final recorded = <String>[];
      final handler = crashHandler(
        record: (error, stack) async => recorded.add('$error|$stack'),
        log: (_) {},
      );

      handler(StateError('boom'), StackTrace.current);
      // The handler cannot await (it is called from the engine's error path),
      // so the record is scheduled. One microtask turn is enough.
      await Future<void>.delayed(Duration.zero);

      expect(recorded, hasLength(1));
      expect(recorded.single, contains('boom'));
      expect(recorded.single, contains('crash_guard_test.dart'));
    });

    test('reports consoleOnly when writing the report fails', () async {
      final sinks = <AsyncErrorSink>[];
      final handler = crashHandler(
        record: (_, __) async => throw const FileSystemException('no space'),
        log: (_) {},
        onSink: sinks.add,
      );

      handler(StateError('boom'), StackTrace.current);
      await Future<void>.delayed(Duration.zero);

      expect(sinks, [AsyncErrorSink.consoleOnly],
          reason:
              'a failed write must be stated, not swallowed into "recorded"');
    });

    test('reports recorded when writing the report works', () async {
      final sinks = <AsyncErrorSink>[];
      final handler = crashHandler(
        record: (_, __) async {},
        log: (_) {},
        onSink: sinks.add,
      );

      handler(StateError('boom'), StackTrace.current);
      await Future<void>.delayed(Duration.zero);

      expect(sinks, [AsyncErrorSink.recorded]);
    });

    test('never throws, even when the reporter itself is broken', () async {
      // The handler runs on the error path. Throwing from it turns one bug into
      // two, and the second one is the one that crashes.
      final handler = crashHandler(
        record: (_, __) async => throw Exception('reporter exploded'),
        log: (_) {},
      );

      expect(
        () => handler(StateError('original'), StackTrace.current),
        returnsNormally,
      );
      await Future<void>.delayed(Duration.zero);
    });

    test('every error is reported, not only the first', () async {
      final recorded = <String>[];
      final handler = crashHandler(
        record: (error, _) async => recorded.add('$error'),
        log: (_) {},
      );

      handler(StateError('one'), StackTrace.current);
      handler(StateError('two'), StackTrace.current);
      handler(StateError('three'), StackTrace.current);
      await Future<void>.delayed(Duration.zero);

      expect(recorded, hasLength(3));
    });
  });

  group('the report is safe to hand to a stranger', () {
    test('it is written to its own file, not over the framework error', () {
      // Two different failures, two different files. If they shared one, a
      // reproducible red screen would erase the async error that preceded it.
      final source = File('lib/core/utils/crash_guard.dart').readAsStringSync();
      expect(source, contains('last_async_error.txt'));
      expect(source, contains('last_framework_error.txt'),
          reason: 'the comment naming the other file must stay, it explains '
              'why they are separate');
    });

    test('it carries no pet, chat or memory payload', () {
      // The promise of the app is that the pet is local. A crash reporter that
      // attaches the conversation to the report would break that promise the
      // first time someone pastes it into an issue.
      //
      // The check runs on the code with its commentary removed, because the
      // doc comment deliberately names these things to say it does not touch
      // them, and a scan of the raw text cannot tell "never PetState" from
      // "PetState".
      final source = File('lib/core/utils/crash_guard.dart').readAsStringSync();
      final code = source
          .replaceAll(RegExp(r'///.*'), '')
          .replaceAll(RegExp(r'//.*'), '');
      for (final forbidden in const [
        'ChatMessage',
        'PetState',
        'MemoryFact',
        'petName',
      ]) {
        expect(code, isNot(contains(forbidden)),
            reason: 'the recorder must not touch $forbidden');
      }
      // Nothing is transmitted: only a local file write is allowed.
      expect(code, isNot(contains('http')));
      expect(code, isNot(contains('HttpClient')));
    });

    test('the stack is truncated from the end, keeping the throw site', () {
      final source = File('lib/core/utils/crash_guard.dart').readAsStringSync();
      // Truncating from the start would keep the deepest framework frames and
      // throw away the one line that names the caller.
      expect(source, contains('substring(0, _maxStackChars)'));
    });
  });
}
