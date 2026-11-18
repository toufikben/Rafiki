/// The narrow seam between the app's chat logic and the native inference
/// plugin.
///
/// ## Why this exists
///
/// [LocalChatService] is the file that decides when to rebuild a session, how
/// much context fits, when to stop a runaway reply, and what to say when the
/// model produces nothing usable. That is the most failure-prone logic in the
/// app, and it had no tests at all, because every path through it ended in
/// `FlutterGemma` — a plugin that needs a native model file, a platform
/// channel, and a phone.
///
/// This file is the smallest possible description of what the service actually
/// needs from the engine: open a session, send a turn, read replies, stop,
/// close. Nothing about `gemma`, LiteRT, `.task` files or backends appears
/// here, so a test can supply a fake and drive every branch in milliseconds.
///
/// It is deliberately **not** a general-purpose abstraction. Every method
/// exists because one line of the service calls it; there is no speculative
/// surface for a future engine to grow into.
library;

/// A tool the model is allowed to call, described without the plugin's types.
///
/// The schema is JSON Schema, exactly as [PetAction.schemas] declares it, so
/// the description the model receives and the parser that validates its answer
/// are generated from the same map.
class EngineTool {
  const EngineTool({
    required this.name,
    required this.description,
    required this.schema,
  });

  final String name;
  final String description;
  final Map<String, dynamic> schema;
}

/// One thing the model produced: a text token, or a call to a tool.
///
/// Sealed so a future reply kind fails to compile at every `switch` that has
/// to handle it, instead of silently falling through as text.
sealed class EngineReply {
  const EngineReply();
}

/// A token of the reply, already stripped of the model's reasoning blocks by
/// the adapter.
class EngineText extends EngineReply {
  const EngineText(this.token);
  final String token;
}

/// A validated-by-shape tool call. The *meaning* is not validated here: the
/// service runs it through [PetAction.parse], which is the only thing allowed
/// to decide whether an action is real.
class EngineToolCall extends EngineReply {
  const EngineToolCall(this.name, this.args);
  final String name;
  final Map<String, dynamic> args;
}

/// Everything needed to open a session. A record rather than eight positional
/// arguments, because two of them are the same type and would swap silently.
class ChatOpenRequest {
  const ChatOpenRequest({
    required this.systemInstruction,
    required this.preferGpu,
    required this.maxTokens,
    required this.maxOutputTokens,
    required this.temperature,
    this.tools = const <EngineTool>[],
    this.toolsEnabled = false,
  });

  final String systemInstruction;
  final bool preferGpu;
  final int maxTokens;
  final int maxOutputTokens;
  final double temperature;
  final List<EngineTool> tools;
  final bool toolsEnabled;
}

/// One open conversation with the model.
///
/// A session holds the model's context. Rebuilding one is expensive (a full
/// model load), so the service keeps it alive across turns and only replaces
/// it when the budget is spent, the backend changes, or a turn fails.
abstract class ChatSession {
  /// Stages a user turn. The reply is not produced until [reply] is listened
  /// to.
  Future<void> addUser(String text);

  /// Answers a tool call the model already made.
  ///
  /// Required, not optional: the plugin commits every tool call to the chat's
  /// persistent history the moment it yields it, and an unanswered call
  /// corrupts the next turn on the same session. The service must answer even
  /// when it is about to throw the session away.
  Future<void> addToolResponse({
    required String name,
    required Map<String, dynamic> response,
  });

  /// Streams this turn's reply. Ends when the model stops.
  Stream<EngineReply> reply();

  /// Asks the engine to stop generating. The session survives.
  Future<void> stop();

  Future<void> close();
}

/// The engine itself.
abstract class ChatEngine {
  /// Whether a model is installed and selected, whether or not a session is
  /// open yet.
  bool get hasModel;

  /// The id of the selected model, as the catalog names it. Used to detect
  /// that the user installed a different model while a session was open.
  String? get activeModelId;

  /// Opens a session. Throws when the model cannot be loaded, which the
  /// service turns into the offline fallback.
  Future<ChatSession> open(ChatOpenRequest request);
}
