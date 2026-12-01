import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// One care action shown in the bottom bar.
class CareAction {
  const CareAction(this.id, this.icon, this.color);

  final String id;
  final IconData icon;
  final Color color;
}

/// The six things a person can do for the animal, in the order they are drawn.
///
/// Order is not cosmetic: food and water are first because they are the two a
/// new owner reaches for, and both are draggable onto the pet as well as
/// tappable.
const kCareActions = <CareAction>[
  CareAction('feed', Icons.restaurant_rounded, Color(0xFFFFB25B)),
  CareAction('drink', Icons.water_drop_rounded, Color(0xFF6EC6FF)),
  CareAction('play', Icons.sports_baseball_rounded, Color(0xFF9BE15D)),
  CareAction('pet', Icons.favorite_rounded, Color(0xFFFF7EB3)),
  CareAction('clean', Icons.bubble_chart_rounded, Color(0xFFB39DFF)),
  CareAction('sleep', Icons.bedtime_rounded, Color(0xFF8C9EFF)),
];

/// The same bar, for an adult.
///
/// Feeding and watering stay, because they are the animal's actual needs and
/// hiding them behind a menu would be a worse app, not a more grown-up one.
/// What changes is the rest of the row: three of the six slots go to the things
/// an adult opens this app to do — read a file, write the diary page, sit down
/// to focus — instead of to play, pet and wash.
///
/// The ids are handled by the same `_perform` switch on the home screen, so a
/// button here is a destination, not a second implementation of one.
const kAdultActions = <CareAction>[
  CareAction('feed', Icons.restaurant_rounded, Color(0xFFFFB25B)),
  CareAction('drink', Icons.water_drop_rounded, Color(0xFF6EC6FF)),
  CareAction('documents', Icons.menu_book_rounded, Color(0xFF8AB4F8)),
  CareAction('diary', Icons.auto_stories_rounded, Color(0xFFFFC94A)),
  CareAction('focus', Icons.timer_outlined, Color(0xFF9BE15D)),
  CareAction('sleep', Icons.bedtime_rounded, Color(0xFF8C9EFF)),
];

/// The row of care buttons under the pet.
///
/// Moved out of the 2,600-line home screen: it draws icons and calls back with
/// an id. It knows nothing about the pet, the engine or the database, which is
/// exactly why it is testable on its own.
class CareBar extends StatelessWidget {
  const CareBar({
    super.key,
    required this.onAction,
    required this.l10n,
    this.actions = kCareActions,
  });

  final ValueChanged<String> onAction;
  final AppLocalizations l10n;
  final List<CareAction> actions;

  String _label(String id) => switch (id) {
        'feed' => l10n.feed,
        'drink' => l10n.drink,
        'play' => l10n.play,
        'pet' => l10n.pet,
        'clean' => l10n.clean,
        'documents' => l10n.documents,
        'diary' => l10n.careDiary,
        'focus' => l10n.careFocus,
        _ => l10n.sleep,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        border: const Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final action in actions)
            CareActionButton(
              action: action,
              label: _label(action.id),
              onTap: () => onAction(action.id),
            ),
        ],
      ),
    );
  }
}

class CareActionButton extends StatelessWidget {
  const CareActionButton({
    super.key,
    required this.action,
    required this.label,
    required this.onTap,
  });

  final CareAction action;
  final String label;
  final VoidCallback onTap;

  Widget _bubble({double scale = 1}) => Container(
        width: 46 * scale,
        height: 46 * scale,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: action.color.withValues(alpha: 0.22),
          border: Border.all(color: action.color.withValues(alpha: 0.6)),
        ),
        child: Icon(action.icon, color: action.color, size: 24 * scale),
      );

  @override
  Widget build(BuildContext context) {
    // Food and water can be dragged onto the pet as well as tapped.
    final draggable = action.id == 'feed' || action.id == 'drink';
    final button = Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 30,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bubble(),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
    if (!draggable) return button;
    return Draggable<String>(
      data: action.id,
      feedback: Material(color: Colors.transparent, child: _bubble(scale: 1.3)),
      childWhenDragging: Opacity(opacity: 0.4, child: button),
      child: button,
    );
  }
}
