import 'dart:math' as math;
import 'dart:typed_data';

/// The recap's soundtrack, made from scratch so nobody owns it but us: 120 beats a minute, the same
/// beat the characters dance to. The web site has the same tune in src/lib/film.js.
const beatRate = 44100;

Int16List makeBeat(double seconds) {
  final n = (seconds * beatRate).round();
  final mix = Float64List(n);
  var seed = 7;
  double noise() => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x3fffffff) - 1;

  void voice(double at, double length, double Function(double t) wave) {
    final start = (at * beatRate).round();
    for (var i = 0; i < length * beatRate && start + i < n; i++) {
      mix[start + i] += wave(i / beatRate);
    }
  }

  double hz(int semitones) => 440 * math.pow(2, semitones / 12).toDouble();
  double triangle(double phase) => 4 * (phase - (phase + 0.5).floorToDouble()).abs() - 1;

  // A minor, F, C, G: one chord a bar, two seconds each. Semitones from A4.
  const chords = [
    [-12, -9, -5, 0],
    [-16, -12, -9, -4],
    [-9, -5, -2, 3],
    [-14, -10, -7, -2],
  ];
  for (var beat = 0; beat < seconds * 2; beat++) {
    final at = beat / 2;
    final chord = chords[(beat ~/ 4) % 4];
    final full = beat >= 4; // the first bar only has the tune
    if (full) {
      voice(at, 0.3, (t) => math.sin(2 * math.pi * (45 * t + 110 / 28 * (1 - math.exp(-28 * t)))) * math.exp(-9 * t) * 0.85);
      var last = 0.0;
      voice(at + 0.25, 0.08, (t) {
        final now = noise();
        final high = now - last;
        last = now;
        return high * math.exp(-60 * t) * 0.12;
      });
    }
    if (full && beat.isOdd) voice(at, 0.18, (t) => noise() * math.exp(-24 * t) * 0.26);
    final low = hz(chord[0] - 24);
    if (full) voice(at + 0.25, 0.22, (t) => triangle(low * t) * (1 - t / 0.22) * 0.34);
    for (var half = 0; half < 2; half++) {
      final note = hz(chord[(beat * 2 + half) % 4] + (beat % 4 == 3 ? 12 : 0));
      voice(at + half * 0.25, 0.4, (t) => triangle(note * t) * math.exp(-7 * t) * math.min(1, t * 400) * 0.2);
    }
  }
  final out = Int16List(n);
  for (var i = 0; i < n; i++) {
    final fade = math.min(1.0, (n - i) / (0.35 * beatRate));
    final x = mix[i] * fade;
    out[i] = (x / (1 + x.abs() * 0.35) * 30000).round().clamp(-32768, 32767);
  }
  return out;
}
