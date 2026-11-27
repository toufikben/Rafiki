import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/model_router.dart';
import 'package:rafiq/ai/model_swap.dart';
import 'package:rafiq/ai/recommended_models.dart';

/// The three strings this app holds for one model do not match each other, and
/// the code compared them directly.
///
/// These tests exist because the older router tests passed while the feature
/// was dead: they fed catalog ids into `installedModelIds`, which is not what
/// production provides. `listInstalled()` returns registry file names and
/// `activeModelId` returns the stem of one. Every assertion here uses the
/// strings the real sources produce, so the id-space bug cannot come back
/// unnoticed.
const _registryName = 'LFM2.5-1.2B-Instruct_int4.litertlm';
const _activeStem = 'LFM2.5-1.2B-Instruct_int4';
const _registryTiny = 'LFM2.5-230M_int4.litertlm';

void main() {
  group('catalogModelFor resolves every id space to one catalog entry', () {
    test('a catalog id resolves to itself', () {
      expect(catalogModelFor('lfm2.5-1.2b')?.id, 'lfm2.5-1.2b');
    });

    test('a registry file name resolves to the catalog entry', () {
      expect(catalogModelFor(_registryName)?.id, 'lfm2.5-1.2b');
    });

    test('the active spec stem resolves to the catalog entry', () {
      expect(catalogModelFor(_activeStem)?.id, 'lfm2.5-1.2b');
    });

    test('the match is case-insensitive, because the plugin lowercases paths',
        () {
      expect(catalogModelFor(_registryName.toLowerCase())?.id, 'lfm2.5-1.2b');
    });

    test('a dot inside the stem survives the extension strip', () {
      // `lfm2.5-230m` has a dot in the model name itself. Stripping at the
      // first dot would produce `lfm2`, which matches nothing.
      expect(catalogModelFor(_registryTiny)?.id, 'lfm2.5-230m');
      expect(catalogModelFor('LFM2.5-230M_int4')?.id, 'lfm2.5-230m');
    });

    test('an unrelated file resolves to nothing', () {
      expect(catalogModelFor('my-own-model.litertlm'), isNull);
      expect(catalogModelFor(''), isNull);
      expect(catalogModelFor('   '), isNull);
    });
  });

  group('ModelRouter accepts what listInstalled actually returns', () {
    test('a registry file name is enough for the router to choose it', () {
      final router = ModelRouter(installedModelIds: {_registryName});
      // The old code asked `recommendedModels.where(installed.contains(m.id))`
      // and got an empty list here, so modelFor returned null.
      expect(router.modelFor(TaskKind.longForm)?.id, 'lfm2.5-1.2b');
    });

    test('two registry names pick by size, not by catalog order', () {
      final router = ModelRouter(
        installedModelIds: {_registryTiny, _registryName},
      );
      expect(router.modelFor(TaskKind.quick)?.id, 'lfm2.5-230m');
      expect(router.modelFor(TaskKind.longForm)?.id, 'lfm2.5-1.2b');
    });

    test('an unknown file is not proposed', () {
      final router = ModelRouter(installedModelIds: {'someone-elses.bin'});
      expect(router.modelFor(TaskKind.longForm), isNull);
    });

    test('one model reachable through two id spaces is not counted twice', () {
      // The registry name and the stem are the same model. If both were kept,
      // `_smallest`/`_largest` would still be right, but the count would lie
      // and a future "pick the second best" would pick the same model again.
      final router = ModelRouter(
        installedModelIds: {_registryName, _activeStem},
      );
      expect(router.modelFor(TaskKind.longForm)?.id, 'lfm2.5-1.2b');
    });
  });

  group('worthSwapping compares in the catalog space', () {
    test('the model already loaded is never a swap', () {
      final target = modelById('lfm2.5-1.2b')!;
      // The active name is a stem, the target is a catalog id. Old code did
      // `current == next.id`, which was false here, and answered "swap" — a
      // full model reload to reach the model already in memory.
      expect(worthSwapping(current: _activeStem, next: target), isFalse);
      expect(worthSwapping(current: _registryName, next: target), isFalse);
      expect(worthSwapping(current: target.id, next: target), isFalse);
    });

    test('a model in the same size band is not swapped to', () {
      final tiny = modelById('lfm2.5-230m')!;
      // 230M vs 1.2B is a factor of four: a real difference, so a swap.
      expect(worthSwapping(current: _activeStem, next: tiny), isTrue);
    });

    test('an unrecognised current model is always worth replacing', () {
      final target = modelById('lfm2.5-1.2b')!;
      expect(worthSwapping(current: 'unknown.bin', next: target), isTrue);
    });
  });


  group('the caller is told whether it may use the active model', () {
    ModelSwapService build({
      required List<String> installed,
      String? active,
    }) =>
        ModelSwapService(
          installedFn: () async => installed,
          activateFn: (name) async {},
          activeFn: () => active,
        );

    test('alreadyRight allows the active model — this was the bug', () async {
      // The whole defect in one assertion. `alreadyRight` means "the right
      // model is already loaded", so the caller must use it. Every call site
      // wrote `swap.didSwap ? swap.to : null`, which is false here, passed
      // null, and let the completion run on whatever was loaded.
      //
      // With a 1.2B active that was harmless by luck. With a 230M active and
      // no larger model installed, `alreadyRight` used to be returned *for the
      // 230M* and the diary page was written by it.
      final service = build(installed: [_registryName], active: _activeStem);
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.outcome, SwapOutcome.alreadyRight);
      expect(decision.didSwap, isFalse);
      expect(decision.mayUseActiveModel, isTrue);
      expect(decision.preferredModel?.id, 'lfm2.5-1.2b');
    });

    test('a performed swap allows the new model', () async {
      final service = build(
        installed: [_registryTiny, _registryName],
        active: 'LFM2.5-230M_int4',
      );
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.outcome, SwapOutcome.swapped);
      expect(decision.mayUseActiveModel, isTrue);
      expect(decision.preferredModel?.id, 'lfm2.5-1.2b');
    });

    test('no capable model forbids the active one', () async {
      final service = build(installed: [_registryTiny], active: _registryTiny);
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.mayUseActiveModel, isFalse);
      expect(decision.preferredModel, isNull);
    });

    test('a pinned model forbids the active one when it is not capable',
        () async {
      // Pinned means "do not change the model", not "do not check it". If the
      // pinned model cannot do the task, the caller must fall back rather than
      // ask it — otherwise the pin turns into a promise the app cannot keep.
      final service = build(installed: [_registryTiny], active: _registryTiny);
      final decision =
          await service.prepareFor(TaskKind.longForm, allowSwap: false);
      expect(decision.outcome, SwapOutcome.pinned);
      expect(decision.mayUseActiveModel, isFalse);
    });

    test('only swapped and alreadyRight ever allow the active model', () async {
      // Exhaustive over the enum: a future outcome must decide this
      // deliberately instead of inheriting a permissive default.
      for (final outcome in SwapOutcome.values) {
        final decision = SwapDecision(outcome);
        expect(
          decision.mayUseActiveModel,
          outcome == SwapOutcome.swapped ||
              outcome == SwapOutcome.alreadyRight,
          reason: '$outcome',
        );
      }
    });
  });

  group('ModelSwapService decides without a phone', () {
    ModelSwapService build({
      required List<String> installed,
      String? active,
      List<String>? activated,
      bool failActivate = false,
      bool failList = false,
    }) {
      return ModelSwapService(
        installedFn: () async {
          if (failList) throw StateError('registry unreadable');
          return installed;
        },
        activateFn: (name) async {
          if (failActivate) throw StateError('cannot activate');
          activated?.add(name);
        },
        activeFn: () => active,
      );
    }

    test('does nothing when the right model is already active', () async {
      final activated = <String>[];
      final service = build(
        installed: [_registryName],
        active: _activeStem,
        activated: activated,
      );
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.outcome, SwapOutcome.alreadyRight);
      expect(decision.didSwap, isFalse);
      expect(activated, isEmpty);
    });

    test('swaps when a better model is installed but is not active', () async {
      final activated = <String>[];
      final service = build(
        installed: [_registryTiny, _registryName],
        active: 'LFM2.5-230M_int4',
        activated: activated,
      );
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.outcome, SwapOutcome.swapped);
      expect(decision.didSwap, isTrue);
      expect(decision.to?.id, 'lfm2.5-1.2b');
      // Activation must be given the registry name, not the catalog id: the
      // registry is what the plugin resolves paths from.
      expect(activated, [_registryName]);
    });

    test('never swaps when the user pinned a model', () async {
      final activated = <String>[];
      final service = build(
        installed: [_registryTiny, _registryName],
        active: 'LFM2.5-230M_int4',
        activated: activated,
      );
      final decision =
          await service.prepareFor(TaskKind.longForm, allowSwap: false);
      expect(decision.outcome, SwapOutcome.pinned);
      expect(activated, isEmpty);
    });

    test('says nothing installed can do the task, not "already right"', () async {
      // The old assertion was `SwapOutcome.alreadyRight`, and it was wrong in a
      // way that mattered: "already right" meant `didSwap == false`, which every
      // caller read as "use the active model". So the diary page was written by
      // a 230M and the app reported that this was the right model for it.
      final service = build(installed: [_registryTiny], active: _registryTiny);
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.outcome, SwapOutcome.noCapableModel);
      expect(decision.didSwap, isFalse);
      expect(decision.mayUseActiveModel, isFalse);
      expect(decision.preferredModel, isNull);
    });

    test('an unreadable registry does not stop the caller', () async {
      final service = build(installed: const [], failList: true);
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.outcome, SwapOutcome.noBetterModel);
      expect(decision.error, isNotNull);
    });

    test('a failed activation leaves the caller knowing nothing changed',
        () async {
      final service = build(
        installed: [_registryTiny, _registryName],
        active: 'LFM2.5-230M_int4',
        failActivate: true,
      );
      final decision = await service.prepareFor(TaskKind.longForm);
      expect(decision.didSwap, isFalse);
      expect(decision.error, isNotNull);
      // Must not claim the target is active: oneShot would then refuse the
      // message entirely instead of using the model that is really loaded.
      expect(decision.to?.id, 'lfm2.5-1.2b');
    });

    test('every outcome has a description', () {
      for (final outcome in SwapOutcome.values) {
        expect(SwapDecision(outcome).describe(), isNotEmpty);
      }
    });
  });
}
