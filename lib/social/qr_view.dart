import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';

/// Draws a QR code for [data] with plain rectangles: crisp at any size, no
/// image assets.
class QrView extends StatelessWidget {
  const QrView({
    super.key,
    required this.data,
    this.size = 220,
    this.color = const Color(0xFF1B1B2F),
    this.background = const Color(0xFFFFFFFF),
  });

  final String data;
  final double size;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final image = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      color: background,
      child: CustomPaint(painter: _QrPainter(image, color)),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.image, this.color);
  final QrImage image;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final n = image.moduleCount;
    final cell = size.width / n;
    final paint = Paint()..color = color;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (image.isDark(y, x)) {
          // A hair of overlap so neighbouring cells never show seams.
          canvas.drawRect(
              Rect.fromLTWH(x * cell, y * cell, cell + 0.4, cell + 0.4), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) =>
      old.image != image || old.color != color;
}
