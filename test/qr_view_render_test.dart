// The QR code in Settings is the only way a second phone can reach the
// listing, and nothing tested the thing that actually draws it.
//
// `store_link_card_test.dart` asserts that the *widget* was given the right
// string. That is necessary and not sufficient: `_QrPainter` could draw the
// inverse polarity, drop the quiet zone, or paint nothing at all, and every
// assertion there would still pass while the code on screen scans as garbage.
//
// ## Why this measures the painter instead of screenshotting it
//
// The first version of this file rendered the widget to an RGBA image with
// `RenderRepaintBoundary.toImage` and hung for ten minutes under
// `flutter_tester`, which has no GPU. Measuring the drawing calls is better
// anyway: `Canvas.drawRect` is the whole of what `_QrPainter` does, so a
// recording canvas sees exactly the same rectangles a rasteriser would, with
// none of the rasteriser's cost or environment dependence.
//
// The invariant is the one a scanner relies on: for every module the `qr`
// package marked dark, exactly one rectangle is drawn, at that module's own
// cell, and no rectangle is drawn anywhere else.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr/qr.dart';
import 'package:rafiq/config/release_config.dart';
import 'package:rafiq/social/qr_view.dart';

/// A `Canvas` that records `drawRect` and ignores everything else.
///
/// `QrPainter` only ever calls `drawRect`; anything else reaching this class
/// would be a change in the painter and would be recorded as nothing, which
/// the assertions below then catch.
class _RecordingCanvas implements Canvas {
  final List<Rect> rects = [];

  @override
  void drawRect(Rect rect, Paint paint) => rects.add(rect);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The `CustomPainter` that `QrView` builds, and the box it is given.
///
/// Taken from the live tree rather than reconstructed: a test that built its
/// own painter would pass while the widget shipped a different one. The size
/// matters and is not `QrView`'s own: `Container` subtracts its padding before
/// giving the child a box, so the painter sees the inner 88%.
(CustomPainter, Size) _painterAndBox(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(QrView),
    matching: find.byType(CustomPaint),
  );
  return (
    tester.widget<CustomPaint>(finder).painter!,
    tester.getSize(finder),
  );
}

/// Runs the painter over a recording canvas of [box] and returns the rects.
List<Rect> _paint(CustomPainter painter, Size box) {
  final canvas = _RecordingCanvas();
  painter.paint(canvas, box);
  return canvas.rects;
}

void main() {
  const size = 180.0;
  const url = ReleaseConfig.storeUrl;

  /// Pumps a [QrView] for [data] at [size] and returns the painter's output
  /// plus the box it was given.
  Future<(List<Rect>, Size)> draw(WidgetTester tester, String data,
      {double size = size}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: QrView(data: data, size: size))),
    ));
    final (painter, box) = _painterAndBox(tester);
    return (_paint(painter, box), box);
  }

  QrImage matrixFor(String data) => QrImage(
        QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
      );

  testWidgets('one rectangle per dark module, at that module\'s cell',
      (tester) async {
    final (rects, box) = await draw(tester, url);
    final matrix = matrixFor(url);
    final n = matrix.moduleCount;
    expect(n, greaterThan(20), reason: 'a Play URL needs a real matrix');

    // The painter fills the box it is given, split into n x n even cells.
    final cell = box.width / n;

    var dark = 0;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (matrix.isDark(y, x)) dark++;
      }
    }
    expect(dark, greaterThan(0), reason: 'the matrix itself is empty');
    expect(
      rects.length,
      dark,
      reason: 'the painter drew ${rects.length} rectangles for $dark dark '
          'modules; a code with a module missing does not scan',
    );

    // Every rectangle must sit on the cell of a dark module, and no two may
    // share one: a painter that drew the same cell twice would keep the count
    // right only by leaving another cell blank.
    final drawnCells = <(int, int)>{};
    for (final r in rects) {
      final x = (r.left / cell).round();
      final y = (r.top / cell).round();
      expect(x, inInclusiveRange(0, n - 1), reason: 'rect escaped the matrix');
      expect(y, inInclusiveRange(0, n - 1), reason: 'rect escaped the matrix');
      expect(
        matrix.isDark(y, x),
        isTrue,
        reason: 'a rectangle was drawn on module ($x,$y), which is light: '
            'the code is inverted and will not scan',
      );
      expect(
        drawnCells.add((x, y)),
        isTrue,
        reason: 'module ($x,$y) was drawn twice',
      );
    }
    expect(drawnCells.length, dark);
  });

  testWidgets('the ink stays inside the box, so the quiet zone is untouched',
      (tester) async {
    // A scanner needs a clear margin around the code. `QrView` paints a white
    // square behind the whole widget and the painter draws only into the inner
    // box; ink reaching the padding is the classic reason a code scans on one
    // phone and not on another.
    final (rects, box) = await draw(tester, url);
    expect(rects, isNotEmpty);

    for (final r in rects) {
      // The half-pixel allowance is the painter's deliberate 0.4px overlap so
      // neighbouring cells do not show seams.
      expect(r.left, greaterThanOrEqualTo(-0.5),
          reason: 'ink outside the box on the left');
      expect(r.top, greaterThanOrEqualTo(-0.5),
          reason: 'ink outside the box on the top');
      expect(r.right, lessThanOrEqualTo(box.width + 0.5),
          reason: 'ink outside the box on the right');
      expect(r.bottom, lessThanOrEqualTo(box.height + 0.5),
          reason: 'ink outside the box on the bottom');
    }

    // And the white surround really is there to protect: the widget is larger
    // than the box its painter fills.
    final widgetSize = tester.getSize(find.byType(QrView));
    expect(widgetSize.width, size);
    expect(box.width, lessThan(widgetSize.width),
        reason: 'the padding that forms the quiet zone is gone');
  });

  testWidgets('the drawing scales with the requested size', (tester) async {
    // Settings uses 180dp, but the widget is public and a bigger code is
    // easier to scan from another phone. The cells must scale with `size`
    // rather than being fixed: a painter that ignored the box it was given
    // would draw the same 180dp code inside a 300dp square.
    final (smallRects, smallBox) = await draw(tester, url, size: 120);
    final (largeRects, largeBox) = await draw(tester, url, size: 240);

    expect(smallRects.length, largeRects.length,
        reason: 'the same payload must produce the same number of modules');
    expect(largeBox.width, closeTo(smallBox.width * 2, 0.01),
        reason: 'the painter box did not double with the widget');
    // Each rect carries a deliberate 0.4px overlap so neighbouring cells show
    // no seams; that constant does not scale, so compare the cells themselves.
    const overlap = 0.4;
    expect(
      largeRects.first.width - overlap,
      closeTo((smallRects.first.width - overlap) * 2, 0.01),
      reason: 'module size did not scale with the box',
    );
  });

  testWidgets('two different strings draw two different codes', (tester) async {
    // Guards the shape of the widget rather than the encoding: if QrView ever
    // stopped reading `data` and drew a fixed pattern, every assertion above
    // would still pass.
    final (a, _) = await draw(tester, 'https://example.com/a');
    final (b, _) = await draw(tester, 'https://example.com/b');
    final same = a.length == b.length &&
        List.generate(a.length, (i) => a[i] == b[i]).every((e) => e);
    expect(same, isFalse,
        reason: 'two different payloads produced identical drawings');
  });

  testWidgets('a long payload renders more modules and does not throw',
      (tester) async {
    // A tester can point the link at an internal track with campaign
    // parameters, so the payload is not fixed and can be long enough to need a
    // higher QR version, which means a denser matrix in the same box.
    final long =
        'https://play.google.com/store/apps/details?id=com.animai.rafiq'
        '&utm_source=qr&utm_medium=share&utm_campaign=${'x' * 120}';
    expect(tester.takeException(), isNull);

    final (shortRects, _) = await draw(tester, url);
    final (longRects, longBox) = await draw(tester, long);
    expect(tester.takeException(), isNull);
    expect(longRects, isNotEmpty);
    expect(matrixFor(long).moduleCount, greaterThan(matrixFor(url).moduleCount),
        reason: 'the long payload should need a denser matrix');
    expect(longBox.width, closeTo(size * 0.88, 0.01),
        reason: 'the dense matrix must still fit the same box');
    // More modules in the same box means smaller cells, not a bigger code.
    expect(longRects.first.width, lessThan(shortRects.first.width));
  });

  testWidgets('the widget keeps the size it is given', (tester) async {
    // What lets the Settings card lay the code out next to the link.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: QrView(data: 'x', size: size))),
      ),
    );
    final box = tester.getSize(find.byType(QrView));
    expect(box.width, size);
    expect(box.height, size);
  });
}
