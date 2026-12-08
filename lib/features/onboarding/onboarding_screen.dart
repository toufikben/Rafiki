import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/pet_species.dart';
import '../../core/models/behavior_type.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_stage.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../settings/legal_information_screen.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _nameController = TextEditingController();
  String _selectedSpecies = PetSpecies.dog;
  String _gender = 'm';
  bool _starting = false;

  /// The puppy on offer: one of a kind; "another puppy" shows a new one.
  final math.Random _rng = math.Random();
  late int _lookSeed = 1 + _rng.nextInt(1 << 30);
  DogBrain _preview = DogBrain(seed: 31);
  final ValueNotifier<Rect> _hit = ValueNotifier<Rect>(Rect.zero);

  @override
  void dispose() {
    _nameController.dispose();
    _hit.dispose();
    super.dispose();
  }

  void _anotherPuppy() {
    setState(() => _lookSeed = 1 + _rng.nextInt(1 << 30));
    _preview.perform(DogAction.wiggle);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.chooseCompanion,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 32),
              // A Row of species options is wider than a 360dp phone once the
              // font is at 2x (measured 368dp of overflow on the whole column,
              // with this row as its widest child). Wrap keeps one line while
              // it fits and drops the rest below instead of clipping.
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children:
                    PetSpecies.all.map((s) => _speciesOption(l10n, s)).toList(),
              ),
              ...[
                const SizedBox(height: 16),
                SizedBox(
                  height: 170,
                  child: DogStage(
                    brain: _preview,
                    look: DogLook.fromSeed(_lookSeed,
                        kind: PetKind.of(_selectedSpecies)),
                    world: () => const Offset(0.5, 0),
                    velocity: () => Offset.zero,
                    behavior: () => BehaviorType.idle,
                    hitRegion: _hit,
                    scale: 0.5,
                    onTapPet: () => _preview.react('pet'),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.casino_rounded),
                  label: Text(l10n.anotherPuppy),
                  onPressed: _anotherPuppy,
                ),
              ],
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                      value: 'm',
                      label: Text(l10n.genderMale),
                      icon: const Icon(Icons.male)),
                  ButtonSegment(
                      value: 'f',
                      label: Text(l10n.genderFemale),
                      icon: const Icon(Icons.female)),
                ],
                selected: {_gender},
                onSelectionChanged: (v) => setState(() => _gender = v.first),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                maxLength: 20,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _onStart(),
                decoration: InputDecoration(
                  labelText: l10n.petName,
                  hintText: l10n.giveName,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _starting ? null : _onStart,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  child: Text(l10n.start),
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LegalInformationScreen(),
                  ),
                ),
                child: Text(
                  l10n.onboardingPrivacyNote,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onStart() async {
    if (_starting) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.nameRequired)),
      );
      return;
    }
    setState(() => _starting = true);
    await ref.read(petProvider.notifier).createPet(name, _selectedSpecies,
        gender: _gender, lookSeed: _lookSeed);
    if (mounted) setState(() => _starting = false);
  }

  String _speciesName(AppLocalizations l10n, String species) =>
      switch (species) {
        PetSpecies.cat => l10n.speciesCat,
        PetSpecies.dog => l10n.speciesDog,
        PetSpecies.bunny => l10n.speciesBunny,
        _ => species,
      };

  Widget _speciesOption(AppLocalizations l10n, String species) {
    final selected = _selectedSpecies == species;
    final name = _speciesName(l10n, species);
    return Semantics(
      button: true,
      selected: selected,
      label: l10n.chooseSpecies(name),
      child: GestureDetector(
        onTap: () => setState(() {
          _selectedSpecies = species;
          // A new body for the preview: each species has its own.
          _preview = DogBrain(seed: 31, kind: PetKind.of(species));
        }),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFFFFB870).withValues(alpha: 0.3)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? const Color(0xFFFFB870) : Colors.white24,
              width: 2,
            ),
          ),
          child: Text(
            PetSpecies.emoji(species),
            style: const TextStyle(fontSize: 40),
          ),
        ),
      ),
    );
  }
}
