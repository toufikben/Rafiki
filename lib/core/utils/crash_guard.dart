import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Records the errors the framework never sees.
///
/// ## The hole this closes
/// `FlutterError.onError` catches errors thrown **inside a frame**: build,
/// layout, paint, and the synchronous part of a gesture callback. It does not
/// catch a future that completes with an error and is never awaited, because
/// there is no frame and nobody is listening. Dart routes those to
/// `PlatformDispatcher.instance.onError`, and the app was not setting it, so on
/// a real device they ended with this:
///
///     E/flutter: [ERROR:flutter/runtime/dart_vm_initializer.cc(39)]
///     Unhandled Exception: ...
///
/// …which is invisible to the user, invisible to the diagnostics screen, and
/// gone the moment logcat rotates. The most likely shape of such a bug is
/// exactly the kind this app has plenty of: a plugin call inside `unawaited`,
/// a notification callback, a platform channel that fails on one phone model.
/// The user sees a screen that never updates, and we see nothing at all.
///
/// ## What it deliberately does not record
///
/// A crash reporter that ships conversation content is a privacy incident, not
/// a feature, and this app's whole promise is that the pet is local. So:
///
/// - the message is the exception's own `toString` and its stack, nothing else;
/// - no `PetState`, no chat message, no memory fact, and no file path containing
///   a user-chosen name is added by this file;
/// - nothing is ever transmitted. This writes one local file, exactly like the
///   existing framework-error recorder, and the person decides whether to copy
///   it out of the diagnostics screen.
///
/// The one honest caveat: an exception's own message can, in principle, quote
/// user text if some code interpolates it into an error string. That is why
/// [installCrashHooks] only stores the error and stack, and why the diagnostics
/// screen shows the whole report before the person copies it - the decision to
/// share is theirs, informed.

/// Where the last uncaught async error is kept.
///
/// A separate file from `last_framework_error.txt` so a red screen and a silent
/// async failure do not overwrite each other: they have different causes and
/// the person may need to report both.
Future<File> _asyncErrorFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/last_async_error.txt');
}

/// Keeps at most this many characters of a stack.
///
/// A stack that is megabytes long is not more useful than one that is ten
/// kilobytes long, and it makes the report impossible to read or paste. The top
/// of the stack is where the throw happened, so truncation keeps the useful end.
const int _maxStackChars = 8000;

/// Truncates from the *end*, because the frames nearest the throw are first.
String _trimStack(String? stack) {
  if (stack == null) return '';
  if (stack.length <= _maxStackChars) return stack;
  return '${stack.substring(0, _maxStackChars)}\n…stack truncated…';
}

/// Records one uncaught asynchronous error.
///
/// Never throws: this runs on the error path, and an error reporter that fails
/// converts a handled bug into a second, louder one.
Future<void> recordAsyncError(Object error, StackTrace? stack) async {
  try {
    final buffer = StringBuffer()
      ..writeln(DateTime.now().toIso8601String())
      ..writeln(error.toString())
      ..writeln()
      ..writeln(_trimStack(stack?.toString()));
    final file = await _asyncErrorFile();
    await file.writeAsString(buffer.toString());
  } catch (_) {
    // Recording must never break the error path itself.
  }
}

/// Returns the recorded async error report, or null when none was recorded.
Future<String?> readLastAsyncError() async {
  try {
    final file = await _asyncErrorFile();
    if (!await file.exists()) return null;
    return await file.readAsString();
  } catch (_) {
    return null;
  }
}

/// Deletes the recorded async error report, if any.
Future<void> clearLastAsyncError() async {
  try {
    final file = await _asyncErrorFile();
    if (await file.exists()) await file.delete();
  } catch (_) {}
}

/// Where an uncaught async error was reported, for the diagnostics line.
enum AsyncErrorSink {
  /// The error was written to disk; the diagnostics screen can show it.
  recorded,

  /// Writing failed, so the error only reached the console. The report will be
  /// missing this failure and the diagnostics screen must not pretend
  /// otherwise.
  consoleOnly,
}

/// The function shape `PlatformDispatcher.onError` expects.
///
/// Returns `true` when the error was handled. Returning `true` tells the
/// engine not to crash the isolate, which is the difference between "the app
/// kept running and recorded why" and "the app vanished". A pet app must stay
/// up: losing one animation is survivable, losing the session is not.
typedef AsyncErrorHandler = bool Function(Object error, StackTrace stack);

/// Builds the handler, separated from installing it so tests can call it
/// directly on a host where there is no platform dispatcher.
///
/// [record] and [log] are injectable for the same reason: a test must be able
/// to prove what was written without touching the real documents directory.
AsyncErrorHandler crashHandler({
  Future<void> Function(Object error, StackTrace stack) record =
      recordAsyncError,
  void Function(String message)? log,
  void Function(AsyncErrorSink sink)? onSink,
}) {
  return (Object error, StackTrace stack) {
    // Fire-and-forget is correct here: the handler is synchronous, and the
    // caller is the engine's error path, which cannot await.
    unawaited(
      record(error, stack).then(
        (_) => onSink?.call(AsyncErrorSink.recorded),
        onError: (Object _) => onSink?.call(AsyncErrorSink.consoleOnly),
      ),
    );
    final line = 'uncaught: $error';
    if (log != null) {
      log(line);
    } else {
      debugPrint(line);
    }
    // Handled. See [AsyncErrorHandler]: this is what keeps the pet on screen.
    return true;
  };
}

/// Installs the handler on the current platform dispatcher.
///
/// Called once from `main`, after `ensureInitialized`. Kept in its own function
/// so `main` stays readable and so the ordering test can see it without running
/// the whole binary.
void installCrashHooks({
  Future<void> Function(Object error, StackTrace stack) record =
      recordAsyncError,
}) {
  PlatformDispatcher.instance.onError = crashHandler(record: record);
}
