import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../services/ad_service.dart';

/// A floating "+5 XP" label.
///
/// Kept out of the 2,600-line home screen: it has no access to the pet, the
/// behaviour engine or the database, and nothing in it needs to know what the
/// animal is doing. The screen owns the list of toasts; this file only draws
/// one and calls [onDone] when its animation ends.
class Toast {
  Toast({required this.text, required this.at, required this.key});

  final String text;
  final Offset at;
  final Key key;
}

class FloatingToast extends StatefulWidget {
  const FloatingToast({super.key, required this.toast, required this.onDone});

  final Toast toast;
  final VoidCallback onDone;

  @override
  State<FloatingToast> createState() => _FloatingToastState();
}

class _FloatingToastState extends State<FloatingToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )
    ..forward()
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeOut.transform(_c.value);
        return Positioned(
          left: widget.toast.at.dx - 40,
          top: widget.toast.at.dy - 20 - t * 50,
          width: 80,
          child: IgnorePointer(
            child: Opacity(
              opacity: (1 - _c.value).clamp(0.0, 1.0),
              child: Text(
                widget.toast.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFFFD45E),
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black54)],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A small golden bone: appears only when a treat can actually be given.
class GoldenTreatButton extends StatelessWidget {
  const GoldenTreatButton({
    super.key,
    required this.premiumAvailable,
    required this.onTap,
  });

  final bool premiumAvailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdService.rewardReady,
      builder: (context, adReady, _) {
        if (!premiumAvailable && !adReady) return const SizedBox.shrink();
        return Semantics(
          button: true,
          label: AppLocalizations.of(context)!.rewardTreat,
          child: Material(
            color: const Color(0x33FFC94A),
            shape: const CircleBorder(
              side: BorderSide(color: Color(0xAAFFC94A)),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.auto_awesome, color: Color(0xFFFFC94A)),
              ),
            ),
          ),
        );
      },
    );
  }
}
