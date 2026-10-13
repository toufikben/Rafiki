import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/behavior_type.dart';
import '../../core/models/pet_state.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/pet_bed.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../services/purchase_service.dart';
import '../home/home_screen.dart' show stageName;
import '../premium/premium_screen.dart';

/// A bed drawn small and alive for the wardrobe; premium ones twinkle.
class _BedPreview extends StatefulWidget {
  const _BedPreview({required this.bed});
  final DogBed bed;

  @override
  State<_BedPreview> createState() => _BedPreviewState();
}

class _BedPreviewState extends State<_BedPreview> with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void initState() {
    super.initState();
    if (BedPainter.isPremium(widget.bed)) _clock.repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(92, 52),
        painter: _BedPreviewPainter(widget.bed, _clock),
      );
}

class _BedPreviewPainter extends CustomPainter {
  _BedPreviewPainter(this.bed, this.clock) : super(repaint: clock);
  final DogBed bed;
  final AnimationController clock;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height * 0.62);
    const scale = 0.38;
    canvas.scale(scale);
    final time = clock.value * 60;
    BedPainter.paint(canvas, bed, halfWidth: 100, time: time);
    BedPainter.paint(canvas, bed, halfWidth: 100, time: time, front: true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BedPreviewPainter old) => old.bed != bed;
}

/// What it takes to wear an item: grow up, play together, or AnimAi+.
class Unlock {
  const Unlock({this.stage = 0, this.interactions = 0, this.premium = false});
  final int stage;
  final int interactions;
  final bool premium;

  static const free = Unlock();

  bool isOpen(PetState pet, {required bool premiumUser}) =>
      (!premium || premiumUser || pet.isPremium) &&
      pet.evolutionStage >= stage &&
      pet.totalInteractions >= interactions;
}

class WardrobeItems {
  WardrobeItems._();

  static const Map<DogHat, Unlock> hats = {
    DogHat.none: Unlock.free,
    DogHat.party: Unlock.free,
    DogHat.flower: Unlock(interactions: 25),
    DogHat.cap: Unlock(stage: 1),
    DogHat.beanie: Unlock(interactions: 120),
    DogHat.crown: Unlock(premium: true),
  };

  static const Map<DogNeckwear, Unlock> neck = {
    DogNeckwear.none: Unlock.free,
    DogNeckwear.bandana: Unlock.free,
    DogNeckwear.bowtie: Unlock(interactions: 50),
    DogNeckwear.scarf: Unlock(stage: 2),
  };

  static const Map<DogGlasses, Unlock> glasses = {
    DogGlasses.none: Unlock.free,
    DogGlasses.round: Unlock(stage: 1),
    DogGlasses.sunglasses: Unlock(premium: true),
  };

  /// Collar colours: the first three free, then earned, gold for AnimAi+.
  /// Beds: two to start, two earned, four with AnimAi+.
  static const Map<DogBed, Unlock> beds = {
    DogBed.none: Unlock.free,
    DogBed.cushion: Unlock.free,
    DogBed.plaid: Unlock.free,
    DogBed.heart: Unlock(interactions: 60),
    DogBed.donut: Unlock(stage: 1),
    DogBed.cloud: Unlock(premium: true),
    DogBed.royal: Unlock(premium: true),
    DogBed.nightSky: Unlock(premium: true),
    DogBed.strawberry: Unlock(premium: true),
  };

  static const List<Unlock> collars = [
    Unlock.free,
    Unlock.free,
    Unlock.free,
    Unlock(interactions: 40),
    Unlock(interactions: 80),
    Unlock(premium: true),
  ];
}

/// Dress the dog up and choose how it looks.
class WardrobeScreen extends ConsumerStatefulWidget {
  const WardrobeScreen({super.key});

  @override
  ConsumerState<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends ConsumerState<WardrobeScreen> {
  late final DogBrain _brain = DogBrain(
    seed: 21,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  );
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);

  // --- Try before you buy -------------------------------------------------
  //
  // Tapping an AnimAi+ item does not just say "locked": the pet puts it on
  // (or naps on the bed) right there, and a moment later a small sheet
  // offers AnimAi+. Nothing is saved unless the user buys.

  /// The look being tried on, shown instead of the pet's own.
  DogLook? _tryLook;
  bool _previewing = false;
  Timer? _tryTimer;

  @override
  void dispose() {
    _tryTimer?.cancel();
    _hit.dispose();
    super.dispose();
  }

  void _preview(DogOutfit outfit) {
    final pet = ref.read(petProvider);
    if (pet == null) return;
    setState(() => _tryLook = pet.look.withOutfit(outfit));
  }

  void _tryOn(VoidCallback apply, String label) {
    _previewing = true;
    apply();
    _previewing = false;
    _tryTimer?.cancel();
    _tryTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) unawaited(_offerPremium(apply, label));
    });
  }

  Future<void> _offerPremium(VoidCallback apply, String label) async {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final go = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFC94A), size: 40),
              const SizedBox(height: 8),
              Text(
                l10n.premiumTryOnTitle(pet.name, label),
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(l10n.premiumTryOnBody, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.auto_awesome),
                label: Text(l10n.premiumSeePlans),
              ),
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.notNow)),
            ],
          ),
        ),
      ),
    );
    if (go == true && mounted) await openPremium(context, ref, reason: label);
    if (!mounted) return;
    setState(() => _tryLook = null);
    // Bought it: put it on for real.
    if (PurchaseService.isPremium) apply();
  }

  void _setOutfit(DogOutfit outfit) {
    HapticFeedback.selectionClick();
    _brain.perform(DogAction.wiggle);
    if (_previewing) {
      _preview(outfit);
      return;
    }
    ref.read(petProvider.notifier).setLook(outfitJson: outfit.toJson());
  }

  /// Choosing a bed: the pet tries it out with a short nap.
  void _setBed(DogOutfit outfit, DogBed bed) {
    HapticFeedback.selectionClick();
    if (bed != DogBed.none) _brain.settle(DogPosture.sleep, seconds: 4);
    if (_previewing) {
      _preview(outfit.copyWith(bed: bed));
      return;
    }
    ref.read(petProvider.notifier).setLook(outfitJson: outfit.copyWith(bed: bed).toJson());
  }

  String _bedName(AppLocalizations l10n, DogBed bed) => switch (bed) {
        DogBed.none => l10n.wardrobeNone,
        DogBed.cushion => l10n.bedCushion,
        DogBed.plaid => l10n.bedPlaid,
        DogBed.heart => l10n.bedHeart,
        DogBed.donut => l10n.bedDonut,
        DogBed.cloud => l10n.bedCloud,
        DogBed.royal => l10n.bedRoyal,
        DogBed.nightSky => l10n.bedNightSky,
        DogBed.strawberry => l10n.bedStrawberry,
      };

  /// A bed card: a live picture of the bed, its name, and a lock or a gold
  /// AnimAi+ ribbon. Premium beds sparkle even in the shop window.
  Widget _bedCard(AppLocalizations l10n, PetState pet, DogOutfit outfit, DogBed bed) {
    final unlock = WardrobeItems.beds[bed]!;
    final open = unlock.isOpen(pet, premiumUser: PurchaseService.isPremium);
    final selected = outfit.bed == bed;
    final premium = unlock.premium;
    const gold = Color(0xFFFFC94A);
    return GestureDetector(
      onTap: open
          ? () => _setBed(outfit, bed)
          : premium
              ? () => _tryOn(() => _setBed(outfit, bed), _bedName(l10n, bed))
              : () => ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(_lockText(l10n, unlock)))),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 104,
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected ? const Color(0x33FFC94A) : const Color(0x14FFFFFF),
          border: Border.all(
            color: selected ? gold : (premium ? const Color(0x99FFC94A) : const Color(0x22FFFFFF)),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 52,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: open ? 1 : 0.55,
                    child: bed == DogBed.none
                        ? const Icon(Icons.block_rounded, color: Colors.white38)
                        : _BedPreview(bed: bed),
                  ),
                  if (!open)
                    const Positioned(
                      right: 0,
                      top: 0,
                      child: Icon(Icons.lock_rounded, size: 16, color: Colors.white70),
                    ),
                  if (premium)
                    Positioned(
                      left: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(color: gold, borderRadius: BorderRadius.circular(6)),
                        child: const Text('✨ +', style: TextStyle(fontSize: 10, color: Colors.black, fontWeight: FontWeight.w800)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _bedName(l10n, bed),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
            ),
            if (!open)
              Text(
                _lockText(l10n, unlock),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 9.5, color: Colors.white54),
              ),
          ],
        ),
      ),
    );
  }

  void _setLook(DogLook look) {
    HapticFeedback.selectionClick();
    ref.read(petProvider.notifier).setLook(lookJson: look.toJson());
    _brain.perform(DogAction.shake);
  }

  String _lockText(AppLocalizations l10n, Unlock u) {
    if (u.premium) return l10n.unlockPremium;
    if (u.stage > 0) return l10n.unlockStage(stageName(l10n, u.stage));
    return l10n.unlockInteractions(u.interactions);
  }

  Widget _chip({
    required String label,
    required bool selected,
    required Unlock unlock,
    required PetState pet,
    required VoidCallback onTap,
    Widget? avatar,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final open = unlock.isOpen(pet, premiumUser: PurchaseService.isPremium);
    return Tooltip(
      message: open ? label : _lockText(l10n, unlock),
      child: ChoiceChip(
        avatar: open ? avatar : const Icon(Icons.lock_rounded, size: 16),
        label: Text(open ? label : '$label · ${_lockText(l10n, unlock)}'),
        selected: selected,
        onSelected: open
            ? (_) => onTap()
            : unlock.premium
                ? (_) => _tryOn(onTap, label)
                : (_) => ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(_lockText(l10n, unlock)))),
      ),
    );
  }

  String _traitName(AppLocalizations l10n, String id) => switch (id) {
        'playful' => l10n.traitPlayful,
        'shy' => l10n.traitShy,
        'lazy' => l10n.traitLazy,
        'curious' => l10n.traitCurious,
        _ => l10n.traitCheeky,
      };

  String _coatName(AppLocalizations l10n, String id) => switch (id) {
        'chocolate' => l10n.coatChocolate,
        'snow' || 'snowBunny' || 'white' => l10n.coatSnow,
        'midnight' || 'black' || 'blackBunny' => l10n.coatMidnight,
        'golden' || 'creamBunny' => l10n.coatGolden,
        'ash' || 'grayBunny' => l10n.coatAsh,
        'orangeTabby' => l10n.coatOrangeTabby,
        'grayTabby' => l10n.coatGrayTabby,
        'calico' => l10n.coatCalico,
        'siamese' => l10n.coatSiamese,
        'brownBunny' => l10n.coatChocolate,
        'dutchBunny' => l10n.coatDutch,
        _ => l10n.coatCaramel,
      };

  String _markName(AppLocalizations l10n, DogMarking m) => switch (m) {
        DogMarking.eyePatch => l10n.markEyePatch,
        DogMarking.backSpots => l10n.markSpots,
        DogMarking.blaze => l10n.markBlaze,
        DogMarking.stripes => l10n.markStripes,
        DogMarking.points => l10n.markPoints,
        DogMarking.patches => l10n.markPatches,
        DogMarking.dutch => l10n.coatDutch,
        DogMarking.none => l10n.wardrobeNone,
      };

  String _hatName(AppLocalizations l10n, DogHat h) => switch (h) {
        DogHat.party => l10n.hatParty,
        DogHat.crown => l10n.hatCrown,
        DogHat.beanie => l10n.hatBeanie,
        DogHat.cap => l10n.hatCap,
        DogHat.flower => l10n.hatFlower,
        DogHat.none => l10n.wardrobeNone,
      };

  String _neckName(AppLocalizations l10n, DogNeckwear n) => switch (n) {
        DogNeckwear.bandana => l10n.neckBandana,
        DogNeckwear.bowtie => l10n.neckBowtie,
        DogNeckwear.scarf => l10n.neckScarf,
        DogNeckwear.none => l10n.wardrobeNone,
      };

  String _glassesName(AppLocalizations l10n, DogGlasses g) => switch (g) {
        DogGlasses.round => l10n.glassesRound,
        DogGlasses.sunglasses => l10n.glassesSun,
        DogGlasses.none => l10n.wardrobeNone,
      };

  Widget _section(String title, List<Widget> chips) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: chips),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    if (pet == null) return const SizedBox.shrink();
    final look = pet.look;
    final outfit = look.outfit;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.wardrobeTitle(pet.name))),
      body: ListView(
        padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          SizedBox(
            height: 220,
            child: DogStage(
              brain: _brain,
              look: _tryLook ?? look,
              world: () => const Offset(0.5, 0),
              velocity: () => Offset.zero,
              behavior: () => BehaviorType.idle,
              hitRegion: _hit,
              scale: 0.6,
              onTapPet: () => _brain.react('pet'),
            ),
          ),
          if (pet.personality.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                l10n.personalityLine(pet.name, _traitName(l10n, pet.personality)),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFFC94A), fontWeight: FontWeight.w600),
              ),
            ),
          _section(l10n.wardrobeCoat, [
            for (final c in DogLook.coatsFor(look.kind))
              _chip(
                label: _coatName(l10n, c.id),
                selected: look.coatId == c.id,
                unlock: Unlock.free,
                pet: pet,
                avatar: CircleAvatar(backgroundColor: c.coat.fur, radius: 9),
                onTap: () => _setLook(DogLook.build(
                  coatId: c.id,
                  // A tabby comes with its stripes, a siamese with its points.
                  marking: c.marking ?? look.marking,
                  perkyEars: look.perkyEars,
                  kind: look.kind,
                )),
              ),
          ]),
          _section(l10n.wardrobeMarks, [
            for (final m in DogLook.marksFor(look.kind))
              _chip(
                label: _markName(l10n, m),
                selected: look.marking == m,
                unlock: Unlock.free,
                pet: pet,
                onTap: () => _setLook(DogLook.build(
                  coatId: look.coatId,
                  marking: m,
                  perkyEars: look.perkyEars,
                  kind: look.kind,
                )),
              ),
          ]),
          // Cats always have pointy ears; rabbits stand them up or lop them.
          if (look.kind != PetKind.cat)
            _section(l10n.wardrobeEars, [
              for (final perky in const [false, true])
                _chip(
                  label: look.kind == PetKind.bunny
                      ? (perky ? l10n.earsUpright : l10n.earsLop)
                      : (perky ? l10n.earsPerky : l10n.earsFloppy),
                  selected: look.perkyEars == perky,
                  unlock: Unlock.free,
                  pet: pet,
                  onTap: () => _setLook(DogLook.build(
                    coatId: look.coatId,
                    marking: look.marking,
                    perkyEars: perky,
                    kind: look.kind,
                  )),
                ),
            ]),
          _section(l10n.wardrobeHats, [
            for (final e in WardrobeItems.hats.entries)
              _chip(
                label: _hatName(l10n, e.key),
                selected: outfit.hat == e.key,
                unlock: e.value,
                pet: pet,
                onTap: () => _setOutfit(outfit.copyWith(hat: e.key)),
              ),
          ]),
          _section(l10n.wardrobeNeck, [
            for (final e in WardrobeItems.neck.entries)
              _chip(
                label: _neckName(l10n, e.key),
                selected: outfit.neck == e.key,
                unlock: e.value,
                pet: pet,
                onTap: () => _setOutfit(outfit.copyWith(neck: e.key)),
              ),
          ]),
          _section(l10n.wardrobeGlasses, [
            for (final e in WardrobeItems.glasses.entries)
              _chip(
                label: _glassesName(l10n, e.key),
                selected: outfit.glasses == e.key,
                unlock: e.value,
                pet: pet,
                onTap: () => _setOutfit(outfit.copyWith(glasses: e.key)),
              ),
          ]),
          _section(l10n.wardrobeBed, [
            for (final bed in DogBed.values) _bedCard(l10n, pet, outfit, bed),
          ]),
          _section(l10n.wardrobeCollar, [
            for (var i = 0; i < DogOutfit.collarColors.length; i++)
              _chip(
                label: '${i + 1}',
                selected: outfit.collar == i,
                unlock: WardrobeItems.collars[i],
                pet: pet,
                avatar: CircleAvatar(backgroundColor: DogOutfit.collarColors[i], radius: 9),
                onTap: () => _setOutfit(outfit.copyWith(collar: i)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              l10n.wardrobeHint(pet.totalInteractions),
              style: const TextStyle(color: Colors.white60),
            ),
          ),
        ],
      ),
    );
  }
}

