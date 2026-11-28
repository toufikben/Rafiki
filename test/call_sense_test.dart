import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/call_sense.dart';

const _quiet = CallFrame(rms: 0.003, hz: 1200, tonality: 0.05, flatness: 0.5);

List<CallKind> _run(CallInterpreter c, Iterable<CallFrame> frames) =>
    [for (final f in frames) c.feed(f)].whereType<CallKind>().toList();

Iterable<CallFrame> _silence(int n) => List.filled(n, _quiet);

Iterable<CallFrame> _whistle(int n, {double from = 1800, double glide = 8}) => [
      for (var i = 0; i < n; i++)
        CallFrame(
            rms: 0.05, hz: from + i * glide, tonality: 0.8, flatness: 0.05),
    ];

Iterable<CallFrame> _clap() => const [
      CallFrame(rms: 0.3, hz: 2500, tonality: 0.08, flatness: 0.6),
      CallFrame(rms: 0.05, hz: 2500, tonality: 0.08, flatness: 0.5),
    ];

void main() {
  test('a held, gliding tone is a whistle, once', () {
    final c = CallInterpreter();
    final got = _run(c, [..._silence(30), ..._whistle(20), ..._silence(10)]);
    expect(got, [CallKind.whistle]);
  });

  test('a blip shorter than a fifth of a second is not a whistle', () {
    final c = CallInterpreter();
    expect(
        _run(c, [..._silence(30), ..._whistle(3), ..._silence(30)]), isEmpty);
  });

  test('speech (spread harmonics, jumping pitch) is a voice, not a whistle',
      () {
    final c = CallInterpreter();
    final speech = [
      for (var i = 0; i < 40; i++)
        CallFrame(
            rms: 0.06, hz: i.isEven ? 700 : 1900, tonality: 0.3, flatness: 0.2),
    ];
    expect(_run(c, [..._silence(30), ...speech, ..._silence(30)]),
        [CallKind.voice]);
  });

  test('a hiss (flat noise) is not a voice', () {
    final c = CallInterpreter();
    final hiss = List.filled(40,
        const CallFrame(rms: 0.05, hz: 3000, tonality: 0.05, flatness: 0.8));
    expect(_run(c, [..._silence(30), ...hiss, ..._silence(30)]), isEmpty);
  });

  test('a sharp burst is a clap; two close together a double clap', () {
    final one = CallInterpreter();
    expect(_run(one, [..._silence(30), ..._clap(), ..._silence(40)]),
        [CallKind.clap]);

    final two = CallInterpreter();
    expect(
      _run(two, [
        ..._silence(30),
        ..._clap(),
        ..._silence(8),
        ..._clap(),
        ..._silence(40)
      ]),
      [CallKind.doubleClap],
    );
  });

  test('a long shout is a voice, not a clap', () {
    final c = CallInterpreter();
    final shout = List.filled(
        20, const CallFrame(rms: 0.3, hz: 900, tonality: 0.1, flatness: 0.4));
    expect(_run(c, [..._silence(30), ...shout, ..._silence(40)]),
        [CallKind.voice]);
  });
}
