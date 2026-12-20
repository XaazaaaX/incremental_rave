// Zeigt den Lautstärkeverlauf (je Sechzehntel, in dB) rund um Aufbau und Einschlag aus rec_drop.wav.
// Löcher oder Sprünge am Anfang des Aufbaus hört man als Ruckeln.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const b = readFileSync(join(process.env.APPDATA, 'Godot/app_userdata/Ernteglück/rec_drop.wav'));
let p = 12, ch = 2, sr = 44100;
while (b.toString('latin1', p, p + 4) !== 'data') { if (b.toString('latin1', p, p + 4) === 'fmt ') { ch = b.readUInt16LE(p + 10); sr = b.readUInt32LE(p + 12); } p += 8 + b.readUInt32LE(p + 4); }
const n = Math.floor((b.length - p - 8) / 2 / ch), d = new Float32Array(n);
for (let i = 0; i < n; i++) d[i] = b.readInt16LE(p + 8 + i * ch * 2) / 32768;
const S = 4272 / 44100 * sr, rms = (a, z) => { let s = 0; for (let i = Math.max(0, Math.floor(a)); i < z && i < n; i++) s += d[i] * d[i]; return 10 * Math.log10(s / (z - a) + 1e-9); };
let q = [1e9, 0]; for (let t = 3 * sr; t < n - 3 * sr; t += 400) { const s = rms(t, t + 0.18 * sr); if (s < q[0]) q = [s, t]; }
let hit = Math.floor(q[1] + 0.15 * sr); while (hit < n && Math.abs(d[hit]) < 0.6) hit++;
for (const [name, from, to] of [['vor dem Aufbau', -48, -32], ['Aufbau Takt 1', -32, -16], ['Aufbau Takt 2', -16, 0], ['Drop Takt 1', 0, 16], ['Drop Takt 4 Ende', 48, 64], ['danach', 64, 80]])
  console.log(name.padEnd(17), Array.from({ length: to - from }, (_, i) => rms(hit + (from + i) * S, hit + (from + i + 1) * S).toFixed(0)).join(' '));
let prev = 0, jumps = 0; for (let i = hit - 40 * S | 0; i < hit - 30 * S; i++) { if (Math.abs(d[i] - prev) > 0.5) jumps++; prev = d[i]; }
console.log('Sprünge im Signal beim Umschalten auf den Aufbau:', jumps);
