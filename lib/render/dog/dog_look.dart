import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'dog_painter.dart';

/// Marks in the fur, drawn over the coat.
enum DogMarking { none, eyePatch, backSpots, blaze }

enum DogHat { none, party, crown, beanie, cap, flower }

enum DogNeckwear { none, bandana, bowtie, scarf }

enum DogGlasses { none, round, sunglasses }

/// What the dog wears. Stored as a small JSON string on the pet.
class DogOutfit {
  const DogOutfit({
    this.hat = DogHat.none,
    this.neck = DogNeckwear.none,
    this.glasses = DogGlasses.none,
    this.collar = 0,
  });

  final DogHat hat;
  final DogNeckwear neck;
  final DogGlasses glasses;

  /// Index into [collarColors].
  final int collar;

  static const List<Color> collarColors = [
    Color(0xFFE5484D), // red
    Color(0xFF3E8BFF), // blue
    Color(0xFF2FBF71), // green
    Color(0xFFB36BFF), // purple
    Color(0xFFFF8FC7), // pink
    Color(0xFFFFC94A), // gold
  ];

  Color get collarColor => collarColors[collar.clamp(0, collarColors.length - 1)];

  DogOutfit copyWith({DogHat? hat, DogNeckwear? neck, DogGlasses? glasses, int? collar}) =>
      DogOutfit(
        hat: hat ?? this.hat,
        neck: neck ?? this.neck,
        glasses: glasses ?? this.glasses,
        collar: collar ?? this.collar,
      );

  String toJson() => jsonEncode({
        'h': hat.name,
        'n': neck.name,
        'g': glasses.name,
        'c': collar,
      });

  static DogOutfit fromJson(String? raw) {
    if (raw == null || raw.isEmpty) return const DogOutfit();
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return const DogOutfit();
      T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
          values.where((v) => v.name == name).firstOrNull ?? fallback;
      return DogOutfit(
        hat: pick(DogHat.values, j['h'], DogHat.none),
        neck: pick(DogNeckwear.values, j['n'], DogNeckwear.none),
        glasses: pick(DogGlasses.values, j['g'], DogGlasses.none),
        collar: (j['c'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const DogOutfit();
    }
  }
}

/// A coat colour family.
class DogCoatStyle {
  const DogCoatStyle(this.id, this.coat, {this.markColor});
  final String id;
  final DogCoat coat;

  /// Colour of patches and spots for this coat.
  final Color? markColor;
}

/// Everything about how one particular dog looks: its coat, its marks, its
/// ears and what it wears. Every install gets its own dog from a seed; the
/// classic caramel puppy is seed 0, so pets created before this keep the look
/// their owners know.
class DogLook {
  const DogLook({
    required this.coat,
    this.marking = DogMarking.none,
    this.markColor = const Color(0xFF5B3A22),
    this.perkyEars = false,
    this.outfit = const DogOutfit(),
    this.coatId = 'caramel',
  });

  final DogCoat coat;
  final DogMarking marking;
  final Color markColor;
  final bool perkyEars;
  final DogOutfit outfit;
  final String coatId;

  static const DogLook classic = DogLook(coat: DogCoat.caramel);

  DogLook withOutfit(DogOutfit outfit) => DogLook(
        coat: coat,
        marking: marking,
        markColor: markColor,
        perkyEars: perkyEars,
        outfit: outfit,
        coatId: coatId,
      );

  static const List<DogCoatStyle> coats = [
    DogCoatStyle('caramel', DogCoat.caramel, markColor: Color(0xFF7A4A26)),
    DogCoatStyle(
      'chocolate',
      DogCoat(
        fur: Color(0xFF8A5634),
        furShade: Color(0xFF6E4126),
        furFar: Color(0xFF603820),
        cream: Color(0xFFF6E2C8),
        creamShade: Color(0xFFE2C6A2),
        outline: Color(0xFF3E2414),
        nose: Color(0xFF241510),
        eye: Color(0xFF1A100C),
        iris: Color(0xFF8C5A2B),
        tongue: Color(0xFFF2808E),
        mouth: Color(0xFF5C2229),
        blush: Color(0xFFFF9DAC),
        collar: Color(0xFF3E8BFF),
        tag: Color(0xFFFFC94A),
      ),
      markColor: Color(0xFF4A2B18),
    ),
    DogCoatStyle(
      'snow',
      DogCoat(
        fur: Color(0xFFF7F3EE),
        furShade: Color(0xFFE1D8CE),
        furFar: Color(0xFFD5CABE),
        cream: Color(0xFFFFFFFF),
        creamShade: Color(0xFFEDE6DE),
        outline: Color(0xFF7C6A5C),
        nose: Color(0xFF2B1D17),
        eye: Color(0xFF1F1410),
        iris: Color(0xFF4F6B8A),
        tongue: Color(0xFFF2808E),
        mouth: Color(0xFF5C2229),
        blush: Color(0xFFFF9DAC),
        collar: Color(0xFFB36BFF),
        tag: Color(0xFFFFC94A),
      ),
      markColor: Color(0xFF3B3330),
    ),
    DogCoatStyle(
      'midnight',
      DogCoat(
        fur: Color(0xFF3A3540),
        furShade: Color(0xFF2A2630),
        furFar: Color(0xFF242029),
        cream: Color(0xFFE9C9A0),
        creamShade: Color(0xFFD3B086),
        outline: Color(0xFF16131A),
        nose: Color(0xFF0E0B0F),
        eye: Color(0xFF0E0B0F),
        iris: Color(0xFF8C5A2B),
        tongue: Color(0xFFF2808E),
        mouth: Color(0xFF5C2229),
        blush: Color(0xFFFF9DAC),
        collar: Color(0xFFFFC94A),
        tag: Color(0xFFE5484D),
      ),
      markColor: Color(0xFFC79A66),
    ),
    DogCoatStyle(
      'golden',
      DogCoat(
        fur: Color(0xFFF2C46B),
        furShade: Color(0xFFD9A64C),
        furFar: Color(0xFFC9963F),
        cream: Color(0xFFFFF6E3),
        creamShade: Color(0xFFF3DDB5),
        outline: Color(0xFF7A5226),
        nose: Color(0xFF2B1D17),
        eye: Color(0xFF1F1410),
        iris: Color(0xFF6B4122),
        tongue: Color(0xFFF2808E),
        mouth: Color(0xFF5C2229),
        blush: Color(0xFFFF9DAC),
        collar: Color(0xFF2FBF71),
        tag: Color(0xFFFFF3B0),
      ),
      markColor: Color(0xFFB07A33),
    ),
    DogCoatStyle(
      'ash',
      DogCoat(
        fur: Color(0xFF9EA6B0),
        furShade: Color(0xFF808893),
        furFar: Color(0xFF747C87),
        cream: Color(0xFFF2F4F7),
        creamShade: Color(0xFFDADFE5),
        outline: Color(0xFF3F454D),
        nose: Color(0xFF22262B),
        eye: Color(0xFF15181C),
        iris: Color(0xFF5B87B8),
        tongue: Color(0xFFF2808E),
        mouth: Color(0xFF5C2229),
        blush: Color(0xFFFF9DAC),
        collar: Color(0xFFFF8FC7),
        tag: Color(0xFFFFC94A),
      ),
      markColor: Color(0xFF545B64),
    ),
  ];

  static DogCoatStyle coatById(String id) =>
      coats.where((c) => c.id == id).firstOrNull ?? coats.first;

  /// The dog for [seed]. Seed 0 (or any non-positive value) is the classic
  /// puppy: Isar reads a field added after a pet was saved as the minimum
  /// 64-bit integer, not 0, and an old pet must keep the look it always had.
  static DogLook fromSeed(int seed, {DogOutfit outfit = const DogOutfit()}) {
    if (seed <= 0) return classic.withOutfit(outfit);
    final rng = math.Random(seed);
    final style = coats[rng.nextInt(coats.length)];
    final markRoll = rng.nextDouble();
    final marking = markRoll < 0.35
        ? DogMarking.none
        : markRoll < 0.6
            ? DogMarking.eyePatch
            : markRoll < 0.8
                ? DogMarking.backSpots
                : DogMarking.blaze;
    return DogLook(
      coat: style.coat,
      marking: marking,
      markColor: style.markColor ?? style.coat.furShade,
      perkyEars: rng.nextDouble() < 0.35,
      outfit: outfit,
      coatId: style.id,
    );
  }

  /// A look with the coat swapped (chosen in the wardrobe), the rest kept.
  static DogLook build({
    required String coatId,
    required DogMarking marking,
    required bool perkyEars,
    DogOutfit outfit = const DogOutfit(),
  }) {
    final style = coatById(coatId);
    return DogLook(
      coat: style.coat,
      marking: marking,
      markColor: style.markColor ?? style.coat.furShade,
      perkyEars: perkyEars,
      outfit: outfit,
      coatId: style.id,
    );
  }

  /// Stored on the pet as JSON: coat, marking and ears. Empty = from seed.
  String toJson() => jsonEncode({
        'coat': coatId,
        'mark': marking.name,
        'perky': perkyEars,
      });

  /// The pet's look: an explicit choice if one was saved, otherwise the one
  /// its seed gives.
  static DogLook resolve({
    required int seed,
    required String lookJson,
    required String outfitJson,
  }) {
    final outfit = DogOutfit.fromJson(outfitJson);
    if (lookJson.isNotEmpty) {
      try {
        final j = jsonDecode(lookJson);
        if (j is Map && j['coat'] is String) {
          return build(
            coatId: j['coat'] as String,
            marking: DogMarking.values
                    .where((m) => m.name == j['mark'])
                    .firstOrNull ??
                DogMarking.none,
            perkyEars: j['perky'] == true,
            outfit: outfit,
          );
        }
      } catch (_) {}
    }
    return fromSeed(seed, outfit: outfit);
  }
}
