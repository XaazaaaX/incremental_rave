// Gemeinsame Klangwerkzeuge für make_audio.mjs und make_techno.mjs
import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const OUT = dirname(fileURLToPath(import.meta.url));
export const SR = 44100;
export const song = { n: 0 }; // Länge des Stücks in Samples, setzt jedes Skript selbst
export const TAU = Math.PI * 2;
let seed = 7;
export const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296);
export const noise = () => rnd() * 2 - 1;
export const hz = m => 440 * 2 ** ((m - 69) / 12);

export class Track {
  constructor(n = song.n, loop = true) { this.l = new Float32Array(n); this.r = new Float32Array(n); this.n = n; this.loop = loop; }
  add(start, sec, pan, gen) {
    const len = Math.round(sec * SR), gl = Math.cos((pan + 1) * Math.PI / 4), gr = Math.sin((pan + 1) * Math.PI / 4);
    for (let i = 0; i < len; i++) {
      let p = start + i;
      if (p >= this.n) { if (!this.loop) break; p %= this.n; }
      const fade = Math.min(1, (len - i) / 400), v = gen(i / SR) * fade;
      this.l[p] += v * gl; this.r[p] += v * gr;
    }
  }
  each(f) { for (const c of [this.l, this.r]) f(c); }
  lowpass(fc) { // zweimal durchlaufen, damit die Schleife nahtlos bleibt
    const a = 1 - Math.exp(-TAU * fc / SR);
    this.each(c => { let y = 0; for (let k = 0; k < (this.loop ? 2 : 1); k++) for (let i = 0; i < c.length; i++) { y += a * (c[i] - y); if (k || !this.loop) c[i] = k || !this.loop ? y : c[i]; } });
  }
  reverb(mix, size = 1, damp = 0.35, fb = 0.8) {
    [this.l, this.r].forEach((c, ch) => {
      const src = Float32Array.from(c), wet = new Float32Array(c.length);
      for (const d0 of [1557, 1617, 1491, 1422]) {
        const d = Math.round((d0 + ch * 23) * size), b = new Float32Array(d); let p = 0, lp = 0;
        for (let k = 0; k < (this.loop ? 2 : 1); k++) for (let i = 0; i < src.length; i++) {
          const o = b[p]; lp = o * (1 - damp) + lp * damp; b[p] = src[i] + lp * fb; if (++p === d) p = 0;
          if (k || !this.loop) wet[i] += o * 0.25;
        }
      }
      for (const d of [225 + ch * 9, 556 + ch * 9]) {
        const b = new Float32Array(d); let p = 0;
        for (let i = 0; i < wet.length; i++) { const o = b[p], x = wet[i]; b[p] = x + o * 0.5; wet[i] = o - x * 0.5; if (++p === d) p = 0; }
      }
      for (let i = 0; i < c.length; i++) c[i] = src[i] + wet[i] * mix;
    });
  }
  stats() { let pk = 0, s = 0; this.each(c => { for (const v of c) { pk = Math.max(pk, Math.abs(v)); s += v * v; } }); return { pk, rms: 10 * Math.log10(s / this.n / 2 + 1e-12) }; }
  gain(g) { this.each(c => { for (let i = 0; i < c.length; i++) c[i] *= g; }); }
  toRms(db) { this.gain(10 ** ((db - this.stats().rms) / 20)); }
  toPeak(p) { this.gain(p / this.stats().pk); }
  soft() { this.each(c => { for (let i = 0; i < c.length; i++) c[i] = Math.tanh(c[i]); }); }
  save(name) {
    const b = Buffer.alloc(44 + this.n * 4);
    b.write('RIFF', 0); b.writeUInt32LE(36 + this.n * 4, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22);
    b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * 4, 28); b.writeUInt16LE(4, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(this.n * 4, 40);
    for (let i = 0; i < this.n; i++) {
      b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, this.l[i])) * 32767), 44 + i * 4);
      b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, this.r[i])) * 32767), 46 + i * 4);
    }
    writeFileSync(join(OUT, name + '.wav'), b);
    const s = this.stats(); console.log(name.padEnd(8), (this.n / SR).toFixed(2) + ' s', 'Spitze', s.pk.toFixed(2), 'RMS', s.rms.toFixed(1), 'dB');
  }
}

// Filter für einzelne Klänge (State Variable Filter)
export const svf = () => { let lo = 0, ba = 0; return (x, f, q, mode) => { const k = 2 * Math.sin(Math.PI * Math.min(f, 9000) / SR); lo += k * ba; const hi = x - lo - q * ba; ba += k * hi; return mode === 'lo' ? lo : mode === 'hi' ? hi : ba; }; };

export const fx = (name, sec, peak, build, verb = 0) => { const t = new Track(Math.round(sec * SR), false); build(t); if (verb) t.reverb(verb, 0.8); t.toPeak(peak); t.save(name); };
