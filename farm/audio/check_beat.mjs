// Nur mit "--audio-driver Dummy" aufnehmen: der mischt in groben Blöcken, streut also stärker als echte Treiber.
// Misst, wie genau die Sichel auf der Musik liegt (Aufnahmen aus "Ernteglueck.exe -- --audio").
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const dir = join(process.env.APPDATA, 'Godot/app_userdata/Ernteglück');
const here = new URL('.', import.meta.url);
function wav(path, c = 0) {
  const b = readFileSync(path); let p = 12, sr = 0, ch = 0;
  while (p < b.length) {
    const id = b.toString('latin1', p, p + 4), n = b.readUInt32LE(p + 4);
    if (id === 'fmt ') { ch = b.readUInt16LE(p + 10); sr = b.readUInt32LE(p + 12); }
    if (id === 'data') { const len = Math.min(n, b.length - p - 8) / 2 / ch, d = new Float32Array(len); for (let i = 0; i < len; i++) d[i] = b.readInt16LE(p + 8 + (i * ch + c) * 2) / 32768; return { sr, d }; }
    p += 8 + n + (n & 1);
  }
}
// Hüllkurve der Anstiege in 1-ms-Schritten; hochpassgefiltert, damit nur Anschläge zählen
function onset({ sr, d }) {
  const n = Math.floor(d.length / sr * 1000), e = new Float32Array(n);
  for (let i = 0; i < n; i++) { let s = 0; const a = Math.floor(i * sr / 1000), z = Math.floor((i + 1) * sr / 1000); for (let j = Math.max(1, a); j < z; j++) s += (d[j] - d[j - 1]) ** 2; e[i] = Math.sqrt(s / (z - a)); }
  return e.map((v, i) => i < 8 ? 0 : Math.max(0, v - Math.max(...e.subarray(i - 8, i))));
}
const rec = join(dir, 'rec_lofi.wav'), left = wav(rec, 0), right = wav(rec, 1), music = onset(left), sfx = onset(right);
const level = x => (20 * Math.log10(Math.sqrt(x.d.reduce((a, v) => a + v * v, 0) / x.d.length) + 1e-9)).toFixed(1);
console.log(`Lautheit: Musik ${level(left)} dB, Geräusche ${level(right)} dB, Spitze ${left.d.reduce((a, v) => Math.max(a, Math.abs(v)), 0).toFixed(2)} / ${right.d.reduce((a, v) => Math.max(a, Math.abs(v)), 0).toFixed(2)}`);
const beat = onset(wav(new URL('beat.wav', here)));
// Stelle im Stück finden: Aufnahme gegen das Original verschieben
let best = -1, off = 0; const L = beat.length, W = 10000;
for (let o = 0; o < L; o++) { let s = 0; for (let i = 0; i < W; i += 1) if (music[i] > 0.002) s += music[i] * beat[(o + i) % L]; if (s > best) { best = s; off = o; } }
const step = 7200 / 44.1, grid = k => (k + (k % 2 ? 0.15 : 0)) * step;
const peak = Math.max(...sfx), hits = [];
for (let i = 1; i < sfx.length; i++) if (sfx[i] > peak * 0.12 && (!hits.length || i - hits.at(-1) > 90)) hits.push(i);
const dev = hits.map(h => { const t = h + off; let b = 1e9; const k0 = Math.floor(t / step); for (let k = k0 - 1; k <= k0 + 2; k++) { const x = t - grid(k); if (Math.abs(x) < Math.abs(b)) b = x; } return b; }).sort((a, b) => a - b);
const q = p => dev[Math.floor((dev.length - 1) * p)].toFixed(0);
console.log(`${hits.length} Anschläge, Abstand zum Takt in ms: Median ${q(0.5)}, 10 % ${q(0.1)}, 90 % ${q(0.9)}; Streuung ${(q(0.9) - q(0.1))} ms`);
