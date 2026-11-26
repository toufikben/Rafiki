import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'play_clock.dart';

/// The ring around the pet that shows how much time is left.
///
/// `AUTISM.md` `AT-06`. Drawn as a ring rather than a number because the child
/// this is for may not read numbers reliably, and a ring is a proportion — it
/// can be understood without counting. The remaining minutes are still written
/// inside it, because a parent looking over a shoulder wants the exact figure
/// and hiding it would be precious rather than helpful.
///
/// **Not a progress bar that fills.** It empties. A bar that fills reads as an
/// achievement being accumulated, and this is time being spent; the direction
/// is the whole message.
class PlayClockRing extends StatelessWidget {
  const PlayClockRing({
    super.key,
    required this.clock,
    this.size = 52,
  });

  final PlayClock clock;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (!clock.hasLimit) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    // Amber through the middle, red at the end. Not a gradient for its own
    // sake: the colour change is the part a child notices without reading
    // anything, and it is the only warning that works when the child is not
    // looking at the number.
    final color = clock.minutesLeft <= 1
        ? const Color(0xFFFF6B6B)
        : clock.minutesLeft <= 5
            ? const Color(0xFFFFC46B)
            : scheme.primary;

    return Semantics(
      label: l10n.playTimeLeft(clock.minutesLeft),
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                // The value is what is *left*, so the ring empties as the day
                // is spent.
                value: clock.fractionLeft,
                strokeWidth: 4,
                backgroundColor: scheme.onSurface.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            Text(
              '${clock.minutesLeft}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two warnings before the wall, said by the pet rather than by a dialog.
///
/// `AUTISM.md` `AT-07`, and the reason it is a banner and not a modal: a modal
/// blocks the thing the child is doing and demands an acknowledgement, which is
/// exactly the interruption that starts the incident the warning exists to
/// prevent. This says what is about to happen and then gets out of the way.
class PlayWarningBanner extends StatelessWidget {
  const PlayWarningBanner({super.key, required this.warning});

  final PlayWarning warning;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final text = switch (warning) {
      PlayWarning.fiveMinutes => l10n.playWarningFive,
      PlayWarning.oneMinute => l10n.playWarningOne,
    };

    return IgnorePointer(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.onSurface.withValues(alpha: 0.12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bedtime_outlined, size: 18),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
