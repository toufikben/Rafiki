import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq/core/utils/background_pause.dart';

/// A stand-in for a pet screen: one clock that paints and one clock that works,
/// which is exactly the pair the home screen leaves running while the phone is
/// in a pocket. The harness is deliberately the simplest thing that has both.
class _Harness extends StatefulWidget {
  const _Harness({required this.beat});

  final void Function() beat;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness>
    with SingleTickerProviderStateMixin, PauseInBackground {
  late final AnimationController clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();

  Timer? work;
  int beats = 0;
  int pauses = 0;
  int resumes = 0;

  @override
  void initState() {
    super.initState();
    _startWork();
  }

  void _startWork() {
    work?.cancel();
    work = Timer.periodic(const Duration(milliseconds: 10), (_) {
      beats++;
      widget.beat();
    });
  }

  @override
  void pauseWork() {
    pauses++;
    clock.stop();
    work?.cancel();
    work = null;
  }

  @override
  void resumeWork() {
    resumes++;
    clock.repeat();
    _startWork();
  }

  @override
  void dispose() {
    work?.cancel();
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 10, height: 10);
}

void main() {
  late int beats;

  void beat() => beats++;

  setUp(() => beats = 0);

  Future<_HarnessState> pump(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: _Harness(beat: beat)));
    return tester.state<_HarnessState>(find.byType(_Harness));
  }

  group('a pet screen that is not on screen', () {
    testWidgets('stops its clocks when the phone puts it away', (tester) async {
      final harness = await pump(tester);
      await tester.pump(const Duration(milliseconds: 50));
      expect(harness.clock.isAnimating, isTrue);
      expect(beats, greaterThan(0), reason: 'the work clock was running');

      final beatsWhenLocked = beats;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 1));

      expect(harness.clock.isAnimating, isFalse,
          reason: 'the frame clock kept repeating behind a black screen');
      expect(beats, beatsWhenLocked,
          reason: 'the work clock kept firing ten times a second for nobody');
      expect(harness.pauses, 1);
    });

    testWidgets('starts them again when the phone comes back', (tester) async {
      final harness = await pump(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      expect(harness.clock.isAnimating, isTrue);
      expect(harness.resumes, 1);
      await tester.pump(const Duration(milliseconds: 50));
      expect(beats, greaterThan(0),
          reason: 'the pet went silent and stayed silent after coming back');
    });

    testWidgets('a hidden app is put away too', (tester) async {
      final harness = await pump(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump(const Duration(seconds: 1));

      expect(harness.pauses, 1,
          reason: 'hidden is the state Android reports before paused, and a '
              'clock that survives it has already burned the first second');
      expect(harness.clock.isAnimating, isFalse);
    });

    testWidgets('a screen that is gone is not told anything', (tester) async {
      final harness = await pump(tester);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);

      expect(harness.pauses, 0,
          reason: 'the observer outlived the screen it points at, so the next '
              'lifecycle change talks to a disposed state');
    });

    testWidgets('a screen still visible behind a dialog keeps breathing',
        (tester) async {
      final harness = await pump(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(milliseconds: 50));

      expect(harness.pauses, 0,
          reason: 'inactive means partially covered, not gone: the user can '
              'still see the pet, so the pet keeps moving');
      expect(harness.clock.isAnimating, isTrue);
      expect(beats, greaterThan(0));
    });
  });
}
