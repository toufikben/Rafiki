import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/features/home/pet_status_hud.dart';
import 'package:rafiq/l10n/app_localizations.dart';

PetState _pet() => PetState()
  ..name = 'Rafi'
  ..species = 'dog'
  ..birthDate = DateTime(2026, 1, 1)
  ..lastInteraction = DateTime(2026, 1, 1)
  ..lastFed = DateTime(2026, 1, 1)
  ..lastPlayed = DateTime(2026, 1, 1)
  ..lastUpdated = DateTime(2026, 1, 1)
  ..mood = 'happy';

Widget _harness(Widget child, Locale locale) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en'), Locale('ar')],
    locale: locale,
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('the motion chip names what the pet is doing', (tester) async {
    await tester.pumpWidget(
      _harness(
        const PetStatusHudTestTarget(behavior: BehaviorType.walking),
        const Locale('en'),
      ),
    );
    final l10n =
        AppLocalizations.of(tester.element(find.byType(PetStatusHud)))!;
    expect(find.text(l10n.hudMotion(l10n.behaviorWalking)), findsOneWidget);
  });

  testWidgets('the HUD is fully Arabic when the app speaks Arabic',
      (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('ar'));
    await tester.pumpWidget(
      _harness(
        const PetStatusHudTestTarget(behavior: BehaviorType.followingCursor),
        const Locale('ar'),
      ),
    );
    expect(
      find.text(l10n.hudMotion(l10n.behaviorFollowingCursor)),
      findsOneWidget,
    );
    // A leftover English clip name or renderer label would show up here,
    // because every string the HUD owns is now in the ARB files.
    expect(find.textContaining(RegExp('[A-Za-z]')), findsNothing);
  });

  testWidgets('the HUD carries a feeling and a motion, and nothing else',
      (tester) async {
    await tester.pumpWidget(
      _harness(
        const PetStatusHudTestTarget(behavior: BehaviorType.sleeping),
        const Locale('en'),
      ),
    );
    // The 3D status chip went away with the 3D renderer, so exactly two
    // chips remain: the mood and the motion.
    expect(find.byType(Icon), findsNWidgets(2));
  });
}

/// Pumps the HUD with a live pet, so a test never has to rebuild the whole
/// simulation just to read one label.
class PetStatusHudTestTarget extends StatelessWidget {
  const PetStatusHudTestTarget({super.key, required this.behavior});

  final BehaviorType behavior;

  @override
  Widget build(BuildContext context) {
    return PetStatusHud(pet: _pet(), behavior: behavior);
  }
}
