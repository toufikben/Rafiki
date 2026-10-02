import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/recommended_models.dart';

void main() {
  group('Recommended local models', () {
    test('catalog offers named options with a best-quality default', () {
      expect(recommendedModels, isNotEmpty);
      final ids = recommendedModels.map((model) => model.id).toSet();
      expect(ids.length, recommendedModels.length);
      for (final model in recommendedModels) {
        expect(model.label.trim(), isNotEmpty);
        expect(model.license.trim(), isNotEmpty);
        expect(model.source.trim(), isNotEmpty);
        expect(model.approxSizeMB, greaterThan(0));
      }
      // The default must resolve to a catalog entry ...
      expect(ids, contains(defaultRecommendedModelId));
      expect(defaultRecommendedModel.id, defaultRecommendedModelId);
      // ... and the default must be the best-quality (largest) option,
      // not the smallest: chat quality is the deciding factor.
      for (final model in recommendedModels) {
        expect(
          defaultRecommendedModel.approxSizeMB,
          greaterThanOrEqualTo(model.approxSizeMB),
        );
      }
      expect(modelStorageGuidance(), contains('Wi-Fi'));
    });
  });
}
