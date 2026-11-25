import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/ai/model_router.dart';
import 'package:rafiq/ai/recommended_models.dart';

/// The router's whole job is to not do something stupid: not propose a model
/// that is not installed, not spend a reload for no gain, and not classify a
/// one-line joke as a request for an essay.
void main() {

  group('modelFor never proposes an uninstalled model', () {
    test('returns null when nothing is installed', () {
      final router = ModelRouter(installedModelIds: const {});
      for (final kind in TaskKind.values) {
        expect(router.modelFor(kind), isNull, reason: 'kind $kind');
      }
    });

    test('only ever returns an id that is installed', () {
      final installed = {'lfm2.5-230m', 'qwen3-0.6b'};
      final router = ModelRouter(installedModelIds: installed);
      for (final kind in TaskKind.values) {
        final model = router.modelFor(kind);
        expect(model, isNotNull, reason: 'kind $kind');
        expect(installed, contains(model!.id), reason: 'kind $kind');
      }
    });

    test('accepts the file names the registry really returns', () {
      // `listInstalled()` returns `ModelInfo.id`, which is the basename of the
      // download URL — not the catalog id. Feeding catalog ids here is what
      // let the router tests pass while the feature was dead on every phone.
      final router = ModelRouter(installedModelIds: const {
        'LFM2.5-230M_int4.litertlm',
        'LFM2.5-1.2B-Instruct_int4.litertlm',
      });
      expect(router.modelFor(TaskKind.quick)!.id, 'lfm2.5-230m');
      expect(router.modelFor(TaskKind.longForm)!.id, 'lfm2.5-1.2b');
    });

    test('ignores a catalog entry that is not installed', () {
      // Only the tiny model is present; long-form must not reach for Gemma.
      final router = ModelRouter(installedModelIds: const {'lfm2.5-230m'});
      final model = router.modelFor(TaskKind.longForm);
      expect(model!.id, 'lfm2.5-230m');
    });
  });

  group('modelFor picks by task shape', () {
    test('quick work goes to the smallest installed model', () {
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'lfm2.5-1.2b', 'gemma4-e2b'},
      );
      expect(router.modelFor(TaskKind.quick)!.id, 'lfm2.5-230m');
      expect(router.modelFor(TaskKind.classify)!.id, 'lfm2.5-230m');
    });

    test('long-form work goes to the largest installed model', () {
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'lfm2.5-1.2b', 'gemma4-e2b'},
      );
      expect(router.modelFor(TaskKind.longForm)!.id, 'gemma4-e2b');
    });

    test('conversation prefers the catalog default when installed', () {
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'lfm2.5-1.2b', 'gemma4-e2b'},
      );
      expect(router.modelFor(TaskKind.conversation)!.id, defaultRecommendedModelId);
    });

    test('conversation falls back to the largest when the default is absent',
        () {
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'gemma4-e2b'},
      );
      expect(router.modelFor(TaskKind.conversation)!.id, 'gemma4-e2b');
    });
  });

  group('allowSwap', () {
    test('a pinned model is never swapped away from', () {
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'gemma4-e2b'},
        allowSwap: false,
      );
      for (final kind in TaskKind.values) {
        expect(router.modelFor(kind), isNull, reason: 'kind $kind');
      }
    });
  });

  group('worthSwapping', () {
    test('is false when there is no target', () {
      expect(worthSwapping(current: 'lfm2.5-1.2b', next: null), isFalse);
    });

    test('is true when nothing is loaded yet', () {
      final target = recommendedModels.first;
      expect(worthSwapping(current: null, next: target), isTrue);
    });

    test('is false when the target is already active', () {
      final target = recommendedModels.first;
      expect(worthSwapping(current: target.id, next: target), isFalse);
    });

    test('is true when the target differs', () {
      final target = recommendedModels.first;
      expect(worthSwapping(current: 'something-else', next: target), isTrue);
    });
  });

  group('classifyMessage', () {
    test('an empty message is quick', () {
      expect(ModelRouter.classifyMessage('   '), TaskKind.quick);
    });

    test('a short line is quick', () {
      expect(ModelRouter.classifyMessage('مرحبا'), TaskKind.quick);
      expect(ModelRouter.classifyMessage('hi'), TaskKind.quick);
    });

    test('a long-form marker wins over length', () {
      expect(ModelRouter.classifyMessage('اكتب لي قصة'), TaskKind.longForm);
      expect(ModelRouter.classifyMessage('write me a story'), TaskKind.longForm);
      expect(ModelRouter.classifyMessage('لخص يومي'), TaskKind.longForm);
    });

    test('a long message with no marker is conversation', () {
      final long = 'أنا أشعر بالتوتر الشديد اليوم لأن العمل كان صعباً جداً '
          'ولم أنم جيداً ولا أعرف ماذا أفعل';
      expect(ModelRouter.classifyMessage(long), TaskKind.conversation);
    });

    test('every message classifies to a real kind', () {
      for (final text in <String>[
        '',
        'hi',
        'اكتب قصة',
        'a' * 200,
        'كيف حالك؟',
      ]) {
        expect(TaskKind.values, contains(ModelRouter.classifyMessage(text)));
      }
    });
  });

  group('languageFor', () {
    test('detects Arabic from the message', () {
      expect(
        ModelRouter.languageFor('كيف حالك'),
        ChatLanguage.arabic,
      );
    });

    test('detects English from the message', () {
      expect(
        ModelRouter.languageFor('how are you'),
        ChatLanguage.english,
      );
    });

    test('falls back to the user setting for an ambiguous message', () {
      expect(
        ModelRouter.languageFor('...', userLanguage: 'ar'),
        ChatLanguage.arabic,
      );
      expect(
        ModelRouter.languageFor('...', userLanguage: 'en'),
        ChatLanguage.english,
      );
    });
  });

  group('describe', () {
    test('names the model when one is chosen', () {
      final router = ModelRouter(installedModelIds: const {'lfm2.5-230m'});
      expect(router.describe(TaskKind.quick), contains('230M'));
    });

    test('says it keeps the active model when none is chosen', () {
      final router = ModelRouter(installedModelIds: const {});
      expect(router.describe(TaskKind.quick), contains('active'));
    });
  });
}
