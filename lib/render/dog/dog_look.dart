import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'dog_painter.dart';
import 'dog_rig.dart';
import 'pet_bed.dart';

export 'pet_bed.dart' show DogBed;

/// Marks in the fur, drawn over the coat. Cats add tabby stripes, colour
/// points (siamese) and calico patches; rabbits the dutch pattern.
///
/// The last four are not patterns, they are *where the white is*: a tuxedo cat
/// and a dutch rabbit are both "one colour plus white in specific places", and
/// which places is the whole of the difference. `socks`, `mask`, `tailTip` and
/// `belly` are that vocabulary, and every species can use all four because the
/// anatomy they name is shared.
enum DogMarking {
  none,
  eyePatch,
  backSpots,
  blaze,
  stripes,
  points,
  patches,
  dutch,

  /// White feet, up to the wrist.
  socks,

  /// A darker face across the eyes and muzzle — the raccoon read.
  mask,

  /// A tail of a different colour at the very end.
  tailTip,

  /// A pale underside, brighter than the coat's own cream.
  belly,
}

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
    this.bed = DogBed.cushion,
  });

  /// What it sleeps on. Every pet starts with a plain cushion.
  final DogBed bed;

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

  Color get collarColor =>
      collarColors[collar.clamp(0, collarColors.length - 1)];

  DogOutfit copyWith(
          {DogHat? hat,
          DogNeckwear? neck,
          DogGlasses? glasses,
          int? collar,
          DogBed? bed}) =>
      DogOutfit(
        hat: hat ?? this.hat,
        neck: neck ?? this.neck,
        glasses: glasses ?? this.glasses,
        collar: collar ?? this.collar,
        bed: bed ?? this.bed,
      );

  String toJson() => jsonEncode({
        'h': hat.name,
        'n': neck.name,
        'g': glasses.name,
        'c': collar,
        'b': bed.name,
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
        bed: pick(DogBed.values, j['b'], DogBed.cushion),
      );
    } catch (_) {
      return const DogOutfit();
    }
  }
}

/// A coat colour family.
class DogCoatStyle {
  const DogCoatStyle(
    this.id,
    this.coat, {
    this.markColor,
    this.marking,
    this.fluffy = false,
  });
  final String id;
  final DogCoat coat;

  /// Colour of patches and spots for this coat.
  final Color? markColor;

  /// The pattern this coat always has (a tabby has stripes).
  final DogMarking? marking;

  /// Whether the coat is long enough to break the silhouette.
  ///
  /// This is not a prettiness flag: a Persian and a Siamese are the same
  /// skeleton, and the only thing that tells them apart at this size is that
  /// one of them has fur that sticks out past its own outline. A short coat
  /// with a fringe reads as a *dirty* short coat, so it has to be per-coat.
  final bool fluffy;
}

DogCoat _coat({
  required int fur,
  required int shade,
  required int far,
  required int cream,
  required int creamShade,
  required int outline,
  required int nose,
  required int iris,
  int eye = 0xFF1A120E,
  int collar = 0xFFE5484D,
}) =>
    DogCoat(
      fur: Color(fur),
      furShade: Color(shade),
      furFar: Color(far),
      cream: Color(cream),
      creamShade: Color(creamShade),
      outline: Color(outline),
      nose: Color(nose),
      eye: Color(eye),
      iris: Color(iris),
      tongue: const Color(0xFFF2808E),
      mouth: const Color(0xFF5C2229),
      blush: const Color(0xFFFF9DAC),
      collar: Color(collar),
      tag: const Color(0xFFFFC94A),
    );

final List<DogCoatStyle> catCoats = [
  DogCoatStyle(
      'orangeTabby',
      _coat(
          fur: 0xFFEBA65A,
          shade: 0xFFC9823A,
          far: 0xFFB97331,
          cream: 0xFFFFF2DE,
          creamShade: 0xFFF0D7B4,
          outline: 0xFF6B3D1E,
          nose: 0xFFF29AA8,
          iris: 0xFF9CC94A),
      markColor: const Color(0xFFB8641E),
      marking: DogMarking.stripes),
  DogCoatStyle(
      'grayTabby',
      _coat(
          fur: 0xFFA9AFB7,
          shade: 0xFF878E98,
          far: 0xFF7B828C,
          cream: 0xFFF3F4F6,
          creamShade: 0xFFDCDFE4,
          outline: 0xFF3E434A,
          nose: 0xFFE79AA6,
          iris: 0xFFE6B53A),
      markColor: const Color(0xFF5E646C),
      marking: DogMarking.stripes),
  DogCoatStyle(
      'black',
      _coat(
          fur: 0xFF302C35,
          shade: 0xFF211E26,
          far: 0xFF1A181E,
          cream: 0xFF3D3843,
          creamShade: 0xFF302C35,
          outline: 0xFF0E0D10,
          nose: 0xFF4A3B42,
          iris: 0xFFE8C547),
      markColor: const Color(0xFF1A181E)),
  DogCoatStyle(
      'white',
      _coat(
          fur: 0xFFF8F5F0,
          shade: 0xFFE3DBD1,
          far: 0xFFD6CCC0,
          cream: 0xFFFFFFFF,
          creamShade: 0xFFEDE6DE,
          outline: 0xFF7C6A5C,
          nose: 0xFFF2A0AE,
          iris: 0xFF7FB3E6),
      markColor: const Color(0xFFBDB2A6)),
  DogCoatStyle(
      'calico',
      _coat(
          fur: 0xFFF7F0E7,
          shade: 0xFFE2D6C6,
          far: 0xFFD5C7B5,
          cream: 0xFFFFFFFF,
          creamShade: 0xFFEDE6DE,
          outline: 0xFF5E4A3A,
          nose: 0xFFF29AA8,
          iris: 0xFFC9A63A),
      markColor: const Color(0xFFDB8A3C),
      marking: DogMarking.patches,
      fluffy: true),
  DogCoatStyle(
      'siamese',
      _coat(
          fur: 0xFFF2E6D2,
          shade: 0xFFE0CFB4,
          far: 0xFFD3C1A4,
          cream: 0xFFFBF5EB,
          creamShade: 0xFFEFE3CF,
          outline: 0xFF5A4031,
          nose: 0xFF6B4A3A,
          iris: 0xFF6EA8E8),
      markColor: const Color(0xFF6B4A3A),
      marking: DogMarking.points),
  // `GR-09`: the two cat coats whose *pattern* is the point. A tabby and a
  // solid are one idea in two palettes; these are not.
  DogCoatStyle(
      'tortoiseshell',
      _coat(
          fur: 0xFFD9A05B,
          shade: 0xFF8A5A32,
          far: 0xFF6E4526,
          cream: 0xFFF7E9D2,
          creamShade: 0xFFE5D0B0,
          outline: 0xFF4A2E18,
          nose: 0xFFE89AA6,
          iris: 0xFFC9A63A),
      markColor: const Color(0xFF3A2A22),
      marking: DogMarking.patches),
  DogCoatStyle(
      'tuxedo',
      _coat(
          fur: 0xFF26232A,
          shade: 0xFF1A181E,
          far: 0xFF131116,
          cream: 0xFFFFFFFF,
          creamShade: 0xFFEDEAE6,
          outline: 0xFF0A090C,
          nose: 0xFF3A2E33,
          iris: 0xFF7FB3E6),
      markColor: const Color(0xFFFFFFFF),
      marking: DogMarking.belly),
];

final List<DogCoatStyle> bunnyCoats = [
  DogCoatStyle(
      'snowBunny',
      _coat(
          fur: 0xFFFAF8F5,
          shade: 0xFFE7E1DA,
          far: 0xFFDAD3CB,
          cream: 0xFFFFFFFF,
          creamShade: 0xFFEFEAE4,
          outline: 0xFF8A7A6E,
          nose: 0xFFF2A0AE,
          iris: 0xFF5A3A2C),
      markColor: const Color(0xFFD9CFC4),
      fluffy: true),
  DogCoatStyle(
      'brownBunny',
      _coat(
          fur: 0xFFAA7B51,
          shade: 0xFF8B623D,
          far: 0xFF7D5735,
          cream: 0xFFF3E4CF,
          creamShade: 0xFFE2CDB0,
          outline: 0xFF4E3220,
          nose: 0xFFE89AA6,
          iris: 0xFF2A1A12),
      markColor: const Color(0xFF7A5232)),
  DogCoatStyle(
      'grayBunny',
      _coat(
          fur: 0xFF9E9C99,
          shade: 0xFF82807D,
          far: 0xFF767471,
          cream: 0xFFEEECE9,
          creamShade: 0xFFDAD7D3,
          outline: 0xFF45423F,
          nose: 0xFFE89AA6,
          iris: 0xFF2A1A12),
      markColor: const Color(0xFF6A6865)),
  DogCoatStyle(
      'blackBunny',
      _coat(
          fur: 0xFF3B373B,
          shade: 0xFF2B282B,
          far: 0xFF242124,
          cream: 0xFF4B464A,
          creamShade: 0xFF3B373B,
          outline: 0xFF121012,
          nose: 0xFF6A5258,
          iris: 0xFF4A2E22),
      markColor: const Color(0xFF242124)),
  DogCoatStyle(
      'creamBunny',
      _coat(
          fur: 0xFFEDD6B2,
          shade: 0xFFD8BD95,
          far: 0xFFCBB089,
          cream: 0xFFFFF6E8,
          creamShade: 0xFFF2E3CB,
          outline: 0xFF6E5236,
          nose: 0xFFEF9CA9,
          iris: 0xFF3A2418),
      markColor: const Color(0xFFC7A47A)),
  DogCoatStyle(
      'dutchBunny',
      _coat(
          fur: 0xFF4A3F3A,
          shade: 0xFF3A312D,
          far: 0xFF322a27,
          cream: 0xFFFFFFFF,
          creamShade: 0xFFEDE8E3,
          outline: 0xFF1C1715,
          nose: 0xFFE89AA6,
          iris: 0xFF2A1A12),
      markColor: const Color(0xFFFFFFFF),
      marking: DogMarking.dutch),
  // `GR-09`: what was missing was not more colours but the coats whose
  // *pattern* is the point. Agouti and chinchilla are the two rabbit coats
  // every child knows and neither was offered.
  DogCoatStyle(
      'agoutiBunny',
      _coat(
          fur: 0xFF9A8563,
          shade: 0xFF7A6749,
          far: 0xFF6A593F,
          cream: 0xFFEDE3CE,
          creamShade: 0xFFD8C9AC,
          outline: 0xFF453A28,
          nose: 0xFFE89AA6,
          iris: 0xFF3A2418),
      markColor: const Color(0xFF5C4C34)),
  DogCoatStyle(
      'chinchilla',
      _coat(
          fur: 0xFFBFC3C7,
          shade: 0xFF9BA0A6,
          far: 0xFF8A8F95,
          cream: 0xFFF0F2F4,
          creamShade: 0xFFDCE0E4,
          outline: 0xFF4A4F55,
          nose: 0xFFE89AA6,
          iris: 0xFF3A2418),
      markColor: const Color(0xFF767C83),
      fluffy: true),
];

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
    this.kind = PetKind.dog,
    this.fluffy = false,
  });

  /// Dog, cat or bunny: decides which painter draws this look.
  final PetKind kind;
  final DogCoat coat;
  final DogMarking marking;
  final Color markColor;
  final bool perkyEars;
  final DogOutfit outfit;
  final String coatId;

  /// Whether this coat is long enough to break the silhouette.
  ///
  /// Carried on the look rather than read from [coatId] at draw time, because
  /// the painter must not know the coat *names* - that is what keeps a new coat
  /// a palette entry instead of a change to the renderer.
  final bool fluffy;

  static const DogLook classic = DogLook(coat: DogCoat.caramel);

  DogLook withOutfit(DogOutfit outfit) => DogLook(
        coat: coat,
        marking: marking,
        markColor: markColor,
        perkyEars: perkyEars,
        outfit: outfit,
        coatId: coatId,
        kind: kind,
        fluffy: fluffy,
      );

  /// The coats offered for [kind].
  static List<DogCoatStyle> coatsFor(PetKind kind) => switch (kind) {
        PetKind.cat => catCoats,
        PetKind.bunny => bunnyCoats,
        PetKind.dog => coats,
      };

  /// The marks a [kind] can have (shown in the wardrobe).
  ///
  /// The four "where the white is" marks are offered to every species: they name
  /// anatomy all three share (feet, face, tail, underside), unlike `dutch` or
  /// `points`, which are breed patterns and belong to one animal.
  static List<DogMarking> marksFor(PetKind kind) => switch (kind) {
        PetKind.cat => const [
            DogMarking.none,
            DogMarking.stripes,
            DogMarking.points,
            DogMarking.patches,
            DogMarking.socks,
            DogMarking.mask,
            DogMarking.tailTip,
            DogMarking.belly,
          ],
        PetKind.bunny => const [
            DogMarking.none,
            DogMarking.dutch,
            DogMarking.blaze,
            DogMarking.socks,
            DogMarking.mask,
            DogMarking.tailTip,
            DogMarking.belly,
          ],
        PetKind.dog => const [
            DogMarking.none,
            DogMarking.eyePatch,
            DogMarking.backSpots,
            DogMarking.blaze,
            DogMarking.socks,
            DogMarking.mask,
            DogMarking.tailTip,
            DogMarking.belly,
          ],
      };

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
      // A golden retriever's coat genuinely breaks its outline; a short-coated
      // dog's does not. Only coats that *are* long-haired get the fringe.
      fluffy: true,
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

  static DogCoatStyle coatById(String id, [PetKind kind = PetKind.dog]) {
    final list = coatsFor(kind);
    return list.where((c) => c.id == id).firstOrNull ?? list.first;
  }

  /// The pet for [seed]. Seed 0 (or any non-positive value) is the classic
  /// look: Isar reads a field added after a pet was saved as the minimum
  /// 64-bit integer, not 0, and an old pet must keep the look it always had.
  static DogLook fromSeed(int seed,
      {DogOutfit outfit = const DogOutfit(), PetKind kind = PetKind.dog}) {
    if (kind != PetKind.dog) {
      final list = coatsFor(kind);
      final rng = math.Random(seed <= 0 ? 1 : seed);
      final style = seed <= 0 ? list.first : list[rng.nextInt(list.length)];
      return DogLook(
        coat: style.coat,
        marking: style.marking ?? DogMarking.none,
        markColor: style.markColor ?? style.coat.furShade,
        // A rabbit's ears stand up or flop (lop); cats always have pointy ears.
        perkyEars: kind == PetKind.cat || seed <= 0 || rng.nextDouble() < 0.6,
        outfit: outfit,
        coatId: style.id,
        kind: kind,
        fluffy: style.fluffy,
      );
    }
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
      fluffy: style.fluffy,
    );
  }

  /// A look with the coat swapped (chosen in the wardrobe), the rest kept.
  static DogLook build({
    required String coatId,
    required DogMarking marking,
    required bool perkyEars,
    DogOutfit outfit = const DogOutfit(),
    PetKind kind = PetKind.dog,
  }) {
    final style = coatById(coatId, kind);
    return DogLook(
      coat: style.coat,
      marking: marking,
      markColor: style.markColor ?? style.coat.furShade,
      perkyEars: kind == PetKind.cat ? true : perkyEars,
      outfit: outfit,
      coatId: style.id,
      kind: kind,
      fluffy: style.fluffy,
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
    PetKind kind = PetKind.dog,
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
            kind: kind,
          );
        }
      } catch (_) {}
    }
    return fromSeed(seed, outfit: outfit, kind: kind);
  }
}
