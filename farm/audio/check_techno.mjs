// Prüft in der Aufnahme von "Ernteglueck.exe --audio-driver Dummy -- --audio", ob die Hi-Hats der Sichel
// samplegenau im Beat sitzen: Versatz von Beat und Hi-Hats gegenüber den Originaldateien vergleichen.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const here = new URL('.', import.meta.url), STEP = 4272, BAR = STEP * 16, LOOP = BAR * 16;
function wav(path) { // Summe aller Kanäle
  const b = readFileSync(path); let p = 12, ch = 2, sr = 0;
  for (;;) {
    const id = b.toString('latin1', p, p + 4), n = b.readUInt32LE(p + 4);
    if (id === 'fmt ') { ch = b.readUInt16LE(p + 10); sr = b.readUInt32LE(p + 12); }
    if (id === 'data') { const d = new Float32Array(Math.floor(Math.min(n, b.length - p - 8) / 2 / ch)); for (let i = 0; i < d.length; i++) for (let c = 0; c < ch; c++) d[i] += b.readInt16LE(p + 8 + (i * ch + c) * 2) / 32768; return { d, sr }; }
    p += 8 + n + (n & 1);
  }
}
const rec = wav(join(process.env.APPDATA, 'Godot/app_userdata/Ernteglück/rec_techno.wav'));
const beat = wav(new URL('techno_kick.wav', here)).d;
const CUTS = 6, hats = new Float32Array(LOOP); // Teststand: 6 Schnitte je Takt
for (let i = 0; i < CUTS; i++) { const h = wav(new URL(`techno_cut${i}.wav`, here)).d; for (let k = 0; k < LOOP; k++) hats[k] += h[k % BAR]; }
// Alles auf 44,1 kHz und 0,5-ms-Hüllkurven bringen
const env = (d, sr, high) => {
  const hop = sr / 2000, n = Math.floor(d.length / hop), e = new Float32Array(n); let lp = 0, a = 1 - Math.exp(-2 * Math.PI * (high ? 7000 : 150) / sr), lp2 = 0;
  for (let i = 0; i < n * hop - 1; i++) { lp += a * (d[i] - lp); lp2 += a * ((high ? d[i] - lp : lp) - lp2); const v = high ? d[i] - lp - lp2 : lp2; e[Math.min(n - 1, Math.floor(i / hop))] += v * v; }
  const r = e.map(Math.sqrt); return r.map((v, i) => i ? Math.max(0, v - r[i - 1]) : 0);
};
function lag(a, b, from, to) { // Versatz in Hüllkurvenschritten mit der höchsten Übereinstimmung
  let best = [-1, 0];
  for (let o = from; o < to; o++) { let s = 0; for (let i = 0; i < a.length; i++) s += a[i] * b[(i + o + b.length * 4) % b.length]; if (s > best[0]) best = [s, o]; }
  return best[1];
}
const part = rec.d.subarray(rec.sr * 2, rec.sr * 12);
const lb = lag(env(part, rec.sr, false), env(beat, 44100, false), 0, Math.floor(LOOP / 44100 * 2000));
const lh = lag(env(part, rec.sr, true), env(hats, 44100, true), 0, Math.floor(BAR / 44100 * 2000));
const Q = STEP * 4 / 44100 * 2000, off = ((lh - lb) % Q + 1.5 * Q) % Q - Q / 2; // Abstand zum nächsten Viertel
console.log(`Hi-Hats der Sichel gegenüber der Bassdrum: ${(off / 2).toFixed(1)} ms Versatz`);
const rms = 20 * Math.log10(Math.sqrt(part.reduce((s, v) => s + v * v, 0) / part.length));
console.log(`Lautheit der Aufnahme: ${rms.toFixed(1)} dB`);
