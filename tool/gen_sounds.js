// Synthesizes the dog's foley as 16-bit mono WAV files.
// Usage: node tool/gen_sounds.js   (writes assets/sounds/dog/*.wav)
//
// Everything here is generated from oscillators, filtered noise and
// envelopes, so the files are original and carry no third-party license.
const fs = require('fs');
const path = require('path');

const RATE = 22050;
const out = path.join(__dirname, '..', 'assets', 'sounds', 'dog');
fs.mkdirSync(out, { recursive: true });

// Deterministic noise: a fixed seed, so a run of this script on an unchanged
// file produces byte-identical output.
//
// It is one stream, not one per sound, which is a trap worth knowing about:
// adding or removing a generator changes how many draws every sound *after* it
// consumes, so all of those files change bytes with no audible difference.
// When regenerating, diff the output and revert the wavs you did not mean to
// touch - that is what happened when the unused 'yip' below was deleted and
// eight unrelated sounds shifted.
let seed = 1234567;
function rand() {
  seed = (seed * 1103515245 + 12345) & 0x7fffffff;
  return seed / 0x7fffffff;
}
const noise = () => rand() * 2 - 1;

function biquad(type, freq, q) {
  const w = (2 * Math.PI * freq) / RATE;
  const a = Math.sin(w) / (2 * q);
  const c = Math.cos(w);
  let b0, b1, b2, a0, a1, a2;
  if (type === 'lp') {
    b0 = (1 - c) / 2; b1 = 1 - c; b2 = (1 - c) / 2;
  } else if (type === 'hp') {
    b0 = (1 + c) / 2; b1 = -(1 + c); b2 = (1 + c) / 2;
  } else {
    b0 = a; b1 = 0; b2 = -a; // band-pass
  }
  a0 = 1 + a; a1 = -2 * c; a2 = 1 - a;
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  return (x) => {
    const y = (b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0;
    x2 = x1; x1 = x; y2 = y1; y1 = y;
    return y;
  };
}

function write(name, samples, gain = 0.9) {
  let peak = 1e-9;
  for (const s of samples) peak = Math.max(peak, Math.abs(s));
  const n = samples.length;
  const buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + n * 2, 4); buf.write('WAVE', 8);
  buf.write('fmt ', 12); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22); buf.writeUInt32LE(RATE, 24); buf.writeUInt32LE(RATE * 2, 28);
  buf.writeUInt16LE(2, 32); buf.writeUInt16LE(16, 34);
  buf.write('data', 36); buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const v = Math.max(-1, Math.min(1, (samples[i] / peak) * gain));
    buf.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  fs.writeFileSync(path.join(out, `${name}.wav`), buf);
  console.log(`${name}.wav ${(n / RATE).toFixed(2)}s`);
}

const len = (sec) => Math.round(sec * RATE);
const env = (t, attack, decay) =>
  t < attack ? t / attack : Math.exp(-(t - attack) / decay);

// Soft paw on floor: a muffled thump plus a little scuff.
function step(variant) {
  const n = len(0.12);
  const lp = biquad('lp', 380 + variant * 60, 0.8);
  const bp = biquad('bp', 1800 + variant * 300, 1.2);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const thump = Math.sin(2 * Math.PI * (85 + variant * 8) * t) * env(t, 0.003, 0.025);
    const body = lp(noise()) * env(t, 0.002, 0.03) * 1.6;
    const scuff = bp(noise()) * env(t, 0.01, 0.02) * 0.25;
    s.push(thump * 0.7 + body + scuff);
  }
  return s;
}

// A vowel-ish voice: harmonic source shaped by two formant resonators.
function voice(seconds, f0At, formants, ampAt, breath = 0.15) {
  const n = len(seconds);
  const f1 = biquad('bp', formants[0], 5);
  const f2 = biquad('bp', formants[1], 6);
  const f3 = biquad('bp', formants[2] || 3200, 8);
  const s = [];
  let phase = 0;
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const u = t / seconds;
    const f0 = f0At(u) * (1 + 0.012 * Math.sin(2 * Math.PI * 6 * t));
    phase += f0 / RATE;
    // Band-limited-ish sawtooth: a few harmonics.
    let src = 0;
    for (let h = 1; h <= 8; h++) src += Math.sin(2 * Math.PI * phase * h) / h;
    src += noise() * breath;
    const shaped = f1(src) * 1.0 + f2(src) * 0.7 + f3(src) * 0.3;
    s.push(shaped * ampAt(u));
  }
  return s;
}

const fade = (u, a = 0.08, r = 0.25) =>
  Math.min(1, u / a) * Math.min(1, (1 - u) / r);

write('step_1', step(0), 0.8);
write('step_2', step(1), 0.8);
write('step_3', step(2), 0.8);

// Note: there is deliberately no 'yip' here. The app plays yip_1..3, which are
// real CC0 recordings (see DOG_SOUNDS.md); a synthesized unnumbered yip was
// generated for years, referenced by nothing, and overwrote nothing only
// because the naming happened to differ by one underscore.

// Happy huff: two breathy snorts with a tiny squeak on top.
(() => {
  const n = len(0.55);
  const bp = biquad('bp', 900, 1.1);
  const squeak = voice(0.55, (u) => 1150 - 150 * u, [1400, 2900, 3800],
    (u) => (u > 0.55 && u < 0.85 ? Math.sin(Math.PI * (u - 0.55) / 0.3) : 0) * 0.35, 0.05);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const huff = (t < 0.14 ? env(t, 0.01, 0.05) : 0) + (t > 0.2 && t < 0.36 ? env(t - 0.2, 0.01, 0.05) : 0);
    s.push(bp(noise()) * huff * 1.4 + squeak[i]);
  }
  write('happy_huff', s, 0.85);
})();

// Sniff: three quick nasal inhales.
(() => {
  const n = len(0.42);
  const hp = biquad('hp', 2200, 0.7);
  const bp = biquad('bp', 4200, 1.5);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const k = Math.floor(t / 0.13);
    const local = t - k * 0.13;
    const a = k < 3 && local < 0.08 ? Math.sin(Math.PI * local / 0.08) : 0;
    s.push((hp(noise()) * 0.6 + bp(noise()) * 0.6) * a);
  }
  write('sniff', s, 0.7);
})();

// Crunch: a cluster of kibble cracks.
(() => {
  const n = len(0.3);
  const s = new Array(n).fill(0);
  for (let c = 0; c < 7; c++) {
    const start = Math.floor(rand() * n * 0.8);
    const bp = biquad('bp', 1500 + rand() * 2500, 1.4);
    const dur = len(0.012 + rand() * 0.02);
    for (let i = 0; i < dur && start + i < n; i++) {
      s[start + i] += bp(noise()) * Math.exp(-i / (dur * 0.3)) * (0.6 + rand() * 0.6);
    }
  }
  write('crunch', s, 0.8);
})();

// Lap: wet tongue flicks in water.
(() => {
  const n = len(0.62);
  const lp = biquad('lp', 2500, 0.9);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const k = Math.floor(t / 0.155);
    const local = t - k * 0.155;
    let v = 0;
    if (local < 0.05) {
      const f = 1100 - 700 * (local / 0.05);
      v = Math.sin(2 * Math.PI * f * local) * Math.exp(-local / 0.018);
      v += noise() * 0.25 * Math.exp(-local / 0.01);
    }
    s.push(lp(v));
  }
  write('lap', s, 0.75);
})();

// Shake-off: ears and fur flapping, fast at first then slowing.
(() => {
  const n = len(0.95);
  const bp = biquad('bp', 1400, 0.8);
  const lp = biquad('lp', 600, 0.9);
  const s = [];
  let phase = 0;
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const u = t / 0.95;
    phase += (13 - 5 * u) / RATE;
    const flap = Math.pow(Math.max(0, Math.sin(2 * Math.PI * phase)), 3);
    s.push((bp(noise()) * 0.9 + lp(noise()) * 0.6) * flap * fade(u, 0.05, 0.3));
  }
  write('shake', s, 0.75);
})();

// Yawn: a long, falling, breathy vowel with a little squeak at the end.
write('yawn', voice(1.15,
  (u) => (u < 0.8 ? 420 - 190 * u : 268 + 500 * (u - 0.8)),
  [750, 1150, 2600],
  (u) => fade(u, 0.15, 0.25) * (0.6 + 0.4 * Math.sin(Math.PI * u)), 0.45), 0.75);

// Landing thud.
(() => {
  const n = len(0.2);
  const lp = biquad('lp', 260, 0.8);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    s.push(Math.sin(2 * Math.PI * 68 * t) * env(t, 0.002, 0.05) + lp(noise()) * env(t, 0.001, 0.04) * 2);
  }
  write('thud', s, 0.8);
})();

// Sparkle: a rising bell arpeggio for tricks and growing up.
(() => {
  const n = len(0.9);
  const notes = [1046.5, 1318.5, 1568, 2093];
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    let v = 0;
    notes.forEach((f, k) => {
      const start = k * 0.09;
      if (t >= start) {
        const local = t - start;
        const e = Math.exp(-local / 0.22);
        v += (Math.sin(2 * Math.PI * f * local) + 0.35 * Math.sin(2 * Math.PI * f * 2.76 * local)) * e;
      }
    });
    s.push(v);
  }
  write('sparkle', s, 0.6);
})();

// Boop: a soft round pop for a tap on the nose.
(() => {
  const n = len(0.14);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const f = 900 - 300 * (t / 0.14);
    s.push((Math.sin(2 * Math.PI * f * t) + 0.25 * Math.sin(4 * Math.PI * f * t)) * env(t, 0.004, 0.04));
  }
  write('boop', s, 0.7);
})();

// Snore: loopable soft inhale rattle and gentle exhale whistle.
(() => {
  const seconds = 3.2;
  const n = len(seconds);
  const lp = biquad('lp', 420, 1.2);
  const bp = biquad('bp', 1600, 3);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const u = t / seconds;
    // Inhale over the first 45%, exhale after; both ends silent so it loops.
    const inhale = u < 0.45 ? Math.sin(Math.PI * u / 0.45) : 0;
    const exhale = u > 0.5 && u < 0.95 ? Math.sin(Math.PI * (u - 0.5) / 0.45) : 0;
    const rattle = (0.6 + 0.4 * Math.sin(2 * Math.PI * 38 * t)) * lp(noise()) * 2.2;
    const whistle = Math.sin(2 * Math.PI * (520 - 60 * (u - 0.5)) * t) * 0.08 + bp(noise()) * 0.15;
    s.push(rattle * inhale * 0.9 + whistle * exhale);
  }
  write('snore', s, 0.6);
})();

// Whine: the sound a dog makes when it wants something and is not getting it.
// Narrow, high, unsteady — the waver is the whole character of it, so the
// pitch wanders on two slow lfos rather than sweeping once.
write('whine', voice(0.85,
  (u) => 620
      + 210 * Math.sin(Math.PI * Math.min(1, u * 1.15))
      + 26 * Math.sin(2 * Math.PI * 5.1 * u)
      + 11 * Math.sin(2 * Math.PI * 11.3 * u),
  [980, 2100, 3100],
  (u) => fade(u, 0.16, 0.42) * (0.55 + 0.45 * Math.sin(Math.PI * u)), 0.22), 0.62);

// A rabbit's squeak. Rabbits are almost silent and what they do produce is
// thin and high, nothing like the round pop of a UI button. Kept short so it
// reads as a small animal startled, not as a notification.
write('bunny_squeak', voice(0.13,
  (u) => 1500 + 700 * Math.sin(Math.PI * Math.min(1, u * 1.25)),
  [2300, 3600, 5200],
  (u) => fade(u, 0.02, 0.5), 0.3), 0.5);

// A rabbit's footfall: a light dry patter, all top end. Deliberately carries
// no low thump at all — that is what a landing sounds like, not a step.
(() => {
  const n = len(0.09);
  const hp = biquad('hp', 2400, 0.8);
  const bp = biquad('bp', 5200, 1.4);
  const s = [];
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const a = Math.exp(-t / 0.011);
    s.push((hp(noise()) * 0.5 + bp(noise()) * 0.7) * a);
  }
  write('bunny_step', s, 0.55);
})();
