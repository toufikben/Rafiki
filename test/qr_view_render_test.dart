// The QR code in Settings is the only way a second phone can reach the
// listing, and nothing tested the thing that actually draws it.
//
// `store_link_card_test.dart` asserts that the *widget* was given the right
// string. That is necessary and not sufficient: `_QrPainter` could draw the
// inverse polarity, drop the quiet zone, or paint nothing at all, and every
// assertion there would still pass while the code in the screenshot scanned
// as garbage.
//
// This file renders the widget to a real RGBA image and compares it, pixel by
// pixel, against the module matrix the `qr` package produced for the same
// string. That is the invariant a scanner relies on: a module marked dark must
// be dark where it lands on screen, and a module marked light must be light.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr/qr.dart';
import 'package:rafiq/config/release_config.dart';
import 'package:rafiq/social/qr_view.dart';

/// Renders [child] at [size] logical pixels and returns its raw RGBA bytes,
/// along with the side length in device pixels.
Future<(ByteData, int)> _render(
  WidgetTester tester,
  Widget child, {
  double size = 180,
}) async {
  final key = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: RepaintBoundary(key: key, child: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 3);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final side = image.width;
  image.dispose();
  return (bytes!, side);
}

/// Whether the pixel at ([x], [y]) in a [side]-wide RGBA buffer is dark.
bool _isDark(ByteData rgba, int side, int x, int y) {
  final i = (y * side + x) * 4;
  final r = rgba.getUint8(i);
  final g = rgba.getUint8(i + 1);
  final b = rgba.getUint8(i + 2);
  final a = rgba.getUint8(i + 3);
  // Fully transparent counts as background, not as ink.
  if (a < 128) return false;
  return (r + g + b) / 3 < 128;
}

void main() {
  const size = 180.0;

  testWidgets('every module of the matrix is drawn in the right polarity',
      (tester) async {
    final qr = QrImage(
      QrCode.fromData(
        data: ReleaseConfig.storeUrl,
        errorCorrectLevel: QrErrorCorrectLevel.M,
      ),
    );
    final n = qr.moduleCount;
    expect(n, greaterThan(20), reason: 'a Play URL needs a real matrix');

    final (real, realSide) =
        await _render(tester, QrView(data: ReleaseConfig.storeUrl, size: size));
    expect(realSide, greaterThan(0));

    // QrView's geometry: a square of `size`, with `size * 0.06` of padding,
    // so the matrix occupies the inner 88%.
    final padding = size * 0.06;
    final cell = (size - padding * 2) / n;
    var darkChecked = 0;
    var lightChecked = 0;

    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        // Sample the centre of the cell, in logical pixels scaled to the image.
        final lx = padding + (x + 0.5) * cell;
        final ly = padding + (y + 0.5) * cell;
        final px = (lx / size * realSide).round().clamp(0, realSide - 1);
        final py = (ly / size * realSide).round().clamp(0, realSide - 1);

        final want = qr.isDark(y, x);
        final got = _isDark(real, realSide, px, py);
        expect(
          got,
          want,
          reason: 'module ($x,$y) is ${want ? 'dark' : 'light'} in the matrix '
              'but ${got ? 'dark' : 'light'} on screen',
        );
        if (want) {
          darkChecked++;
        } else {
          lightChecked++;
        }
      }
    }

    // A painter that drew nothing would pass a loop that only compared dark
    // modules to nothing; both polarities have to have been found.
    expect(darkChecked, greaterThan(0), reason: 'no dark modules at all');
    expect(lightChecked, greaterThan(0), reason: 'no light modules at all');
  });

  testWidgets('the border around the matrix is quiet (light)', (tester) async {
    // A scanner needs a clear margin. QrView paints a white square behind the
    // whole widget, so the 6% padding each side must come out light even where
    // the matrix itself is dark at its edge.
    final (rgba, side) =
        await _render(tester, QrView(data: ReleaseConfig.storeUrl, size: size));

    for (final (x, y) in [
      (2, side ~/ 2),
      (side - 3, side ~/ 2),
      (side ~/ 2, 2),
      (side ~/ 2, side - 3),
    ]) {
      expect(_isDark(rgba, side, x, y), isFalse,
          reason: 'the quiet zone at ($x,$y) is inked');
    }
  });

  testWidgets('two different strings produce two different images',
      (tester) async {
    // Guards the shape of the widget rather than the encoding: if QrView ever
    // stopped reading `data` and drew a fixed pattern, both renders would be
    // identical and every pixel assertion above would still pass.
    final (a, sideA) = await _render(tester,
        const QrView(data: 'https://example.com/a', size: size));
    final (b, sideB) = await _render(tester,
        const QrView(data: 'https://example.com/b', size: size));
    expect(sideA, sideB);

    var differing = 0;
    for (var i = 0; i < a.lengthInBytes; i++) {
      if (a.getUint8(i) != b.getUint8(i)) differing++;
    }
    expect(differing, greaterThan(100),
        reason: 'two different payloads rendered the same code');
  });

  testWidgets('a very long payload still renders without throwing',
      (tester) async {
    // A tester can point ReleaseConfig at an internal-track URL with campaign
    // parameters through --dart-define, so the payload is not fixed. A longer
    // string means more modules; the painter must scale, not overflow.
    final long = 'https://play.google.com/store/apps/details?id=com.animai.rafiq'
        '&utm_source=qr&utm_medium=share&utm_campaign=${'x' * 120}';
    final (rgba, side) = await _render(tester, QrView(data: long, size: size));
    expect(tester.takeException(), isNull);
    expect(side, greaterThan(0));
    expect(rgba.lengthInBytes, greaterThan(0));
  });
}
