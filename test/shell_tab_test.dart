import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/providers/shell_tab.dart';

/// A stand-in for the home screen: it counts how many times it was told the
/// tab it lives on is no longer the one on screen.
class _ClockWatcher extends ConsumerStatefulWidget {
  const _ClockWatcher();

  @override
  ConsumerState<_ClockWatcher> createState() => _ClockWatcherState();
}

class _ClockWatcherState extends ConsumerState<_ClockWatcher> {
  bool running = true;
  int pauses = 0;
  int resumes = 0;

  @override
  void initState() {
    super.initState();
    ref.listenManual<int>(shellTabProvider, (previous, next) {
      final here = next == 0;
      if (!here && running) {
        running = false;
        pauses++;
        setState(() {});
      } else if (here && !running) {
        running = true;
        resumes++;
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Text(running ? 'walking' : 'still');
  }
}

void main() {
  testWidgets('leaving the pet tab stops its clock, returning restarts it',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: _ClockWatcher())),
      ),
    );
    expect(find.text('walking'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(_ClockWatcher)),
    );

    container.read(shellTabProvider.notifier).state = 1;
    await tester.pump();
    expect(find.text('still'), findsOneWidget,
        reason: 'the animal kept walking while the person was in the chat');

    container.read(shellTabProvider.notifier).state = 0;
    await tester.pump();
    expect(find.text('walking'), findsOneWidget,
        reason: 'coming back to the pet left it frozen');
  });
}
