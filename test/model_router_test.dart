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
        // Null is allowed now, and for `longForm` with these two it is the
        // correct answer: both are conversation-only models. The old version
        // of this test demanded a non-null model for every kind, which is what
        // forced the router to hand a diary page to a 230M.
        if (model != null) {
          expect(installed, contains(model.id), reason: 'kind $kind');
        }
      }
      // The kinds that need only conversation still resolve.
      expect(router.modelFor(TaskKind.quick), isNotNull);
      expect(router.modelFor(TaskKind.conversation), isNotNull);
      // And the one that needs prose does not.
      expect(router.modelFor(TaskKind.longForm), isNull);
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

    test('a conversation-only model is never proposed for long-form work', () {
      // This is the defect the capability gate exists for. The old assertion
      // here was `expect(model!.id, 'lfm2.5-230m')` — it encoded "the only
      // model present gets every task", which is how a 230M ended up writing
      // diary pages. Null is the honest answer; the caller falls back to its
      // own template, which reads better than four rambling sentences.
      final router = ModelRouter(installedModelIds: const {'lfm2.5-230m'});
      expect(router.modelFor(TaskKind.longForm), isNull);
      // Short work still runs on it: the model is not useless, it is limited.
      expect(router.modelFor(TaskKind.quick)?.id, 'lfm2.5-230m');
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
      expect(router.modelFor(TaskKind.conversation)!.id,
          defaultRecommendedModelId);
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
      expect(
          ModelRouter.classifyMessage('write me a story'), TaskKind.longForm);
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

  group('capability, not size', () {
    test('every TaskKind declares a capability', () {
      // The mapping is an extension with a switch, so a new kind would fail to
      // compile — but only where the switch is exhaustive. This asserts the
      // property directly, so the enum growing without a decision is caught
      // here rather than in whichever screen happens to use the new kind.
      for (final kind in TaskKind.values) {
        expect(ModelCapability.values, contains(kind.requires),
            reason: 'kind $kind');
      }
    });

    test('every catalog model declares at least conversation', () {
      // A model with no capabilities could never be chosen for anything, which
      // would make it installable and permanently unused.
      for (final model in recommendedModels) {
        expect(model.can(ModelCapability.conversation), isTrue,
            reason: model.id);
      }
    });

    test('the recommended default can write prose', () {
      // If the model the app tells everyone to install could not write a diary
      // page, the routing feature would be pointless on a default install.
      expect(defaultRecommendedModel.can(ModelCapability.longForm), isTrue);
    });

    test('long-form work is never routed to a conversation-only model', () {
      // The exhaustive version: every subset of the catalog, and for each, if
      // the router answers at all, the answer must be capable.
      final ids = recommendedModels.map((m) => m.id).toList();
      for (var mask = 1; mask < (1 << ids.length); mask++) {
        final installed = <String>{};
        for (var i = 0; i < ids.length; i++) {
          if (mask & (1 << i) != 0) installed.add(ids[i]);
        }
        final router = ModelRouter(installedModelIds: installed);
        final chosen = router.modelFor(TaskKind.longForm);
        if (chosen != null) {
          expect(chosen.can(ModelCapability.longForm), isTrue,
              reason: 'installed: $installed -> ${chosen.id}');
        }
      }
    });

    test('a phone with only small models gets null for long-form', () {
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'qwen3-0.6b'},
      );
      expect(router.modelFor(TaskKind.longForm), isNull);
      expect(router.modelFor(TaskKind.conversation), isNotNull);
    });

    test('a phone with a capable model routes long-form to the largest one',
        () {
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'lfm2.5-1.2b', 'gemma4-e2b'},
      );
      expect(router.modelFor(TaskKind.longForm)?.id, 'gemma4-e2b');
    });

    test('adding a capable small model does not change short-task routing', () {
      // The gate must not become a size floor for everything: a one-liner still
      // goes to the smallest model that can hold a sentence.
      final router = ModelRouter(
        installedModelIds: const {'lfm2.5-230m', 'lfm2.5-1.2b'},
      );
      expect(router.modelFor(TaskKind.quick)?.id, 'lfm2.5-230m');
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
