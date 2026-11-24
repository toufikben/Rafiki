import 'package:flutter_gemma/flutter_gemma.dart';

import '../core/utils/diag_log.dart';
import 'chat_engine.dart';

/// The production [ChatEngine]: the `flutter_gemma` plugin, wrapped so the rest
/// of the app never imports it.
///
/// Every plugin type that leaks past this file is a type a test cannot fake.
/// The mapping is one-way and lossless in both directions: the app's
/// [EngineReply] carries only what the service acts on, and the plugin's
/// `ModelResponse` carries a scratchpad the pet must never speak, which is
/// dropped here rather than in the service.
class FlutterGemmaChatEngine implements ChatEngine {
  const FlutterGemmaChatEngine();

  @override
  bool get hasModel => FlutterGemma.activeModelSpec != null;

  @override
  String? get activeModelId => FlutterGemma.activeModelSpec?.name;

  @override
  Future<ChatSession> open(ChatOpenRequest request) async {
    // CPU by default: the OpenCL GPU accelerator segfaults
    // (SIGSEGV in libLiteRtOpenClAccelerator.so) during engine creation on
    // several Mali/Adreno devices — verified via on-device tombstone. GPU stays
    // available as an explicit opt-in for phones whose drivers cope.
    final model = await FlutterGemma.getActiveModel(
      maxTokens: request.maxTokens,
      preferredBackend:
          request.preferGpu ? PreferredBackend.gpu : PreferredBackend.cpu,
    );
    final spec = FlutterGemma.activeModelSpec;
    final chat = await model.createChat(
      temperature: request.temperature,
      topK: 40,
      topP: 0.95,
      randomSeed: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
      maxOutputTokens: request.maxOutputTokens,
      isThinking: false,
      modelType: spec?.modelType,
      systemInstruction: request.systemInstruction,
      tools: request.toolsEnabled
          ? [
              for (final tool in request.tools)
                Tool(
                  name: tool.name,
                  description: tool.description,
                  parameters: tool.schema,
                ),
            ]
          : const <Tool>[],
      supportsFunctionCalls: request.toolsEnabled,
      // The menu is offered, not forced: most messages are conversation, and a
      // model told it must call a tool will invent one.
      toolChoice: request.toolsEnabled ? ToolChoice.auto : ToolChoice.none,
    );
    DiagLog.event(
      'chat-engine: session open (${spec?.name}, '
      '${request.preferGpu ? 'gpu' : 'cpu'}'
      '${request.toolsEnabled ? ', tools' : ''})',
    );
    return _GemmaSession(chat);
  }
}

class _GemmaSession implements ChatSession {
  _GemmaSession(this._chat);

  final InferenceChat _chat;

  @override
  Future<void> addUser(String text) =>
      _chat.addQueryChunk(Message(text: text, isUser: true));

  @override
  Future<void> addToolResponse({
    required String name,
    required Map<String, dynamic> response,
  }) =>
      _chat.addQueryChunk(
          Message.toolResponse(toolName: name, response: response));

  @override
  Stream<EngineReply> reply() async* {
    await for (final response in _chat.generateChatResponseAsync()) {
      switch (response) {
        case TextResponse(:final token):
          yield EngineText(token);
        case FunctionCallResponse(:final name, :final args):
          yield EngineToolCall(name, args);
        case ParallelFunctionCallResponse(:final calls):
          // Flattened deliberately. The service decides which call to honour;
          // the engine does not know that the app's menu has no actions worth
          // combining.
          for (final call in calls) {
            yield EngineToolCall(call.name, call.args);
          }
        case ThinkingResponse():
          // The scratchpad is not the pet's voice. Dropped here so the
          // service's stream only ever contains things it may say.
          break;
      }
    }
  }

  @override
  Future<void> stop() => _chat.stopGeneration();

  @override
  Future<void> close() => _chat.close();
}
