import 'dart:math' as math;

/// Trims the dead air a TTS model leaves around and inside an utterance.
///
/// Both engines emit float mono PCM undecorated: Supertonic adds roughly
/// 300-600 ms of leading silence, 300-340 ms at every comma/question mark
/// and 500-700 ms at the end, so a streamed reply sounds like separate
/// sentences with long pauses instead of one spoken answer. The silence is
/// real samples in the WAV, not the player's buffering, so the only place
/// to shorten it is here before the file is written.
///
/// The transform is deterministic and preserves every voiced sample:
///
/// - leading silence is cut to [keepLeadingMs];
/// - trailing silence is cut to [keepTrailingMs];
/// - an internal quiet run longer than [maxInternalGapMs] keeps its first
///   and last frames up to that cap, which preserves the decay of the
///   previous word and the breath before the next one while removing the
///   dead middle.
///
/// A frame counts as quiet when its RMS is below an absolute floor and
/// below a fraction of the loudest frame, so a quiet recording and a loud
/// one are treated the same. Audio with no voiced frame is returned
/// unchanged instead of being deleted.
List<double> tightenSpeechSilence(
  List<double> samples, {
  required int sampleRate,
  int frameMs = 10,
  int keepLeadingMs = 20,
  int keepTrailingMs = 50,
  int maxInternalGapMs = 130,
  double absoluteThreshold = 0.004,
  double relativeThreshold = 0.04,
}) {
  if (samples.isEmpty) return samples;
  if (sampleRate <= 0 || frameMs <= 0) return samples;
  final frame = math.max(1, (sampleRate * frameMs) ~/ 1000);
  final frames = (samples.length + frame - 1) ~/ frame;
  final rms = List<double>.filled(frames, 0);
  var peakRms = 0.0;
  for (var f = 0; f < frames; f++) {
    final start = f * frame;
    final end = math.min(samples.length, start + frame);
    var sumSq = 0.0;
    for (var i = start; i < end; i++) {
      final v = samples[i];
      sumSq += v * v;
    }
    final value = math.sqrt(sumSq / math.max(1, end - start));
    rms[f] = value;
    if (value > peakRms) peakRms = value;
  }
  final threshold = math.max(absoluteThreshold, peakRms * relativeThreshold);
  if (peakRms < absoluteThreshold) return samples;
  final voiced = List<bool>.generate(frames, (f) => rms[f] >= threshold);
  final first = voiced.indexOf(true);
  if (first < 0) return samples;
  final last = voiced.lastIndexOf(true);

  int framesFor(int ms) => math.max(0, (ms + frameMs - 1) ~/ frameMs);
  final startFrame = math.max(0, first - framesFor(keepLeadingMs));
  final endFrame = math.min(frames, last + 1 + framesFor(keepTrailingMs));
  final maxGapFrames = math.max(1, framesFor(maxInternalGapMs));
  final headFrames = math.min(maxGapFrames, framesFor(30));

  final out = <double>[];
  void addFrame(int f) {
    final start = f * frame;
    final end = math.min(samples.length, start + frame);
    if (start < end) out.addAll(samples.sublist(start, end));
  }

  var f = startFrame;
  while (f < endFrame) {
    if (voiced[f]) {
      addFrame(f);
      f++;
      continue;
    }
    var runEnd = f;
    while (runEnd < endFrame && !voiced[runEnd]) {
      runEnd++;
    }
    final runLength = runEnd - f;
    if (runLength <= maxGapFrames) {
      for (var i = f; i < runEnd; i++) {
        addFrame(i);
      }
    } else {
      for (var i = 0; i < headFrames; i++) {
        addFrame(f + i);
      }
      final tailFrames = maxGapFrames - headFrames;
      for (var i = tailFrames; i > 0; i--) {
        addFrame(runEnd - i);
      }
    }
    f = runEnd;
  }
  return out;
}
