import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The line the pet is saying right now, and the promise that it stops on its
/// own.
///
/// A companion that talks has to also stop talking: the bubble is transient by
/// design, so nobody has to dismiss it.
class SpeechBubble extends ValueNotifier<String?> {
  SpeechBubble() : super(null);

  Timer? _timer;

  /// Shows [text] for [seconds], replacing whatever was being said.
  void say(String text, {double seconds = 4}) {
    final line = text.trim();
    if (line.isEmpty) return;
    _timer?.cancel();
    value = line;
    _timer = Timer(
      Duration(milliseconds: (seconds * 1000).round()),
      clear,
    );
  }

  void clear() {
    _timer?.cancel();
    _timer = null;
    value = null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// Draws [PetSpeechBubble] over [target] — the pet's current hit box — inside a
/// viewport of [viewport]. Nothing is drawn while there is nothing to say.
class SpeechBubbleLayer extends StatelessWidget {
  const SpeechBubbleLayer({
    required this.speech,
    required this.target,
    required this.viewport,
    super.key,
  });

  final ValueListenable<String?> speech;
  final Rect target;
  final Size viewport;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: speech,
      builder: (context, line, _) {
        if (line == null || line.isEmpty) return const SizedBox.shrink();
        return PetBubbleAnchor(
          target: target,
          viewport: viewport,
          child: PetSpeechBubble(text: line),
        );
      },
    );
  }
}

/// The speech itself: a warm paper bubble with a tail that points back down at
/// the animal, sized to the text rather than to the screen.
class PetSpeechBubble extends StatelessWidget {
  const PetSpeechBubble({required this.text, super.key});

  final String text;

  static const Color _paper = Color(0xFFFFF4DE);
  static const Color _ink = Color(0xFF2A1D16);
  static const double _tailWidth = 13;
  static const double _tailHeight = 8;
  static const double _radius = 14;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BubblePainter(
        fill: _paper,
        radius: _radius,
        tailWidth: _tailWidth,
        tailHeight: _tailHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _ink,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
    );
  }
}

/// Places its child above [target], horizontally centred on it and clamped
/// inside the viewport, so a pet that roams to an edge does not push its own
/// words off the screen.
class PetBubbleAnchor extends StatelessWidget {
  const PetBubbleAnchor({
    required this.target,
    required this.viewport,
    super.key,
    this.child,
  });

  final Rect target;
  final Size viewport;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final child = this.child;
    return SizedBox.fromSize(
      size: viewport,
      child: child == null
          ? null
          : CustomSingleChildLayout(
              delegate: _BubbleAnchorDelegate(
                target: target,
                viewport: viewport,
              ),
              child: child,
            ),
    );
  }
}

class _BubbleAnchorDelegate extends SingleChildLayoutDelegate {
  _BubbleAnchorDelegate({required this.target, required this.viewport});

  final Rect target;
  final Size viewport;

  static const double _gap = 6;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return constraints.loosen().copyWith(
          maxWidth: viewport.width * 0.8,
          maxHeight: viewport.height * 0.5,
        );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final room = math.max(0.0, viewport.width - childSize.width);
    final left = math.max(
      0.0,
      math.min(target.center.dx - childSize.width / 2, room),
    );
    // A pet pressed against the top of the scene keeps its bubble on screen;
    // the tail then points at the space where the head used to be.
    final top = math.max(0.0, target.top - _gap - childSize.height);
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(SingleChildLayoutDelegate oldDelegate) {
    if (oldDelegate is! _BubbleAnchorDelegate) return true;
    return oldDelegate.target != target || oldDelegate.viewport != viewport;
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter({
    required this.fill,
    required this.radius,
    required this.tailWidth,
    required this.tailHeight,
  });

  final Color fill;
  final double radius;
  final double tailWidth;
  final double tailHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTWH(
      0,
      0,
      size.width,
      math.max(0, size.height - tailHeight),
    );
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(body, Radius.circular(radius)),
      );
    // The tail starts inside the body so the two shapes fuse into one
    // silhouette instead of showing a seam.
    final tip = Offset(size.width / 2, size.height);
    path.moveTo(tip.dx - tailWidth / 2, body.bottom - radius / 2);
    path.lineTo(tip.dx, tip.dy);
    path.lineTo(tip.dx + tailWidth / 2, body.bottom - radius / 2);
    path.close();

    // A shadow the raster thread can afford: drawShadow is a save-layer and a
    // blur in one call, so the same silhouette a few pixels lower in a
    // translucent dark does the grounding instead.
    canvas.save();
    canvas.translate(0, 2.5);
    canvas.drawPath(
      path,
      Paint()..color = const Color(0xFF1C120C).withValues(alpha: 0.28),
    );
    canvas.restore();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF2A1D16).withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.radius != radius ||
      oldDelegate.tailWidth != tailWidth ||
      oldDelegate.tailHeight != tailHeight;
}
