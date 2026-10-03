import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/utils/frame_stats.dart';

/// Every ADB route for frame times is a dead end on this phone: `gfxinfo`
/// reports zero rendered frames for a Vulkan Flutter pipeline,
/// `SurfaceFlinger --latency` returns all-zero timestamps, and simpleperf
/// refuses the shell user. The only place left that can see a frame is the
/// app itself.
/// The engine hands over raw microsecond timestamps from a common epoch.
FrameTiming frame(int buildMs, int rasterMs) => FrameTiming(
      vsyncStart: 0,
      buildStart: 0,
      buildFinish: buildMs * 1000,
      rasterStart: buildMs * 1000,
      rasterFinish: (buildMs + rasterMs) * 1000,
      rasterFinishWallTime: (buildMs + rasterMs) * 1000,
    );

void main() {
  group('FrameStats', () {
    test('averages the frames it is given and finds the worst', () {
      final stats = FrameStats();
      stats.observe([frame(10, 6), frame(10, 6), frame(60, 40)]);

      expect(stats.frameCount, 3);
      expect(stats.worstMs, closeTo(100, 0.001));
      expect(stats.averageMs, closeTo(44, 0.001));
    });

    test('counts a frame that missed the 60 Hz budget as janky', () {
      final stats = FrameStats();
      stats.observe([frame(9, 8), frame(60, 40)]);

      expect(
        stats.jankyCount,
        2,
        reason: '17 ms is already a missed vsync, not only the 100 ms frame',
      );
    });

    test('leaves a frame that made its budget alone', () {
      final stats = FrameStats();
      stats.observe([frame(5, 5), frame(8, 6)]);

      expect(stats.jankyCount, 0);
    });

    test('keeps only the most recent window', () {
      final stats = FrameStats(capacity: 2);
      stats.observe([frame(200, 0), frame(5, 5)]);
      stats.observe([frame(5, 5)]);

      expect(stats.frameCount, 2);
      expect(stats.worstMs, closeTo(10, 0.001));
    });

    test('says so without inventing a number when nothing was drawn', () {
      expect(FrameStats().summary, 'Frames: none recorded yet');
    });

    test('writes the window out for the diagnostics report', () {
      final stats = FrameStats();
      stats.observe([frame(5, 5), frame(60, 40)]);

      expect(
        stats.summary,
        'Frames: 2, avg 55.0 ms, worst 100.0 ms, janky 1',
      );
    });

    test('reports the window on its own, every reportEvery frames', () {
      final reports = <String>[];
      final stats = FrameStats(
        capacity: 6,
        reportEvery: 3,
        onReport: reports.add,
      );

      stats.observe([frame(5, 5), frame(5, 5)]);
      expect(reports, isEmpty, reason: 'two frames is not the third');

      stats.observe([frame(5, 5)]);
      expect(reports, ['Frames: 3, avg 10.0 ms, worst 10.0 ms, janky 0']);

      stats.observe([
        frame(5, 5),
        frame(5, 5),
        frame(5, 5),
        frame(5, 5),
      ]);
      expect(reports, hasLength(2));
      expect(reports.last, 'Frames: 6, avg 10.0 ms, worst 10.0 ms, janky 0',
          reason: 'the report carries the window, not every frame since boot');
    });
  });
}
