// Procedural audio generator for IRONCLAD // MARK VII.
// Run: $FREEBUFF_BUN tools/gen_audio.js
// Produces original music and sound effects as 16-bit PCM WAV files.
import { writeFileSync, mkdirSync } from "fs";

const SR = 44100;
const OUT = new URL("../assets/audio/", import.meta.url).pathname;
mkdirSync(OUT, { recursive: true });

const TAU = Math.PI * 2;
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const lerp = (a, b, t) => a + (b - a) * t;
const rand = (() => {
  let s = 0x12345678;
  return () => {
    s ^= s << 13; s ^= s >>> 17; s ^= s << 5;
    return ((s >>> 0) / 4294967296) * 2 - 1;
  };
})();

function noiseBuffer(dur) {
  const b = new Float32Array(Math.ceil(dur * SR));
  for (let i = 0; i < b.length; i++) b[i] = rand();
  return b;
}

function normalize(data, peak = 0.86, drive = 1.0) {
  let max = 0;
  for (let i = 0; i < data.length; i++) max = Math.max(max, Math.abs(data[i]));
  if (max < 1e-6) return;
  const g = peak / max;
  for (let i = 0; i < data.length; i++) {
    data[i] = Math.tanh(data[i] * g * drive) * peak;
  }
}

function writeWav(name, channels) {
  const n = channels[0].length;
  const nc = channels.length;
  const bytes = 44 + n * nc * 2;
  const buf = Buffer.alloc(bytes);
  buf.write("RIFF", 0); buf.writeUInt32LE(bytes - 8, 4); buf.write("WAVE", 8);
  buf.write("fmt ", 12); buf.writeUInt32LE(16, 16); buf.writeUInt16LE(1, 20);
  buf.writeUInt16LE(nc, 22); buf.writeUInt32LE(SR, 24);
  buf.writeUInt32LE(SR * nc * 2, 28); buf.writeUInt16LE(nc * 2, 32);
  buf.writeUInt16LE(16, 34); buf.write("data", 36); buf.writeUInt32LE(n * nc * 2, 40);
  let o = 44;
  for (let i = 0; i < n; i++) {
    for (let c = 0; c < nc; c++) {
      const v = clamp(channels[c][i] || 0, -1, 1);
      buf.writeInt16LE(Math.round(v * 32767), o); o += 2;
    }
  }
  writeFileSync(OUT + name, buf);
  console.log(name.padEnd(22), (bytes / 1024).toFixed(0) + " KB", (n / SR).toFixed(2) + "s");
}

// Crossfade the tail into the head so a loop wraps without a click.
function seamless(data, fadeSec = 0.08) {
  const fade = Math.floor(fadeSec * SR);
  const n = data.length - fade;
  const out = new Float32Array(n);
  out.set(data.subarray(0, n));
  for (let i = 0; i < fade; i++) {
    const t = i / fade;
    const a = Math.cos(t * Math.PI * 0.5), b = Math.sin(t * Math.PI * 0.5);
    // blend tail (at n + i) back into head
    out[i] = data[i] * b + data[n + i] * a;
  }
  return out;
}

function lowpass(data, cutoff, res = 0.0) {
  const out = new Float32Array(data.length);
  let y1 = 0, y2 = 0;
  const w = clamp(cutoff / SR, 0.001, 0.49) * TAU;
  const a = Math.exp(-w);
  for (let i = 0; i < data.length; i++) {
    y1 = data[i] * (1 - a) + y1 * a;
    // gentle 2-pole for steeper slope
    y2 = y1 * (1 - a) + y2 * a;
    out[i] = lerp(y1, y2, 0.65) * (1 + res);
  }
  return out;
}

function highpass(data, cutoff) {
  const lp = lowpass(data, cutoff);
  const out = new Float32Array(data.length);
  for (let i = 0; i < data.length; i++) out[i] = data[i] - lp[i];
  return out;
}

function sweepSfx(name, o) {
  const dur = o.dur;
  const n = Math.ceil(dur * SR);
  const d = new Float32Array(n);
  let ph = 0;
  const nz = noiseBuffer(dur);
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const p = t / dur;
    const f0 = o.f0, f1 = o.f1;
    const f = f0 * Math.pow(f1 / f0, Math.min(1, p * (o.sweepRate || 1.4)));
    ph += TAU * f / SR;
    let env = Math.exp(-p * (o.decay || 4.0));
    if (o.attack) env *= Math.min(1, t / o.attack);
    let v = 0;
    if (o.saw) v += ((ph / TAU) % 1) * 2 - 1; else v += Math.sin(ph);
    if (o.harm) v += 0.4 * Math.sin(ph * 2.01 + 0.4);
    if (o.sub) v += o.sub * Math.sin(TAU * lerp(o.sub0 || f, o.sub1 || 42, p) * t);
    if (o.noise) v += nz[i] * o.noise * Math.exp(-p * (o.noiseDecay || 9));
    d[i] = v * env * (o.gain || 1);
  }
  if (o.lp) { const l = lowpass(d, o.lp); d.set(l); }
  normalize(d, o.peak || 0.86, o.drive || 1.15);
  writeWav(name, [d]);
}

// ---------------------------------------------------------------- SFX
sweepSfx("repulsor.wav", { dur: 0.30, f0: 1900, f1: 240, sweepRate: 2.0, decay: 5.2, attack: 0.002, saw: true, harm: 0.8, sub: 0.55, sub0: 120, sub1: 48, noise: 0.85, noiseDecay: 22, gain: 0.55, peak: 0.82 });
sweepSfx("enemy_shot.wav", { dur: 0.34, f0: 820, f1: 140, sweepRate: 1.5, decay: 4.4, attack: 0.004, saw: true, harm: 0.5, sub: 0.5, sub0: 90, sub1: 38, noise: 0.35, noiseDecay: 14, gain: 0.6, peak: 0.75, lp: 3200 });
sweepSfx("hit.wav", { dur: 0.16, f0: 2400, f1: 1700, sweepRate: 3.0, decay: 8.5, attack: 0.001, saw: false, harm: 1.0, noise: 0.7, noiseDecay: 28, gain: 0.5, peak: 0.7 });
sweepSfx("lock.wav", { dur: 0.18, f0: 1250, f1: 1900, sweepRate: 2.4, decay: 3.4, attack: 0.001, saw: false, harm: 0.6, gain: 0.5, peak: 0.62 });
sweepSfx("crash.wav", { dur: 0.52, f0: 260, f1: 70, sweepRate: 1.3, decay: 5.5, attack: 0.002, saw: true, harm: 0.7, sub: 0.8, sub0: 90, sub1: 38, noise: 0.9, noiseDecay: 9, gain: 0.5, peak: 0.8, lp: 2400 });
sweepSfx("hurt.wav", { dur: 0.38, f0: 420, f1: 116, sweepRate: 1.4, decay: 5.0, attack: 0.002, saw: true, harm: 0.5, sub: 0.7, sub0: 120, sub1: 44, noise: 0.8, noiseDecay: 16, gain: 0.55, peak: 0.82, lp: 2600 });
sweepSfx("radio.wav", { dur: 0.16, f0: 980, f1: 1450, sweepRate: 3.0, decay: 5.0, attack: 0.002, noise: 0.45, noiseDecay: 20, gain: 0.45, peak: 0.52, lp: 4200 });
sweepSfx("ui_click.wav", { dur: 0.08, f0: 1650, f1: 900, sweepRate: 2.2, decay: 10, attack: 0.001, noise: 0.35, noiseDecay: 35, gain: 0.45, peak: 0.55 });
sweepSfx("ui_hover.wav", { dur: 0.06, f0: 900, f1: 1150, sweepRate: 2.0, decay: 9, attack: 0.001, gain: 0.28, peak: 0.32 });

// missile launch: whoosh + punch
{
  const dur = 1.05, n = Math.ceil(dur * SR), d = new Float32Array(n);
  const nz = noiseBuffer(dur);
  let lp = 0, ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR, p = t / dur;
    // band-ish noise whose cutoff sweeps up then down
    const cut = p < 0.25 ? lerp(0.04, 0.35, p / 0.25) : lerp(0.35, 0.03, (p - 0.25) / 0.75);
    lp += (nz[i] - lp) * cut;
    const env = Math.min(1, t / 0.015) * Math.exp(-p * 3.0);
    ph += TAU * lerp(120, 42, p) / SR;
    d[i] = (lp * 2.6 + Math.sin(ph) * 0.8 * Math.exp(-p * 5)) * env;
  }
  normalize(d, 0.8, 1.1); writeWav("missile_launch.wav", [d]);
}

// explosion: boom with crackle and long rumble
function explosion(name, dur, size, peak) {
  const n = Math.ceil(dur * SR), d = new Float32Array(n), nz = noiseBuffer(dur);
  let ph = 0, brown = 0, crack = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR, p = t / dur;
    brown = (brown + nz[i] * 0.08) * 0.985;
    ph += TAU * (size * lerp(115, 27, Math.pow(p, 0.45))) / SR;
    if (i % 431 === 0) crack = rand() * Math.exp(-p * 4);
    const env = Math.min(1, t / 0.004) * Math.exp(-p * 3.2);
    const boom = Math.sin(ph) * Math.exp(-p * 2.4) * 1.15 + brown * 2.4 * Math.exp(-p * 2.1);
    const crackle = nz[i] * crack * 2.2;
    const hiss = nz[i] * 0.35 * Math.exp(-p * 11);
    d[i] = (boom + crackle + hiss) * env;
  }
  const l = lowpass(d, 3400, 0.15); d.set(l);
  normalize(d, peak, 1.25); writeWav(name, [d]);
}
explosion("explosion.wav", 1.85, 1.0, 0.9);
explosion("explosion_small.wav", 1.1, 1.45, 0.78);

// beam charge: rising hum
{
  const dur = 1.4, n = Math.ceil(dur * SR), d = new Float32Array(n), nz = noiseBuffer(dur);
  let ph = 0, ph2 = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR, p = t / dur;
    const f = 70 * Math.pow(11, p);
    ph += TAU * f / SR; ph2 += TAU * f * 1.503 / SR;
    const trem = 0.72 + 0.28 * Math.sin(TAU * lerp(5, 28, p) * t);
    const saw = ((ph / TAU) % 1) * 2 - 1;
    const env = Math.min(1, t / 0.05) * Math.min(1, (dur - t) / 0.08) * (0.35 + 0.65 * p);
    d[i] = (saw * 0.5 + Math.sin(ph2) * 0.38 + nz[i] * 0.18 * p) * trem * env;
  }
  d.set(lowpass(d, 4200, 0.2)); normalize(d, 0.75, 1.1); writeWav("unibeam_charge.wav", [d]);
}

// beam start: punchy discharge
sweepSfx("unibeam_fire.wav", { dur: 0.75, f0: 260, f1: 52, sweepRate: 0.7, decay: 3.0, attack: 0.002, saw: true, harm: 0.9, sub: 1.0, sub0: 95, sub1: 34, noise: 1.15, noiseDecay: 5, gain: 0.6, peak: 0.9, lp: 3600 });

// beam loop: roaring beam, seamless 1.4s
{
  const dur = 1.4, extra = 0.12, n = Math.ceil((dur + extra) * SR), d = new Float32Array(n), nz = noiseBuffer(dur + extra);
  let p1 = 0, p2 = 0, p3 = 0, nb = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const wob = 1 + 0.012 * Math.sin(TAU * 6 * t);
    p1 += TAU * 88 * wob / SR; p2 += TAU * 176.5 * wob / SR; p3 += TAU * 265 * wob / SR;
    nb += (nz[i] - nb) * 0.22;
    const s1 = Math.sin(p1) * 0.5 + (((p2 / TAU) % 1) * 2 - 1) * 0.28 + Math.sin(p3) * 0.16;
    const growl = 0.72 + 0.28 * Math.sin(TAU * 31 * t) * Math.sin(TAU * 4.0 * t);
    d[i] = (s1 * 0.75 + nb * 0.6) * growl;
  }
  const lp = lowpass(d, 5200, 0.28);
  normalize(lp, 0.72, 1.15); writeWav("beam_loop.wav", [seamless(lp, 0.12)]);
}

// thruster loop: jet rumble, seamless 2.4s
{
  const dur = 2.4, extra = 0.15, n = Math.ceil((dur + extra) * SR), d = new Float32Array(n), nz = noiseBuffer(dur + extra);
  let lp = 0, bp = 0, ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    lp += (nz[i] - lp) * 0.085;
    bp += (nz[i] - bp) * 0.012;
    ph += TAU * 52 / SR;
    const flut = 0.85 + 0.15 * Math.sin(TAU * 13 * t + 0.6);
    d[i] = (lp * 2.2 + bp * 3.0 + Math.sin(ph) * 0.28) * flut;
  }
  const l = lowpass(d, 1500, 0.18);
  normalize(l, 0.62, 1.05); writeWav("thruster_loop.wav", [seamless(l, 0.15)]);
}

// boost start: ignition roar
{
  const dur = 1.1, n = Math.ceil(dur * SR), d = new Float32Array(n), nz = noiseBuffer(dur);
  let lp = 0, ph = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR, p = t / dur;
    const cut = p < 0.18 ? lerp(0.02, 0.4, p / 0.18) : lerp(0.4, 0.04, (p - 0.18) / 0.82);
    lp += (nz[i] - lp) * cut;
    ph += TAU * lerp(160, 38, Math.min(1, p * 1.6)) / SR;
    const env = Math.min(1, t / 0.01) * Math.exp(-p * 2.2);
    d[i] = (lp * 2.8 + Math.sin(ph) * 1.0 * Math.exp(-p * 3)) * env;
  }
  normalize(d, 0.86, 1.2); writeWav("boost_start.wav", [d]);
}

// gate pass: bright rising chime
{
  const dur = 1.2, n = Math.ceil(dur * SR), d = new Float32Array(n);
  const notes = [587.33, 880.0, 1174.66, 1396.91, 1760.0];
  notes.forEach((f, k) => {
    const start = k * 0.055;
    let ph = 0;
    for (let i = Math.floor(start * SR); i < n; i++) {
      const t = i / SR - start;
      ph += TAU * f / SR;
      const env = Math.min(1, t / 0.008) * Math.exp(-t * 3.6);
      d[i] += (Math.sin(ph) + 0.35 * Math.sin(ph * 2.01)) * env * 0.26;
    }
  });
  // airy sparkle tail
  const nz = noiseBuffer(dur);
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    d[i] += nz[i] * 0.08 * Math.exp(-t * 5) * (0.5 + 0.5 * Math.sin(TAU * 22 * t));
  }
  normalize(d, 0.74, 1.0); writeWav("gate.wav", [d]);
}

// alarm: two-tone alert
{
  const dur = 1.05, n = Math.ceil(dur * SR), d = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const seg = Math.floor(t / 0.26) % 2;
    const f = seg === 0 ? 740 : 554;
    const within = t % 0.26;
    const env = Math.min(1, within / 0.015) * Math.min(1, (0.26 - within) / 0.04) * Math.min(1, (dur - t) / 0.12);
    let ph = (t * f) % 1;
    const saw = ph * 2 - 1;
    d[i] = (saw * 0.5 + Math.sin(TAU * t * f) * 0.55 + Math.sin(TAU * t * f * 2) * 0.18) * env;
  }
  d.set(lowpass(d, 3600, 0.1)); normalize(d, 0.68, 1.1); writeWav("alarm.wav", [d]);
}

// victory sting
{
  const dur = 3.4, n = Math.ceil(dur * SR), L = new Float32Array(n), R = new Float32Array(n);
  const chord = [146.83, 220.0, 293.66, 369.99, 440.0, 587.33, 739.99]; // D major spread
  chord.forEach((f, k) => {
    for (let i = 0; i < n; i++) {
      const t = i / SR;
      const delay = k * 0.07;
      if (t < delay) continue;
      const tt = t - delay;
      const env = Math.min(1, tt / 0.04) * Math.exp(-tt * 1.25) * Math.min(1, (dur - t) / 0.25);
      const saw = ((f * tt) % 1) * 2 - 1;
      const v = (saw * 0.22 + Math.sin(TAU * f * tt) * 0.34 + Math.sin(TAU * f * 2 * tt) * 0.1) * env * 0.34;
      L[i] += v * (0.8 + 0.2 * Math.sin(k));
      R[i] += v * (0.8 - 0.2 * Math.sin(k));
    }
  });
  // low impact + rising sparkle
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const boom = Math.sin(TAU * lerp(90, 42, Math.min(1, t * 2)) * t) * Math.exp(-t * 4.5) * 0.55;
    L[i] += boom; R[i] += boom;
  }
  normalize(L, 0.82, 1.0); normalize(R, 0.82, 1.0); writeWav("victory.wav", [L, R]);
}

// game over sting
{
  const dur = 2.8, n = Math.ceil(dur * SR), L = new Float32Array(n), R = new Float32Array(n);
  const chord = [73.42, 110.0, 146.83, 174.61, 220.0]; // D minor dark
  chord.forEach((f, k) => {
    for (let i = 0; i < n; i++) {
      const t = i / SR;
      const env = Math.min(1, t / 0.15) * Math.exp(-t * 1.05) * Math.min(1, (dur - t) / 0.4);
      const det = 1 + (k % 2 ? 0.002 : -0.002);
      const saw = ((f * det * t) % 1) * 2 - 1;
      const v = (saw * 0.3 + Math.sin(TAU * f * t) * 0.35) * env * 0.3;
      L[i] += v * 0.85; R[i] += v * 1.15 * 0.85;
    }
  });
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const boom = Math.sin(TAU * lerp(70, 27, Math.min(1, t)) * t) * Math.exp(-t * 2.2) * 0.85;
    L[i] += boom; R[i] += boom;
  }
  normalize(L, 0.8, 1.0); normalize(R, 0.8, 1.0); writeWav("gameover.wav", [L, R]);
}

// ---------------------------------------------------------------- music
// Cinematic synth score: 108 BPM, 16 bars, D minor: Dm - Bb - F - C.
{
  const bpm = 108, beat = 60 / bpm, bars = 16, dur = bars * 4 * beat; // 35.56s
  const extra = 0.12, n = Math.ceil((dur + extra) * SR);
  const L = new Float32Array(n), R = new Float32Array(n);
  const chordBars = [
    [73.42, 87.31, 110.0],   // Dm (D2 F2 A2)
    [58.27, 73.42, 87.31],   // Bb (Bb1 D2 F2)
    [43.65, 65.41, 87.31],   // F  (F1 C2 F2) -- widened for brightness
    [65.41, 82.41, 98.0],    // C  (C2 E2 G2)
  ];
  // bring F up so it does not sound muddy
  chordBars[2] = [65.41, 87.31, 110.0]; // F2 F3 A3-ish top
  const padCut = 1600;

  function addPad() {
    for (let bar = 0; bar < bars; bar++) {
      const chord = chordBars[bar % 4];
      const start = bar * 4 * beat, len = 4 * beat;
      for (let voice = 0; voice < 3; voice++) {
        const baseF = chord[voice] * 2; // one octave up for pad
        for (let ch = 0; ch < 2; ch++) {
          const det = ch === 0 ? 1 - 0.004 : 1 + 0.004;
          let ph = (voice * 0.31 + ch * 0.17);
          let lpL = 0, lpR = 0;
          const s0 = Math.floor(start * SR), s1 = Math.min(n, Math.floor((start + len + 0.45) * SR));
          for (let i = s0; i < s1; i++) {
            const t = i / SR - start;
            const env = Math.min(1, t / 0.32) * (t > len ? Math.max(0, 1 - (t - len) / 0.45) : 1);
            ph += (baseF * det) / SR * 2;
            const frac = ph % 1;
            const tri = 1 - 4 * Math.abs(frac - 0.5);
            const saw = frac * 2 - 1;
            const raw = (saw * 0.24 + tri * 0.76) * env;
            const a = 1 - Math.exp(-TAU * (padCut + (ch ? 120 : 0)) / SR);
            if (ch === 0) { lpL += (raw - lpL) * a; L[i] += lpL * 0.1; }
            else { lpR += (raw - lpR) * a; R[i] += lpR * 0.1; }
          }
        }
      }
    }
  }

  function addBass() {
    for (let bar = 0; bar < bars; bar++) {
      const root = chordBars[bar % 4][0] / 2; // low octave (36-36.7-32.7-32.7 Hz)
      const f = root < 40 ? root * 2 : root; // keep audible on small speakers
      for (let step = 0; step < 8; step++) {
        const start = bar * 4 * beat + step * beat * 0.5;
        const len = beat * 0.46;
        const mul = step === 3 || step === 7 ? 1.5 : 1.0;
        let ph = 0, lp = 0;
        const s0 = Math.floor(start * SR), s1 = Math.min(n, Math.floor((start + len) * SR));
        for (let i = s0; i < s1; i++) {
          const t = i / SR - start;
          const p = t / len;
          const env = Math.min(1, t / 0.012) * Math.pow(1 - p, 1.4);
          ph += TAU * f * mul / SR;
          const saw = ((ph / TAU) % 1) * 2 - 1;
          const raw = Math.sin(ph) * 0.72 + saw * 0.3;
          lp += (raw - lp) * 0.085;
          const v = (lp + Math.sin(ph) * 0.25) * env * 0.42;
          L[i] += v; R[i] += v;
        }
      }
    }
  }

  // plucky 16th arpeggio with ping-pong delay
  function addArp() {
    const arpDelayL = Math.floor(beat * 0.75 * SR), arpDelayR = Math.floor(beat * 1.0 * SR);
    const tmpL = new Float32Array(n), tmpR = new Float32Array(n);
    const pattern = [0, 1, 2, 1, 0, 2, 1, 2, 0, 1, 2, 1, 2, 0, 1, 2];
    for (let bar = 0; bar < bars; bar++) {
      const chord = chordBars[bar % 4];
      for (let s = 0; s < 16; s++) {
        const start = bar * 4 * beat + s * beat * 0.25;
        if (bar < 2 && s % 2 === 1) continue; // intro breathe
        if (bar === 15 && s > 12) continue;   // riser space at loop point
        let f = chord[pattern[s]] * 4;
        if (bar >= 8) f *= (s % 8 >= 4) ? 2 : 1; // lift in second half
        const s0 = Math.floor(start * SR), s1 = Math.min(n, Math.floor((start + 0.42) * SR));
        let ph = 0;
        for (let i = s0; i < s1; i++) {
          const t = i / SR - start;
          ph += TAU * f / SR;
          const env = Math.min(1, t / 0.004) * Math.exp(-t * 9.5);
          const v = (Math.sin(ph) * 0.6 + Math.sin(ph * 2.0) * 0.22 + Math.sin(ph * 3.0) * 0.08) * env * 0.22;
          if (s % 2 === 0) tmpL[i] += v * 0.8; else tmpR[i] += v * 0.8;
          tmpL[i] += v * 0.2; tmpR[i] += v * 0.2;
        }
      }
    }
    for (let i = 0; i < n; i++) {
      let l = tmpL[i], r = tmpR[i];
      if (i >= arpDelayL) { const d = tmpL[i - arpDelayL] * 0.42; l += d * 0.5; r += d * 0.5; }
      if (i >= arpDelayR) { const d = tmpR[i - arpDelayR] * 0.34; l += d * 0.5; r += d * 0.5; }
      L[i] += l; R[i] += r;
    }
  }

  function addDrums() {
    const nz = noiseBuffer(dur + extra);
    // kick on beats 1 & 3 (plus pickups)
    for (let bar = 0; bar < bars; bar++) {
      for (let beatIdx = 0; beatIdx < 4; beatIdx++) {
        if (bar < 2 && beatIdx % 2 === 1) continue;
        if (beatIdx === 0 || beatIdx === 2 || (bar >= 8 && beatIdx === 3 && bar % 2 === 1)) {
          const start = bar * 4 * beat + beatIdx * beat;
          const s0 = Math.floor(start * SR), s1 = Math.min(n, Math.floor((start + 0.42) * SR));
          let ph = 0;
          for (let i = s0; i < s1; i++) {
            const t = i / SR - start;
            const f = 42 + 110 * Math.exp(-t * 32);
            ph += TAU * f / SR;
            const env = Math.exp(-t * 10.5) * Math.min(1, t / 0.002);
            const v = (Math.sin(ph) * 0.95 + nz[i] * 0.12 * Math.exp(-t * 80)) * env * 0.62;
            L[i] += v; R[i] += v;
          }
        }
        // snare on beats 2 & 4
        if ((beatIdx === 1 || beatIdx === 3) && bar >= 2) {
          const start = bar * 4 * beat + beatIdx * beat;
          const s0 = Math.floor(start * SR), s1 = Math.min(n, Math.floor((start + 0.26) * SR));
          let ph = 0, hp = 0, prev = 0;
          for (let i = s0; i < s1; i++) {
            const t = i / SR - start;
            const env = Math.exp(-t * 19) * Math.min(1, t / 0.002);
            hp = 0.72 * (hp + nz[i] - prev); prev = nz[i];
            ph += TAU * 185 / SR;
            const v = (hp * 0.55 + Math.sin(ph) * 0.35 * Math.exp(-t * 28)) * env * 0.42;
            L[i] += v * 0.95; R[i] += v * 1.05;
          }
        }
        // hats on 8ths, open hat accents
        if (bar >= 4) {
          for (let h = 0; h < 2; h++) {
            const start = bar * 4 * beat + (beatIdx + h * 0.5) * beat;
            const s0 = Math.floor(start * SR), s1 = Math.min(n, Math.floor((start + 0.09) * SR));
            let prev = 0, hp = 0;
            for (let i = s0; i < s1; i++) {
              const t = i / SR - start;
              hp = 0.9 * (hp + nz[i] - prev); prev = nz[i];
              const v = hp * Math.exp(-t * (h ? 70 : 45)) * (h ? 0.11 : 0.075);
              L[i] += v * (h ? 1.2 : 0.85); R[i] += v * (h ? 0.85 : 1.2);
            }
          }
        }
      }
    }
    // riser / sweep into the loop point
    {
      const start = dur - beat * 2, s0 = Math.floor(start * SR), s1 = n;
      let prev = 0, hp = 0;
      for (let i = s0; i < s1; i++) {
        const p = (i - s0) / (s1 - s0);
        hp = 0.93 * (hp + (rand() - prev) * 1.5); prev = rand();
        const v = hp * Math.pow(p, 2.2) * 0.3;
        L[i] += v * (1 - p * 0.5); R[i] += v * (0.5 + p * 0.5);
      }
    }
  }

  addPad(); addBass(); addArp(); addDrums();

  // gentle glue: high-pass rumble + soft clip + normalize
  for (let i = 0; i < n; i++) {
    L[i] = Math.tanh(L[i] * 1.45) * 0.8;
    R[i] = Math.tanh(R[i] * 1.45) * 0.8;
  }
  // normalize the pair together
  let max = 0;
  for (let i = 0; i < n; i++) max = Math.max(max, Math.abs(L[i]), Math.abs(R[i]));
  const g = 0.86 / (max || 1);
  for (let i = 0; i < n; i++) { L[i] *= g; R[i] *= g; }
  const loopL = seamless(L, 0.12), loopR = seamless(R, 0.12);
  writeWav("music_loop.wav", [loopL, loopR]);
}

console.log("Audio generation complete.");
