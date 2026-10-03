import 'package:flutter/scheduler.dart';

/// The window the running app publishes to the diagnostics screen.
final FrameStats frameStats = FrameStats();

/// Rolling frame timings collected from the app itself.
///
/// Every outside route is a dead end on the test phone: `dumpsys gfxinfo`
/// reports zero rendered frames for a Vulkan Flutter pipeline,
/// `dumpsys SurfaceFlinger --latency` returns all-zero timestamps, and
/// simpleperf refuses the shell user. `addTimingsCallback` is the one route
/// that works in a release build and needs no tooling.
class FrameStats {
  FrameStats({
    this.capacity = 120,
    this.reportEvery = 120,
    this.onReport,
  });

  /// Frames kept in the window — roughly the last two seconds of motion.
  final int capacity;

  /// Frames between two reports.
  final int reportEvery;

  /// Called with [summary] once [reportEvery] frames have been observed, so
  /// the number reaches logcat without anyone opening a screen.
  final void Function(String summary)? onReport;

  /// 60 Hz hands the frame ~16.7 ms; anything past that already showed the
  /// previous picture twice, so it dropped a frame.
  static const double _jankThresholdMs = 1000 / 60;

  final List<double> _frameMs = [];

  void observe(List<FrameTiming> timings) {
    for (final timing in timings) {
      final build = timing.buildDuration.inMicroseconds / 1000;
      final raster = timing.rasterDuration.inMicroseconds / 1000;
      _frameMs.add(build + raster);
    }
    if (_frameMs.length > capacity) {
      _frameMs.removeRange(0, _frameMs.length - capacity);
    }
  }

  int get frameCount => _frameMs.length;

  double get averageMs =>
      frameCount == 0 ? 0 : _frameMs.reduce((a, b) => a + b) / frameCount;

  double get worstMs =>
      frameCount == 0 ? 0 : _frameMs.reduce((a, b) => a > b ? a : b);

  int get jankyCount =>
      _frameMs.where((value) => value > _jankThresholdMs).length;

  /// Developer-facing line on the diagnostics screen and in its report, so it
  /// is deliberately not localised.
  String get summary {
    if (frameCount == 0) return 'Frames: none recorded yet';
    return 'Frames: $frameCount, avg ${averageMs.toStringAsFixed(1)} ms, '
        'worst ${worstMs.toStringAsFixed(1)} ms, janky $jankyCount';
  }
}
