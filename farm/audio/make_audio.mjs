// Erzeugt Musik (3 Spuren, nahtlose Schleife) und alle Geräusche als WAV.
// Aufruf:  node farm/audio/make_audio.mjs
import { Track, song, SR, TAU, rnd, noise, hz, svf, fx } from './synth.mjs';

const STEP = 7200, BAR = STEP * 16, BARS = 32, N = BAR * BARS; // rund 92 Schläge pro Minute
const SWING = 0.15; // jede zweite Sechzehntel kommt etwas später (gleicher Wert in music.gd)
song.n = N;
const at = (bar, step) => Math.round(bar * BAR + (step + (step % 2 ? SWING : 0)) * STEP);

// ---------- Harmonien: alles passt zur C-Dur-Pentatonik, aus der die Erntetöne kommen ----------
const C = { F: [29, [57, 60, 64, 67]], Em: [28, [55, 59, 62, 64]], Dm: [26, [53, 57, 60, 64]], C: [24, [55, 59, 62, 64]], Am: [33, [55, 57, 60, 64]], G: [31, [57, 60, 62, 65]] };
const A = ['F', 'Em', 'Dm', 'C', 'F', 'Em', 'Am', 'G'], B = ['Am', 'Dm', 'G', 'C', 'Am', 'Dm', 'F', 'G'];
const SONG = [...A, ...A, ...B, ...A];

// ---------- Spur 1: E-Piano, weiche Fläche, ein paar Vögel ----------
const keys = new Track();
const rhodes = (bar, step, m, vel, sec, pan) => {
  const f = hz(m), ph = rnd() * TAU;
  keys.add(at(bar, step) + Math.round(rnd() * 350), sec, pan, t => {
    const e = Math.min(1, t / 0.006) * Math.exp(-t * 1.5) * Math.min(1, Math.max(0, (sec - t) / 0.15));
    const trem = 1 + 0.12 * Math.sin(TAU * 4.6 * t + ph);
    return vel * e * trem * (Math.sin(TAU * f * t + 1.1 * Math.exp(-t * 4) * vel * Math.sin(TAU * f * t)) + 0.08 * Math.exp(-t * 16) * Math.sin(TAU * f * 7 * t));
  });
};
SONG.forEach((name, bar) => {
  const notes = C[name][1];
  notes.forEach((m, i) => rhodes(bar, 0, m, 0.75 - i * 0.05, 2.1, -0.4 + i * 0.27));
  if (bar % 2 === 0) notes.slice(1).forEach((m, i) => rhodes(bar, 10, m, 0.4, 0.9, -0.2 + i * 0.2));
  else { notes.slice(2).forEach((m, i) => rhodes(bar, 7, m, 0.36, 0.5, 0.3 - i * 0.3)); notes.slice(1).forEach((m, i) => rhodes(bar, 11, m, 0.36, 0.7, i * 0.2)); }
  notes.slice(0, 3).forEach((m, i) => { // Fläche
    const f = hz(m), len = BAR / SR + 0.5;
    keys.add(at(bar, 0), len, i ? (i - 1.5) * 1.1 : 0, t => 0.1 * Math.min(1, t / 0.5) * Math.min(1, (len - t) / 0.5) * (Math.sin(TAU * f * 1.002 * t) + Math.sin(TAU * f * 0.998 * t) + 0.3 * Math.sin(TAU * 2 * f * t)));
  });
});
keys.lowpass(3200);
for (let i = 0; i < 9; i++) { // Vogelgezwitscher
  const s = Math.floor(rnd() * N), f = 2600 + rnd() * 1400, pan = rnd() * 1.6 - 0.8, n = 2 + Math.floor(rnd() * 4);
  for (let k = 0; k < n; k++) keys.add(s + k * 5200, 0.09, pan, t => 0.05 * Math.sin(Math.PI * t / 0.09) * Math.sin(TAU * (f * t + 5000 * t * t * (k % 2 ? 1 : -1))));
}
keys.reverb(0.45);
keys.toRms(-23);

// ---------- Spur 2: Schlagzeug und Bass ----------
const beat = new Track(), drums = new Track();
const kick = (bar, s, v) => drums.add(at(bar, s), 0.32, 0, t => v * Math.exp(-t * 11) * Math.sin(TAU * (47 * t + 2.2 * (1 - Math.exp(-t * 32)))) * Math.min(1, t / 0.002));
const snare = (bar, s, v) => { const f = svf(); drums.add(at(bar, s), 0.2, 0.05, t => v * (0.5 * f(noise(), 1900, 0.9, 'ba') * Math.exp(-t * 24) + 0.35 * Math.sin(TAU * 185 * t) * Math.exp(-t * 30))); };
const hat = (bar, s, v, d = 60) => { const f = svf(); drums.add(at(bar, s), 0.14, 0.3, t => v * f(noise(), 7000, 1.2, 'hi') * Math.exp(-t * d) * 0.3); };
const bass = (bar, s, m, v, sec) => { const f = hz(m + 12); beat.add(at(bar, s), sec, 0, t => v * Math.tanh(1.5 * (Math.sin(TAU * f * t) + 0.25 * Math.sin(TAU * 2 * f * t))) * Math.min(1, t / 0.012) * Math.min(1, (sec - t) / 0.06) * Math.exp(-t * 0.9)); };
SONG.forEach((name, bar) => {
  const root = C[name][0], quiet = bar >= 16 && bar < 20; // kurzer Durchatmer im Mittelteil
  kick(bar, 0, 1); if (!quiet) { kick(bar, 10, 0.8); if (bar % 2) kick(bar, 7, 0.5); }
  snare(bar, 4, quiet ? 0.45 : 0.8); snare(bar, 12, quiet ? 0.45 : 0.85);
  if (bar % 8 === 7) { snare(bar, 15, 0.35); hat(bar, 13, 0.3); }
  for (let s = 0; s < 16; s += 2) hat(bar, s, (s % 4 ? 0.55 : 0.32) * (0.85 + rnd() * 0.3), s === 14 && bar % 4 === 3 ? 22 : 60);
  if (!quiet) for (const s of [3, 11]) if (rnd() < 0.6) hat(bar, s, 0.2);
  bass(bar, 0, root, 0.5, 0.85); bass(bar, 7, root + (bar % 2 ? 7 : 0), 0.34, 0.35); bass(bar, 10, root, 0.45, 0.6);
  if (bar % 4 === 3) bass(bar, 14, root + 7, 0.34, 0.28);
});
drums.lowpass(7500); drums.gain(0.75);
beat.lowpass(1400);
for (const c of ['l', 'r']) for (let i = 0; i < N; i++) beat[c][i] += drums[c][i];
beat.toRms(-20.5); beat.soft();

// ---------- Spur 3: gepfiffene Melodie ----------
const lead = new Track();
const whistle = (bar, s, m, steps) => {
  const f = hz(m), sec = steps * STEP / SR + 0.25; let ph = 0;
  lead.add(at(bar, s), sec, -0.15, t => {
    ph += TAU * f * (1 + 0.006 * Math.min(1, t * 2.5) * Math.sin(TAU * 5.2 * t) - 0.03 * Math.exp(-t * 40)) / SR;
    return Math.min(1, t / 0.045) * Math.min(1, (sec - t) / 0.22) * (Math.sin(ph) + 0.12 * Math.sin(2 * ph) + 0.015 * noise());
  });
};
const tune = [ // [Takt, Schritt, Note, Länge]
  [0, 4, 76, 2], [0, 6, 79, 2], [0, 8, 81, 6], [1, 4, 79, 4], [1, 10, 76, 4], [2, 4, 74, 2], [2, 6, 76, 2], [2, 8, 79, 5], [3, 2, 76, 8],
  [4, 4, 76, 2], [4, 6, 79, 2], [4, 8, 81, 4], [4, 12, 84, 4], [5, 4, 79, 6], [6, 2, 81, 3], [6, 6, 79, 3], [6, 10, 76, 4], [7, 4, 74, 9]];
const mid = [[0, 0, 84, 6], [0, 8, 81, 5], [1, 4, 79, 3], [1, 8, 81, 6], [2, 4, 74, 4], [2, 10, 76, 4], [3, 2, 79, 9], [4, 0, 84, 4], [4, 6, 86, 2], [4, 8, 84, 6], [5, 4, 81, 8], [6, 2, 79, 4], [6, 8, 81, 6], [7, 4, 79, 8]];
for (const [b, s, m, l] of tune) { whistle(b + 8, s, m, l); whistle(b + 24, s, b === 7 ? 72 : m, l); if (b < 2 || b === 6) whistle(b, s, m - 12, l); }
for (const [b, s, m, l] of mid) whistle(b + 16, s, m - 12, l);
lead.lowpass(4000); lead.reverb(0.7, 1.15); lead.toRms(-30);

keys.save('keys'); beat.save('beat'); lead.save('lead');
let sum = 0; for (let i = 0; i < N; i++) sum = Math.max(sum, Math.abs(keys.l[i] + beat.l[i] + lead.l[i]), Math.abs(keys.r[i] + beat.r[i] + lead.r[i]));
console.log('Alle Spuren zusammen, Spitze', sum.toFixed(2));

// ---------- Geräusche ----------
// Sichel: kurzes Zischen mit einem Hauch Metall, sofort da, damit der Takt sitzt
const swish = (low) => t => {
  const f = svf();
  t.add(0, 0.13, 0, x => f(noise(), 2600 + 24000 * x, 0.7, 'ba') * Math.min(1, x / 0.003) * Math.exp(-x * 34));
  for (const [h, a] of [[3140, 0.12], [4710, 0.08], [6230, 0.05]]) t.add(0, 0.16, 0, x => a * Math.sin(TAU * h * x) * Math.exp(-x * 38));
  if (low) t.add(0, 0.09, 0, x => 0.45 * Math.sin(TAU * (90 * x + 1.2 * (1 - Math.exp(-x * 50)))) * Math.exp(-x * 40));
};
fx('cut', 0.2, 0.5, swish(false));
fx('cut_on', 0.2, 0.6, swish(true));
const kalimba = (t, start, m, v = 1, sec = 1.1) => { const f = hz(m); t.add(start, sec, 0, x => v * Math.min(1, x / 0.0015) * (Math.sin(TAU * f * x) * Math.exp(-x * 5.5) + 0.22 * Math.sin(TAU * f * 5.4 * x) * Math.exp(-x * 32) + 0.12 * Math.sin(TAU * f * 2 * x) * Math.exp(-x * 9))); };
fx('pluck', 1.1, 0.5, t => kalimba(t, 0, 72), 0.2);
fx('pop', 0.16, 0.5, t => { const f = svf(); t.add(0, 0.14, 0, x => 0.8 * Math.sin(TAU * (120 * x + 2 * (1 - Math.exp(-x * 45)))) * Math.exp(-x * 34) + 0.35 * f(noise(), 3200, 1, 'ba') * Math.exp(-x * 45)); });
fx('gold', 1.3, 0.5, t => [84, 88, 91, 96].forEach((m, i) => kalimba(t, i * 2400, m, 0.8, 1.0)), 0.5);
fx('wind', 0.7, 0.45, t => { const f = svf(); t.add(0, 0.65, 0, x => f(noise(), 500 + 1500 * Math.sin(Math.PI * x / 0.65), 0.5, 'ba') * Math.sin(Math.PI * Math.sqrt(x / 0.65))); });
fx('bees', 0.5, 0.3, t => { const f = svf(); t.add(0, 0.48, 0, x => { const p = (x * (215 + 18 * Math.sin(TAU * 9 * x))) % 1; return f(p * 2 - 1, 1500, 0.8, 'lo') * Math.sin(Math.PI * x / 0.48) * (0.7 + 0.3 * Math.sin(TAU * 27 * x)); }); });
fx('buy', 0.8, 0.5, t => { kalimba(t, 0, 67, 0.8, 0.5); kalimba(t, 3600, 72, 1, 0.7); }, 0.2);
fx('no', 0.2, 0.45, t => t.add(0, 0.18, 0, x => Math.sin(TAU * 130 * x) * Math.exp(-x * 24)));
fx('coin', 0.5, 0.4, t => { kalimba(t, 0, 88, 0.7, 0.3); kalimba(t, 2400, 93, 1, 0.42); });
fx('end', 2.2, 0.5, t => [60, 64, 67, 71, 74, 79].forEach((m, i) => kalimba(t, i * 3600, m, 0.9, 1.4)), 0.5);
fx('win', 3.6, 0.55, t => [60, 64, 67, 72, 76, 79, 84, 79, 84, 88].forEach((m, i) => kalimba(t, i * 7200, m, 0.9, 1.6)), 0.6);
