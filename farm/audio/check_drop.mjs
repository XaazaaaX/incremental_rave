// Misst in der Aufnahme von "Ernteglueck.exe --audio-driver Dummy -- --audio --drop", wie laut Spiel, Aufbau, Stille und Einschlag sind.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const b = readFileSync(join(process.env.APPDATA, 'Godot/app_userdata/Ernteglück/rec_drop.wav'));
let p = 12, ch = 2, sr = 44100;
while (b.toString('latin1', p, p + 4) !== 'data') { if (b.toString('latin1', p, p + 4) === 'fmt ') { ch = b.readUInt16LE(p + 10); sr = b.readUInt32LE(p + 12); } p += 8 + b.readUInt32LE(p + 4); }
const n = Math.floor((b.length - p - 8) / 2 / ch), d = new Float32Array(n); // nur links: dort liegt im Test die Musik
for (let i = 0; i < n; i++) d[i] = b.readInt16LE(p + 8 + i * ch * 2) / 32768;
const S = 4272 / 44100, db = (a, z) => { let s = 0, pk = 0; const i0 = Math.floor(a * sr), i1 = Math.min(n, Math.floor(z * sr)); for (let i = i0; i < i1; i++) { s += d[i] * d[i]; pk = Math.max(pk, Math.abs(d[i])); } return `${(10 * Math.log10(s / (i1 - i0) + 1e-12)).toFixed(1)} dB (Spitze ${pk.toFixed(2)})`; };
// leiseste 0,25 s suchen, danach der erste laute Moment = Einschlag
let q = [1e9, 0]; for (let t = 3; t < n / sr - 3; t += 0.01) { let s = 0; for (let i = Math.floor(t * sr); i < (t + 0.25) * sr; i++) s += d[i] * d[i]; if (s < q[0]) q = [s, t]; }
let hit = Math.floor((q[1] + 0.2) * sr); while (hit < n && Math.abs(d[hit]) < 0.6) hit++;
const t = hit / sr;
console.log('Spiel vor dem Aufbau ', db(Math.max(0, t - 32 * S - 2), t - 32 * S - 0.05));
console.log('Aufbau, letzter Takt ', db(t - 20 * S, t - 4 * S - 0.02));
console.log('Stille               ', db(t - 3 * S, t - 0.03));
console.log('Einschlag, 1 Schlag  ', db(t, t + 4 * S));
console.log('Ekstase danach       ', db(t + 4 * S, t + 60 * S));
