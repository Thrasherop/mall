#!/usr/bin/env node
// Composes and renders the mall's background music: soft electric piano, bass, a brushed shaker and a few vibraphone notes.
// Everything is computed here from sine waves and noise, so there is no recording or sample from anyone else in it.
//   node tools/make-music.mjs       (needs ffmpeg; writes site/shared/mall.mp3 and mall-music.json)
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process';
const RATE = 44100, BPM = 82, BARS = 24, beat = 60 / BPM, LEN = Math.round(BARS * 4 * beat * RATE), L = new Float64Array(LEN), R = new Float64Array(LEN);
let seed = 7; const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647), hz = (n) => 440 * 2 ** ((n - 69) / 12);
// Notes run over the end back to the start, so the loop has no seam.
const add = (at, secs, pan, fn) => { const s0 = Math.round(at * RATE), n = Math.round(secs * RATE), l = Math.cos((pan + 1) * Math.PI / 4), r = Math.sin((pan + 1) * Math.PI / 4); for (let i = 0; i < n; i++) { const v = fn(i / RATE, i / n), k = (s0 + i + LEN) % LEN; L[k] += v * l; R[k] += v * r; } };
const piano = (at, note, secs, vol) => { const f = hz(note), pan = (note - 62) / 40; add(at, secs + 1.2, pan, (t) => { const rel = t > secs ? Math.exp(-(t - secs) * 6) : 1, env = Math.min(1, t * 90) * Math.exp(-t * 1.15) * rel, trem = 1 + 0.12 * Math.sin(2 * Math.PI * 4.6 * t); return vol * env * trem * (Math.sin(2 * Math.PI * f * t + 1.1 * Math.exp(-t * 5) * Math.sin(2 * Math.PI * f * 14 * t) * 0.12 + 0.55 * Math.exp(-t * 2.5) * Math.sin(2 * Math.PI * f * t)) + 0.18 * Math.sin(4 * Math.PI * f * t) * Math.exp(-t * 3)); }); };
const bass = (at, note, secs, vol) => { const f = hz(note); add(at, secs + 0.15, 0, (t) => vol * Math.min(1, t * 60) * (t > secs ? Math.exp(-(t - secs) * 40) : Math.exp(-t * 0.9)) * (Math.sin(2 * Math.PI * f * t) + 0.28 * Math.sin(4 * Math.PI * f * t) * Math.exp(-t * 4))); };
const vibes = (at, note, vol) => { const f = hz(note); add(at, 3.4, 0.35, (t) => vol * Math.min(1, t * 220) * Math.exp(-t * 1.5) * (1 + 0.25 * Math.sin(2 * Math.PI * 5.2 * t)) * (Math.sin(2 * Math.PI * f * t) + 0.22 * Math.exp(-t * 7) * Math.sin(8 * Math.PI * f * t))); };
const brush = (at, vol, secs = 0.09) => { let a = 0, b = 0; add(at, secs, -0.3, (t, k) => { const x = rnd() * 2 - 1; a = 0.72 * a + 0.28 * x; b = x - a; return vol * b * Math.sin(Math.PI * Math.min(1, k * 3)) * (1 - k) ** 2; }); };

// Two-bar chords: [bass, notes above, scale for the melody]
const C = { F: [41, [57, 60, 64, 67]], Em: [40, [55, 59, 62, 66]], Dm: [38, [57, 60, 64, 65]], G: [43, [57, 59, 64, 65]], C: [36, [55, 59, 62, 64]], A: [45, [55, 58, 61, 64]], Bb: [46, [57, 60, 62, 65]], Am: [45, [55, 60, 64, 67]] };
const song = ['F', 'Em', 'Dm', 'G', 'C', 'A', 'Dm', 'G', 'F', 'Em', 'Am', 'Am', 'Dm', 'G', 'C', 'C', 'Bb', 'F', 'Bb', 'A', 'Dm', 'G', 'C', 'G'];
const tune = [72, 74, 76, 79, 81, 84]; let last = 2;
song.forEach((name, bar) => { const [low, notes] = C[name], t = bar * 4 * beat, sw = 0.06;
  for (const [b, len, v] of [[0, 1.4, 1], [1.5 + sw, 0.9, 0.7], [2.5 + sw, 1.3, 0.8]]) notes.forEach((n, i) => piano(t + b * beat + i * 0.012 + rnd() * 0.006, n, len * beat, 0.062 * v * (0.85 + rnd() * 0.3)));
  bass(t, low, 1.35 * beat, 0.2); bass(t + (1.5 + sw) * beat, low + 7, 0.4 * beat, 0.12); bass(t + 2 * beat, low, 1.2 * beat, 0.17); if (bar % 2) bass(t + (3.5 + sw) * beat, low + (bar % 4 === 1 ? 5 : 7), 0.4 * beat, 0.11);
  for (let i = 0; i < 8; i++) brush(t + (i / 2 + (i % 2 ? sw : 0)) * beat, i % 4 === 2 ? 0.05 : 0.024);
  const busy = bar % 4 === 3 ? 1 : bar % 8 < 4 ? 3 : 2; for (let i = 0; i < busy; i++) { const step = [0, 1.5 + sw, 3][i] + (rnd() < 0.3 ? 0.5 : 0); last = Math.max(0, Math.min(tune.length - 1, last + Math.round(rnd() * 3 - 1.5))); let n = tune[last]; if (name === 'A' && n === 72) n = 73; if (name === 'Bb' && n === 76) n = 74; vibes(t + step * beat, n, 0.05); }
});
// A little room: a few quiet echoes, wrapped round like the notes.
const out = [L, R].map((ch, c) => { const o = Float64Array.from(ch); for (const [ms, g] of [[43, 0.16], [71, 0.13], [113, 0.1], [167, 0.08], [241, 0.05], [337, 0.035]]) { const d = Math.round((ms + c * 9) * RATE / 1000); for (let i = 0; i < LEN; i++) o[i] += ch[(i - d + LEN) % LEN] * g; } let lp = 0; for (let k = 0; k < 2; k++) for (let i = 0; i < LEN; i++) { lp += 0.42 * (o[i] - lp); if (k) o[i] = lp; } return o; });
let peak = 0; for (const o of out) for (const v of o) peak = Math.max(peak, Math.abs(v));
// The file has half a second of the loop before and after itself: an mp3 may be shifted slightly, and this hides it.
const pad = RATE / 2, total = LEN + 2 * pad, pcm = Buffer.alloc(total * 4); for (let i = 0; i < total; i++) for (let c = 0; c < 2; c++) pcm.writeInt16LE(Math.round(out[c][(i - pad + LEN) % LEN] / peak * 0.8 * 32767), i * 4 + c * 2);
const dir = path.resolve(import.meta.dirname, '../site/shared'), mp3 = path.join(dir, 'mall.mp3');
execFileSync('ffmpeg', ['-loglevel', 'error', '-y', '-f', 's16le', '-ar', String(RATE), '-ac', '2', '-i', '-', '-c:a', 'libmp3lame', '-b:a', '80k', '-map_metadata', '-1', mp3], { input: pcm });
fs.writeFileSync(path.join(dir, 'mall-music.json'), JSON.stringify({ from: 0.25, to: +(0.25 + LEN / RATE).toFixed(6), volume: 0.35 }) + '\n');
console.log(`${(LEN / RATE).toFixed(1)} s loop, ${(fs.statSync(mp3).size / 1024).toFixed(0)} kB`);
