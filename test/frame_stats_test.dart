import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/utils/frame_stats.dart';

/// Every ADB route for frame times is a dead end on this phone: `gfxinfo`
/// reports zero rendered frames for a Vulkan Flutter pipeline,
/// `SurfaceFlinger --latency` returns all-zero timestamps, and simpleperf
/// refuses the shell user. The only place left that can see a frame is the
/// app itself.
DateTime at(int milliseconds) =>
    DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);

FrameTiming frame(int buildMs, int rasterMs) => FrameTiming(
      frameNumber: 1,
      vsyncStart: at(0),
      buildStart: at(0),
      buildFinish: at(buildMs),
      rasterStart: at(buildMs),
      rasterFinish: at(buildMs + rasterMs),
      rasterFinishWallTime: at(buildMs + rasterMs),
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
      stats.observe([frame(10, 6), frame(20, 14), frame(60, 40)]);

      expect(stats.jankyCount, 1);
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
      stats.observe([frame(10, 6), frame(60, 40)]);

      expect(
        stats.summary,
        'Frames: 2, avg 58.0 ms, worst 100.0 ms, janky 1',
      );
    });
  });
}
