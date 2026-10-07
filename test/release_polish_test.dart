import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/model_install_preflight.dart';
import 'package:rafiq/ai/recommended_models.dart';

void main() {
  group('Recommended local models', () {
    test('catalog offers named, unique options with a resolvable default', () {
      expect(recommendedModels, isNotEmpty);
      final ids = recommendedModels.map((model) => model.id).toSet();
      expect(ids.length, recommendedModels.length);
      for (final model in recommendedModels) {
        expect(model.label.trim(), isNotEmpty);
        expect(model.license.trim(), isNotEmpty);
        expect(model.source.trim(), isNotEmpty);
        expect(model.approxSizeMB, greaterThan(0));
      }
      expect(ids, contains(defaultRecommendedModelId));
      expect(defaultRecommendedModel.id, defaultRecommendedModelId);
      expect(modelStorageGuidance(), contains('Wi-Fi'));
    });

    test('the default is the mid-range "smart" tier, not the heaviest', () {
      // Quality per megabyte decides: the genius tier needs 6 GB of RAM and
      // would fail on most phones, so it is offered, never defaulted.
      expect(defaultRecommendedModel.tier, ModelTier.smart);
      expect(defaultRecommendedModel.minRamGB, lessThanOrEqualTo(4));
    });

    test('every one-tap download is pinned to an exact size and SHA-256', () {
      final hex = RegExp(r'^[0-9a-f]{64}$');
      for (final model in recommendedModels) {
        final url = model.installUrl;
        expect(url, isNotNull, reason: model.id);
        expect(ModelInstallPreflight.isAllowedNetworkUrl(url!), isTrue);
        expect(Uri.parse(url).host, 'huggingface.co');
        expect(model.sha256, matches(hex), reason: model.id);
        expect(
          model.sizeBytes / (1024 * 1024),
          closeTo(model.approxSizeMB, 2),
          reason: '${model.id} size label must match the real file',
        );
      }
    });

    test('only Hugging Face CDNs are trusted as redirect targets', () {
      expect(ModelInstallPreflight.isTrustedRedirectHost('us.aws.cdn.hf.co'),
          isTrue);
      expect(ModelInstallPreflight.isTrustedRedirectHost('us.aws.cdn.co'),
          isFalse);
      expect(ModelInstallPreflight.isTrustedRedirectHost('evil-hf.co.example'),
          isFalse);
    });
  });
}
