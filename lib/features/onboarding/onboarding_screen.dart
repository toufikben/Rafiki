import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/pet_species.dart';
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

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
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
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: PetSpecies.all
                    .map((s) => _speciesOption(l10n, s))
                    .toList(),
              ),
              const SizedBox(height: 32),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'm', label: Text(l10n.genderMale), icon: const Icon(Icons.male)),
                  ButtonSegment(value: 'f', label: Text(l10n.genderFemale), icon: const Icon(Icons.female)),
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
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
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
    await ref
        .read(petProvider.notifier)
        .createPet(name, _selectedSpecies, gender: _gender);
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
        onTap: () => setState(() => _selectedSpecies = species),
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
