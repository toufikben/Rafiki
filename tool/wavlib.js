// Minimal WAV helpers for preparing the dog's recorded sounds.
const fs = require('fs');

function readWav(file) {
  const b = fs.readFileSync(file);
  let o = 12;
  let fmt;
  let data;
  while (o < b.length - 8) {
    const id = b.toString('ascii', o, o + 4);
    const size = b.readUInt32LE(o + 4);
    if (id === 'fmt ') {
      fmt = {
        channels: b.readUInt16LE(o + 10),
        rate: b.readUInt32LE(o + 12),
        bits: b.readUInt16LE(o + 22),
      };
    }
    if (id === 'data') data = b.subarray(o + 8, o + 8 + size);
    o += 8 + size + (size % 2);
  }
  const bytes = fmt.bits / 8;
  const frames = Math.floor(data.length / (bytes * fmt.channels));
  const out = new Float32Array(frames);
  for (let i = 0; i < frames; i++) {
    let sum = 0;
    for (let c = 0; c < fmt.channels; c++) {
      const p = (i * fmt.channels + c) * bytes;
      let v;
      if (fmt.bits === 16) v = data.readInt16LE(p) / 32768;
      else if (fmt.bits === 24) v = data.readIntLE(p, 3) / 8388608;
      else v = data.readInt32LE(p) / 2147483648;
      sum += v;
    }
    out[i] = sum / fmt.channels;
  }
  return { rate: fmt.rate, samples: out };
}

/// Loud regions: [{start, end}] in seconds, found on a 10 ms RMS envelope.
function segments(wav, { threshold = 0.06, minGap = 0.08, minLen = 0.05 } = {}) {
  const win = Math.round(wav.rate * 0.01);
  const env = [];
  for (let i = 0; i + win <= wav.samples.length; i += win) {
    let s = 0;
    for (let k = 0; k < win; k++) s += wav.samples[i + k] ** 2;
    env.push(Math.sqrt(s / win));
  }
  const peak = Math.max(...env);
  const thr = peak * threshold;
  const segs = [];
  let start = -1;
  let quiet = 0;
  for (let i = 0; i < env.length; i++) {
    if (env[i] >= thr) {
      if (start < 0) start = i;
      quiet = 0;
    } else if (start >= 0) {
      quiet++;
      if (quiet * 0.01 >= minGap) {
        const end = i - quiet + 1;
        if ((end - start) * 0.01 >= minLen) segs.push({ start: start * 0.01, end: end * 0.01 });
        start = -1;
        quiet = 0;
      }
    }
  }
  if (start >= 0) segs.push({ start: start * 0.01, end: env.length * 0.01 });
  return segs.map((s) => {
    let p = 0;
    for (let i = Math.floor(s.start * 100); i < Math.ceil(s.end * 100); i++) p = Math.max(p, env[i] || 0);
    return { ...s, len: +(s.end - s.start).toFixed(2), peak: +(p / peak).toFixed(2) };
  });
}

/// Cuts [start, end] seconds, resamples to [rate], normalises to [gain] peak,
/// and applies short fades so the clip never clicks.
function clip(wav, start, end, { rate = 22050, gain = 0.9, fadeIn = 0.006, fadeOut = 0.04 } = {}) {
  const a = Math.max(0, Math.floor(start * wav.rate));
  const b = Math.min(wav.samples.length, Math.ceil(end * wav.rate));
  const src = wav.samples.subarray(a, b);
  const ratio = wav.rate / rate;
  const n = Math.floor(src.length / ratio);
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    // Box-filtered decimation keeps it free of the worst aliasing.
    const from = Math.floor(i * ratio);
    const to = Math.min(src.length, Math.floor((i + 1) * ratio));
    let s = 0;
    for (let k = from; k < to; k++) s += src[k];
    out[i] = s / Math.max(1, to - from);
  }
  let peak = 1e-9;
  for (const v of out) peak = Math.max(peak, Math.abs(v));
  const fi = Math.round(fadeIn * rate);
  const fo = Math.round(fadeOut * rate);
  for (let i = 0; i < n; i++) {
    let g = gain / peak;
    if (i < fi) g *= i / fi;
    if (i > n - fo) g *= (n - i) / fo;
    out[i] *= g;
  }
  return { rate, samples: out };
}

function writeWav(file, wav) {
  const n = wav.samples.length;
  const buf = Buffer.alloc(44 + n * 2);
  buf.write('RIFF', 0); buf.writeUInt32LE(36 + n * 2, 4); buf.write('WAVE', 8);
  buf.write('fmt ', 12); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(1, 22); buf.writeUInt32LE(wav.rate, 24); buf.writeUInt32LE(wav.rate * 2, 28);
  buf.writeUInt16LE(2, 32); buf.writeUInt16LE(16, 34);
  buf.write('data', 36); buf.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const v = Math.max(-1, Math.min(1, wav.samples[i]));
    buf.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  fs.writeFileSync(file, buf);
}

module.exports = { readWav, segments, clip, writeWav };
