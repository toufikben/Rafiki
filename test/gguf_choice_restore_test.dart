import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_free_mode.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/ai/local_model_manager.dart';
import 'package:rafiq/ai/model_router.dart';
import 'package:rafiq/ai/model_swap.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A documents directory the manager can find without a device.
class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this._docs);

  final String _docs;

  @override
  Future<String?> getApplicationDocumentsPath() async => _docs;
}

/// Regression test for the lost GGUF choice: the owner picked
/// Qwen3-1.7B-GGUF, used it, and on the next launch was back on an old
/// plugin brain. Root cause: startup `restoreChosen()` re-activated
/// the plugin's record through `activate()`, whose explicit-switch
/// side effect clears the GGUF selection — silently erasing a
/// recorded choice that startup rehydration must never undo.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docs;

  setUp(() async {
    docs = await Directory.systemTemp.createTemp('gguf_restore');
    PathProviderPlatform.instance = _FakePathProvider(docs.path);
    final ggufDir =
        Directory('${docs.path}${Platform.pathSeparator}models-gguf')
          ..createSync(recursive: true);
    await File('${ggufDir.path}${Platform.pathSeparator}'
            'Qwen3-1.7B-Q4_K_M.gguf')
        .writeAsBytes(const [0]);
  });

  tearDown(() async {
    if (docs.existsSync()) await docs.delete(recursive: true);
  });

  test('a persisted GGUF choice survives startup restore', () async {
    SharedPreferences.setMockInitialValues(const {
      'gguf_active_file': 'Qwen3-1.7B-Q4_K_M.gguf',
      'active_inference_filename': 'LFM2.5-1.2B-Instruct_int4.litertlm',
    });

    final restored = await LocalModelManager().restoreChosen();

    expect(restored, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('gguf_active_file'),
      'Qwen3-1.7B-Q4_K_M.gguf',
      reason: 'startup restore must never erase the recorded choice',
    );
    final active = await LocalModelManager().activeGguf();
    expect(active?.fileName, 'Qwen3-1.7B-Q4_K_M.gguf');
  });

  test('restore with no GGUF choice and no plugin file is a no-op', () async {
    SharedPreferences.setMockInitialValues(const {
      'active_inference_filename': 'missing-model.litertlm',
    });

    expect(await LocalModelManager().restoreChosen(), isNull);
    expect(await LocalModelManager().activeGguf(), isNull);
  });

  test(
      'long-form promotion keeps a persisted GGUF brain and routes to the '
      'GGUF activator, never the plugin', () async {
    SharedPreferences.setMockInitialValues(const {
      'gguf_active_file': 'Qwen3-1.7B-Q4_K_M.gguf',
    });
    final activated = <String>[];
    final service = ModelSwapService(
      installedFn: () async => ['Qwen3-1.7B-Q4_K_M.gguf'],
      activateFn: (name) async => activated.add(name),
    );

    final decision = await service.prepareFor(TaskKind.longForm);

    expect(decision.outcome, SwapOutcome.alreadyRight);
    expect(decision.preferredModel?.id, 'qwen3-1.7b-gguf');
    expect(activated, isEmpty);
  });

  test(
      'swapping to an installed GGUF brain writes the GGUF selection '
      'instead of clearing it', () async {
    SharedPreferences.setMockInitialValues(const {});
    final service = ModelSwapService(
      installedFn: () async => ['Qwen3-1.7B-Q4_K_M.gguf'],
    );

    final decision = await service.prepareFor(TaskKind.longForm);

    expect(decision.outcome, SwapOutcome.swapped);
    expect(decision.to?.id, 'qwen3-1.7b-gguf');
    final active = await LocalModelManager().activeGguf();
    expect(active?.fileName, 'Qwen3-1.7B-Q4_K_M.gguf');
  });

  test('free answers mode defaults off, toggles, and gives both prompts',
      () async {
    SharedPreferences.setMockInitialValues(const {});
    expect(await ChatFreeMode.isEnabled(), isFalse);
    await ChatFreeMode.setEnabled(true);
    expect(await ChatFreeMode.isEnabled(), isTrue);
    await ChatFreeMode.setEnabled(false);
    expect(await ChatFreeMode.isEnabled(), isFalse);
    expect(
      ChatFreeMode.instruction(ChatLanguage.arabic),
      contains('AnimAi'),
    );
    expect(
      ChatFreeMode.instruction(ChatLanguage.english),
      contains('AnimAi'),
    );
  });
}
