// Erzeugt den harten Techno: 155 Schläge pro Minute, f-Moll, 16 Takte als Schleife.
// Der Track besteht aus Schichten, die sich mit der Beat-Energie der Ernte zuschalten (siehe music.gd).
// Zwei Stimmen fehlen absichtlich, die spielt die Sichel: Hi-Hats (techno_cut0..12, jeder Schnitt)
// und ein verzerrter Synth (Schnitte, die etwas ernten): techno_chop* für Weizen und Karotten,
// techno_hoov* für Erdbeeren und Mais, techno_scream* für Kürbisse und goldene Pflanzen.
// Die Acid-Linie gibt es in drei Filterstellungen, zwischen denen die Maus überblendet.
// Aufruf:  node farm/audio/make_techno.mjs
import { Track, song, SR, TAU, rnd, noise, hz, svf, fx } from './synth.mjs';

const STEP = 4272, BAR = STEP * 16, BARS = 16, N = BAR * BARS; // Werte auch in music.gd
const ORDER = [0, 8, 4, 12, 14, 6, 10, 2, 7, 15, 3, 11, 13, 5, 9, 1]; // wie in music.gd
song.n = N;
const at = (bar, step) => bar * BAR + step * STEP;
const sec = steps => steps * STEP / SR;
const each = (t, f) => t.each(c => { for (let i = 0; i < c.length; i++) c[i] = f(c[i], i); });
const mixIn = (dst, src, g) => { for (const c of ['l', 'r']) for (let i = 0; i < dst.n; i++) dst[c][i] += src[c][i] * g; };
const saw = () => { let p = rnd(); return f => { const d = f / SR; p += d; if (p >= 1) p -= 1; let v = 2 * p - 1; if (p < d) { const t = p / d; v -= t + t - t * t - 1; } else if (p > 1 - d) { const t = (p - 1) / d; v -= t * t + t + t + 1; } return v; }; };
const duck = (t, depth, rate = 5) => { const q = STEP * 4; each(t, (v, i) => v * (1 - depth * Math.exp(-(i % q) / q * rate))); };
const low = (t, fc) => { const c = new Track(t.n); c.l.set(t.l); c.r.set(t.r); c.lowpass(fc); c.lowpass(fc); return c.stats().rms; };

// ---------- Beat: verzerrte Bassdrum, Rumble, Bass, Clap ----------
const beat = new Track(), kick = new Track(), rumble = new Track(), bass = new Track(), clap = new Track();
for (let b = 0; b < BARS; b++) {
  const hits = b % 8 === 7 ? [0, 4, 8, 12, 14] : [0, 4, 8, 12];
  for (const s of hits) {
    const punch = t => Math.sin(TAU * (43.65 * t + 5.2 * (1 - Math.exp(-t * 36)))) * Math.exp(-t * 5.5);
    kick.add(at(b, s), s === 14 ? 0.18 : 0.38, 0, t => Math.tanh(11 * punch(t) + 1.2 * noise() * Math.exp(-t * 260)) * Math.min(1, t / 0.0006) * Math.min(1, (0.38 - t) / 0.12));
    rumble.add(at(b, s), 0.3, 0, punch);
  }
  for (let s = 0; s < 16; s++) if (s % 4) {
    const o = saw(), o2 = saw(), f = svf(), fr = hz(29 + (s === 15 && b % 2 ? 12 : 0)), open = 220 + 380 * (0.5 - 0.5 * Math.cos(TAU * b / 8));
    bass.add(at(b, s), sec(0.95), 0, t => Math.tanh(6 * f(o(fr) + o2(fr * 1.011), open + 900 * Math.exp(-t * 30), 0.5, 'lo')) * [0, 0.65, 1, 0.8][s % 4] * Math.min(1, t / 0.003) * Math.min(1, (sec(0.95) - t) / 0.015));
  }
  for (const s of [4, 12]) { const f = svf(); clap.add(at(b, s), 0.22, 0, t => Math.tanh(2.5 * f(noise(), 1400, 0.6, 'ba')) * (t < 0.024 ? Math.exp(-(t % 0.008) * 200) : Math.exp(-(t - 0.024) * 26))); }
}
rumble.reverb(1.6, 1.7, 0.5, 0.86); rumble.lowpass(130); rumble.lowpass(160);
rumble.toPeak(1); each(rumble, v => Math.tanh(2.6 * v)); duck(rumble, 1, 6);
duck(bass, 0.6, 7); clap.reverb(0.35, 0.9, 0.4, 0.7);
mixIn(beat, kick, 1); mixIn(beat, rumble, 0.55); beat.soft(); beat.toPeak(0.8);
bass.soft(); bass.toPeak(0.36); clap.toPeak(0.3);

// ---------- Atmo für Menü und Hintergrund: dunkles Dröhnen, metallische Schläge ----------
const atmo = new Track();
for (const [m, g, pan] of [[29, 0.5, 0], [41, 0.3, -0.5], [41.12, 0.3, 0.5], [48, 0.12, 0.2]]) {
  const o = saw(), f = svf(); // Frequenz so gerundet, dass die Schleife ohne Knacks aufgeht
  const fr = Math.round(hz(m) * N / SR) * SR / N;
  atmo.add(0, N / SR, pan, t => g * f(o(fr), 220 + 160 * Math.sin(TAU * t * 2 * SR / N), 0.8, 'lo'));
}
for (const [b, s] of [[1, 10], [3, 6], [5, 10], [7, 3], [9, 10], [11, 6], [13, 10], [15, 3]]) for (const [h, g] of [[311, 0.14], [466, 0.1], [739, 0.07], [1187, 0.04]])
  atmo.add(at(b, s), 0.7, b % 4 === 1 ? -0.6 : 0.6, t => g * Math.sin(TAU * h * t + 2 * Math.sin(TAU * h * 1.41 * t)) * Math.exp(-t * 9));
atmo.reverb(0.8, 1.6, 0.4, 0.86); duck(atmo, 0.4); atmo.toRms(-25);

// ---------- Rave-Stabs und kreischende Säure ----------
const lead = new Track(), stab = new Track();
for (let b = 0; b < BARS; b++) {
  const chord = b % 8 >= 6 ? [53, 56, 61] : [53, 56, 60]; // f-Moll, am Ende Des-Dur
  for (const s of b % 2 ? [3, 6, 11, 14] : [3, 6, 11]) for (const [d, g, pan] of [[0, 1, 0], [3, 0.3, -0.7], [6, 0.12, 0.7]]) {
    const os = chord.flatMap(m => [hz(m) * 0.993, hz(m) * 1.007, hz(m - 12)]).map(f => [saw(), f]), f = svf();
    stab.add(at(b, s + d), 0.22, pan, t => g * Math.tanh(1.2 * f(os.reduce((a, [o, fr]) => a + o(fr), 0) * 0.3, 500 + 3600 * Math.exp(-t * 18), 0.45, 'lo')) * Math.min(1, t / 0.002) * Math.exp(-t * 12));
  }
}
const LINE = [29, 29, 41, 29, 29, 32, 29, 41, 29, 29, 53, 29, 41, 29, 32, 41];
const acids = [[260, 500, 0.3], [900, 1700, 0.15], [2600, 4200, 0.09]].map(([open, env, damp]) => {
  const tr = new Track(), o = saw(), f = svf(); let cur = 41;
  tr.add(0, N / SR, 0, t => {
    const i = Math.min(BARS * 16 - 1, Math.floor(t * SR / STEP)), x = t - i * STEP / SR;
    cur += (LINE[i % 16] + 12 - cur) * 0.003;
    const acc = [2, 7, 10, 12, 15].includes(i % 16);
    return Math.tanh(6 * f(o(hz(cur)), open + (acc ? 2 : 0.8) * env * Math.exp(-x * 16), damp, 'lo')) * (acc ? 0.6 : 0.36) * Math.min(1, x / 0.002) * Math.min(1, (STEP / SR - x) / 0.01);
  });
  tr.reverb(0.15); tr.toRms(-21); duck(tr, 0.55); return tr;
});
stab.reverb(0.35, 1.2, 0.4, 0.78); stab.toRms(-22);
duck(stab, 0.55); mixIn(lead, stab, 1); mixIn(lead, clap, 1);

atmo.save('techno_atmo'); beat.save('techno_kick'); bass.save('techno_bass'); lead.save('techno_stab'); acids.forEach((a, i) => a.save('techno_acid' + i));
let top = 0; for (let i = 0; i < N; i++) top = Math.max(top, Math.abs(atmo.l[i] * 0.5 + beat.l[i] + bass.l[i] + lead.l[i] + acids[2].l[i]));
console.log(`Alle Schichten zusammen: Spitze ${top.toFixed(2)}, Bassanteil der Bassdrum ${(100 * 10 ** ((low(beat, 120) - beat.stats().rms) / 10)).toFixed(0)} %`);

// ---------- Ein-Takt-Schleifen: Wirbel und die von der Sichel gespielten Schläge ----------
song.n = BAR;
const riser = new Track();
for (let s = 0; s < 16; s++) { const f = svf(), g = svf(); riser.add(s * STEP, 0.12, s % 2 ? 0.2 : -0.2, t => Math.tanh(2 * f(noise(), 1800, 0.7, 'ba') + 1.2 * Math.sin(TAU * 210 * t)) * Math.exp(-t * 30) * (s % 4 ? 0.7 : 1) + 0.25 * g(noise(), 5200, 0.9, 'ba') * Math.sin(Math.PI * t / 0.12)); }
riser.toPeak(0.42); riser.save('techno_riser');
ORDER.slice(0, 13).forEach((s, i) => {
  const t = new Track(), f = svf();
  if (s % 4 === 0) { // Metall auf dem Schlag
    for (const [h, g] of [[3170, 1], [4522, 0.8], [5873, 0.7], [7411, 0.5]]) t.add(s * STEP, 0.16, 0.15, x => 0.16 * g * Math.sign(Math.sin(TAU * h * x)) * Math.exp(-x * 26));
    t.add(s * STEP, 0.1, 0.15, x => 0.8 * f(noise(), 7500, 1, 'hi') * Math.exp(-x * 45));
    t.toPeak(0.3);
  } else if (s % 2 === 0) { t.add(s * STEP, 0.15, -0.1, x => f(noise(), 7800, 1, 'hi') * Math.exp(-x * 15) * Math.min(1, (0.15 - x) / 0.03)); t.toPeak(0.36); } // offene Hi-Hat
  else { t.add(s * STEP, 0.06, s % 4 === 1 ? 0.5 : -0.5, x => f(noise(), 8500, 1.1, 'hi') * Math.exp(-x * 75) + 0.25 * Math.sign(Math.sin(TAU * 5200 * x)) * Math.exp(-x * 120)); t.toPeak(0.22); }
  t.save('techno_cut' + i);
});
// Ernteschläge: jede Sechzehntel hat ihren festen Ton, mehr Schnitte ergeben also ein dichteres Riff
const RIFF = [41, 41, 53, 41, 44, 41, 53, 49, 41, 41, 53, 41, 48, 41, 52, 49];
ORDER.slice(0, 13).forEach((s, i) => {
  const t = new Track(), f = svf(), g = svf(), os = [0.99, 1, 1.012, 2.005].map(d => [saw(), hz(RIFF[s]) * d]), len = sec(1.8);
  t.add(s * STEP, len, 0, x => Math.tanh(5 * f(os.reduce((a, [o, fr]) => a + o(fr), 0) * 0.3, 350 + 5200 * Math.exp(-x * 20), 0.3, 'lo')) * Math.min(1, x / 0.001) * Math.exp(-x * 7) * Math.min(1, (len - x) / 0.03));
  t.add(s * STEP, 0.2, 0, x => 0.9 * Math.sin(TAU * (55 * x + 3 * (1 - Math.exp(-x * 45)))) * Math.exp(-x * 16) * Math.min(1, (0.2 - x) / 0.03));
  t.add(s * STEP, 0.09, 0, x => 0.8 * Math.tanh(3 * g(noise(), 3200, 0.5, 'ba')) * Math.exp(-x * 60));
  t.reverb(0.12, 0.6); t.toPeak(0.5); t.save('techno_chop' + i);
  // Hoover: breiter, eine Oktave höher, mit Tonhöhensprung
  const h = new Track(), fh = svf(), hs = [0.984, 1, 1.016, 0.5].map(d => [saw(), hz(RIFF[s] + 12) * d]);
  h.add(s * STEP, len, 0, x => Math.tanh(6 * fh(hs.reduce((a, [o, fr]) => a + o(fr * (1 + 0.5 * Math.exp(-x * 60))), 0) * 0.28, 900 + 5500 * Math.exp(-x * 14), 0.3, 'lo')) * Math.min(1, x / 0.001) * Math.exp(-x * 6) * Math.min(1, (len - x) / 0.03));
  h.add(s * STEP, 0.2, 0, x => 0.8 * Math.sin(TAU * (55 * x + 3 * (1 - Math.exp(-x * 45)))) * Math.exp(-x * 16) * Math.min(1, (0.2 - x) / 0.03));
  h.reverb(0.15, 0.7); h.toPeak(0.5); h.save('techno_hoov' + i);
  // Scream: Bass und kreischender, frequenzmodulierter Oberton
  const c = new Track(), fc = svf(), cs = [1, 1.01].map(d => [saw(), hz(RIFF[s]) * d]), fr2 = hz(RIFF[s] + 24);
  c.add(s * STEP, len, 0, x => 0.7 * Math.tanh(7 * fc(cs.reduce((a, [o, fr]) => a + o(fr), 0) * 0.4, 500 + 4000 * Math.exp(-x * 12), 0.2, 'lo')) * Math.exp(-x * 6) * Math.min(1, x / 0.001) * Math.min(1, (len - x) / 0.03)
    + 0.45 * Math.tanh(2 * Math.sin(TAU * fr2 * x + 5 * Math.exp(-x * 9) * Math.sin(TAU * fr2 * 1.5 * x))) * Math.exp(-x * 9) * Math.min(1, x / 0.001) * Math.min(1, (len - x) / 0.03));
  c.add(s * STEP, 0.22, 0, x => Math.sin(TAU * (50 * x + 4 * (1 - Math.exp(-x * 40)))) * Math.exp(-x * 13) * Math.min(1, (0.22 - x) / 0.03));
  c.reverb(0.18, 0.8); c.toPeak(0.52); c.save('techno_scream' + i);
});
// ---------- Drop ----------
// Aufbau (2 Takte): Luftschutzsirene und Trommeln, die immer dichter werden; dann Stille, nur ein Durchladen.
song.n = BAR * 2;
const HOLE = 28 * STEP, cutAt = (t, n) => { for (const c of ['l', 'r']) for (let i = 0; i < t.n; i++) t[c][i] *= i < n ? Math.min(1, (n - i) / 120) : 0; };
const build = new Track(), drums = new Track();
const hits = [0, 4, 8, 11, 12, 14, 16, 18, 20, 21, 22, 23, ...Array.from({ length: 8 }, (_, i) => 24 + i / 2)];
for (const s of hits) { const up = s / 28, f = svf(); // Trommel, deren Ton mit jedem Schlag steigt
  drums.add(Math.round(s * STEP), 0.3, 0, t => Math.tanh(5 * Math.sin(TAU * ((62 + 150 * up * up) * t + 3.2 * (1 - Math.exp(-t * 40)))) * Math.exp(-t * (9 + 14 * up)) + 1.4 * f(noise(), 900 + 2400 * up, 0.6, 'ba') * Math.exp(-t * 34)) * (0.6 + 0.4 * up) * Math.min(1, (0.3 - t) / 0.05)); }
drums.reverb(0.3, 1.4, 0.4, 0.8);
{ const len = HOLE / SR, g = svf();
  for (const [det, pan] of [[1, 0], [1.007, -0.8], [0.993, 0.8], [1.498, 0.3]]) { const o = saw(), f = svf(); // Sirene: heult hoch und wird dabei schneller
    build.add(0, len, pan, t => { const u = t / len, wail = Math.sin(TAU * (0.9 * t + 1.5 * u * u * t)), fr = (210 + 330 * u * u) * 2 ** (0.42 * wail); return 0.3 * (0.6 + 0.4 * u) * Math.tanh(3 * f(o(fr * det), 700 + 3600 * u, 0.35, 'lo')); }); }
  build.add(0, len, 0, t => { const u = t / len, q = (t * SR / STEP % 2) / 2; return 0.5 * u * u * q * q * g(noise(), 1500 + 6500 * u, 0.6, 'ba'); }); } // rückwärts gesaugtes Rauschen
build.reverb(0.35, 1.5, 0.35, 0.82); mixIn(build, drums, 0.9); cutAt(build, HOLE); build.toPeak(0.62);
for (const [s, h] of [[29, 1], [30.4, 0.8]]) for (const [fr, g] of [[1830, 1], [2710, 0.8], [4390, 0.6]]) { const f = svf(); // Durchladen
  build.add(Math.round(s * STEP), 0.07, 0, t => 0.11 * h * g * (Math.sign(Math.sin(TAU * fr * t)) + 2 * f(noise(), fr, 0.5, 'ba')) * Math.exp(-t * 75)); }

// Einschlag: Becken, zerreißendes Metall und ein Subbass, der eine Oktave abstürzt
const impact = new Track();
for (const pan of [-0.8, 0.8]) { const f = svf(), g = svf(); impact.add(0, 2.6, pan, t => 0.8 * (f(noise(), 5200, 0.8, 'hi') + 0.6 * g(noise(), 2600, 0.5, 'ba')) * Math.exp(-t * 1.7) * Math.min(1, (2.6 - t) / 0.5)); }
{ const f = svf(); impact.add(0, 0.9, 0, t => 0.8 * Math.tanh(4 * f(Math.sin(TAU * (900 * t - 420 * t * t) + 7 * Math.sin(TAU * 233 * t)) + 0.5 * noise(), 3000 * Math.exp(-t * 2.2) + 250, 0.3, 'ba')) * Math.exp(-t * 4) * Math.min(1, (0.9 - t) / 0.2)); }
impact.reverb(0.35, 1.8, 0.35, 0.86); impact.toPeak(0.6);
impact.add(0, 0.75, 0, t => 0.8 * Math.tanh(3 * Math.sin(TAU * (43.65 * t + 43.65 / 5 * (1 - Math.exp(-t * 5))))) * Math.exp(-t * 2.5) * Math.min(1, (0.75 - t) / 0.2));
impact.toPeak(0.8);

// Der Drop selbst ist ein eigenes Stück von vier Takten, die normalen Spuren schweigen solange:
// Takt 1-2 im halben Tempo mit sprechendem Growl-Bass und Riesensnare, Takt 3-4 Rawstyle-Kicks mit Screech.
song.n = BAR * 4;
const dDrum = new Track(), dSnare = new Track(), dBass = new Track(), dSub = new Track(), dLead = new Track();
const S4 = (bar, s) => Math.round((bar * 16 + s) * STEP), duckAt = [];
const dKick = (bar, s, v = 1) => { duckAt.push(S4(bar, s)); dDrum.add(S4(bar, s), 0.26, 0, t => v * Math.tanh(7 * Math.sin(TAU * (48 * t + 5.5 * (1 - Math.exp(-t * 42)))) * Math.exp(-t * 9) + 1.5 * noise() * Math.exp(-t * 300)) * Math.min(1, (0.26 - t) / 0.06)); };
const dSn = (bar, s, v = 1, push = true) => { if (push) duckAt.push(S4(bar, s)); const f = svf(), g = svf(); dSnare.add(S4(bar, s), 0.34, 0, t => v * Math.tanh(3.2 * Math.sin(TAU * (185 * t + 1.6 * (1 - Math.exp(-t * 60)))) * Math.exp(-t * 16) + 2.6 * f(noise(), 2300, 0.7, 'ba') * Math.exp(-t * 13) + 1.1 * g(noise(), 6500, 0.9, 'hi') * Math.exp(-t * 18)) * Math.min(1, (0.34 - t) / 0.08)); };
// Growl: verzerrte Sägezähne durch drei wandernde Vokalfilter, der Bass "spricht"
const VOW = { u: [300, 870, 2240], o: [480, 900, 2500], a: [760, 1250, 2650], e: [530, 1840, 2600], i: [290, 2250, 3100] };
const growl = (bar, s, steps, m, word, rate = 1, v = 1) => {
  const len = sec(steps) * 0.96, os = [1, 1.007, 0.5].map(d => [saw(), hz(m + 12) * d]), F = [svf(), svf(), svf()], lo = svf(), fr0 = hz(m);
  dBass.add(S4(bar, s), len, 0, t => {
    const u = (t / len * rate) % 1 * (word.length - 1), k = Math.min(word.length - 2, Math.floor(u)), x = u - k, w = x * x * (3 - 2 * x), A = VOW[word[k]], B = VOW[word[k + 1]];
    const bend = 1 + 0.35 * Math.exp(-t * 45), fm = 1 + 0.02 * Math.sin(TAU * fr0 * 3 * t);
    const src = Math.tanh(2.5 * os.reduce((a, [o, fr]) => a + o(fr * bend * fm), 0)); let y = 0.35 * lo(src, 420, 0.6, 'lo');
    for (let j = 0; j < 3; j++) y += [1, 0.9, 0.6][j] * F[j](src, A[j] + (B[j] - A[j]) * w, 0.16, 'ba');
    const gate = rate > 1 ? 0.25 + 0.75 * Math.sin(Math.PI * Math.min(1, (t / len * rate) % 1 * 1.15)) ** 0.6 : 1;
    return v * gate * Math.tanh(3.2 * y) * Math.min(1, t / 0.002) * Math.min(1, (len - t) / 0.012);
  });
  dSub.add(S4(bar, s), len, 0, t => v * Math.tanh(1.6 * Math.sin(TAU * fr0 * (t + 0.35 / 45 * (1 - Math.exp(-t * 45))))) * Math.min(1, t / 0.004) * Math.min(1, (len - t) / 0.02));
};
// Screech: kreischende Säge mit hartem Filter-Aufriss und Tonhöhensturz
const screech = (bar, s, steps, m, down = 0) => {
  const len = sec(steps) * 0.94, os = [1, 1.011, 0.989, 2.003].map((d, i) => [saw(), hz(m) * d, i]), f = svf(), g = svf();
  dLead.add(S4(bar, s), len, 0, t => { const b = 2 ** ((-7 * Math.exp(-t * 55) - down * t / len + 0.35 * Math.sin(TAU * 7 * t) * Math.min(1, t * 8)) / 12), x = Math.tanh(3 * os.reduce((a, [o, fr]) => a + o(fr * b), 0)), w = 1100 + 3800 * Math.min(1, t / 0.07) * Math.exp(-t * 3);
    return Math.tanh(3.5 * (f(x, w, 0.14, 'ba') + 0.4 * g(x, w * 1.9, 0.3, 'ba'))) * Math.min(1, t / 0.002) * Math.min(1, (len - t) / 0.015); });
};
// Rawstyle-Kick: Schlag, dann ein gestimmter, bis zum Anschlag verzerrter Schweif
const raw = (bar, s, m, steps = 4) => { duckAt.push(S4(bar, s)); const len = sec(steps) * 0.95, fr = hz(m), f = svf();
  dDrum.add(S4(bar, s), len, 0, t => { const ph = fr * t + 4.2 * (1 - Math.exp(-t * 48)), x = Math.tanh(16 * Math.sin(TAU * ph) + 5 * Math.sin(TAU * ph * 2 + 0.7)), tail = 0.55 * x + 0.6 * f(x, 750 + 1500 * Math.exp(-t * 9), 0.35, 'ba');
    return 1.7 * Math.tanh(1.8 * tail) * (t < 0.07 ? 1 : 0.82) * Math.min(1, t / 0.0005) * Math.min(1, (len - t) / 0.03); }); };
const burst = (bar, s, n, div) => { for (let i = 0; i < n; i++) dSn(bar, s + i * div, 0.55 + 0.45 * i / n, false); };

// Takt 1: Frage
dKick(0, 0); dKick(0, 6, 0.9); dSn(0, 8); dKick(0, 14, 0.8);
growl(0, 0, 3, 29, 'uoai'); growl(0, 3, 1, 29, 'ia'); growl(0, 4, 2, 41, 'aeu'); growl(0, 6, 2, 29, 'uai'); growl(0, 9, 1, 30, 'iu'); growl(0, 10, 2, 29, 'oai'); growl(0, 12, 4, 29, 'uau', 6);
// Takt 2: Antwort, am Ende Maschinengewehr
dKick(1, 0); dKick(1, 3, 0.85); dSn(1, 8);
growl(1, 0, 2, 29, 'iao'); growl(1, 2, 1, 32, 'ai'); growl(1, 3, 1, 30, 'ia'); growl(1, 4, 4, 29, 'uiu', 4); screech(1, 9, 3, 77, 12); growl(1, 9, 3, 29, 'iau', 3); growl(1, 12, 4, 28, 'aou', 8); burst(1, 12, 4, 0.5); burst(1, 14, 8, 0.25);
// Takt 3-4: volles Tempo
const TAIL = [[29, 29, 30, 29], [29, 29, 32, 28]], LEAD = [[[0, 2, 77], [2, 1, 77], [3, 2, 78], [6, 2, 77], [8, 2, 80], [10, 1, 78], [11, 2, 77], [14, 2, 76]], [[0, 2, 77], [2, 1, 77], [3, 2, 78], [6, 2, 80], [8, 4, 84, 7]]];
for (const b of [2, 3]) {
  for (let q = 0; q < (b === 3 ? 3 : 4); q++) raw(b, q * 4, TAIL[b - 2][q]);
  for (const s of b === 3 ? [4] : [4, 12]) dSn(b, s, 0.75);
  for (const [s, l, m, d] of LEAD[b - 2]) screech(b, s, l, m, d);
}
for (let i = 0; i < 4; i++) raw(3, 12 + i, [29, 30, 32, 35][i], 1); burst(3, 14, 8, 0.25);
// Hi-Hats halten den Puls
for (let b = 0; b < 4; b++) for (let s = 0; s < 16; s++) { const f = svf(), open = s % 4 === 2; dLead.add(S4(b, s), open ? 0.12 : 0.04, s % 2 ? 0.5 : -0.4, t => (open ? 0.3 : 0.16) * f(noise(), 8000, 0.9, 'hi') * Math.exp(-t * (open ? 18 : 70))); }

dSnare.reverb(0.45, 1.3, 0.3, 0.8); dLead.reverb(0.22, 1.1, 0.4, 0.75); dBass.reverb(0.06, 0.6);
const side = new Float32Array(song.n).fill(1); // Bass und Screech machen jedem Schlag Platz
for (const a of duckAt) for (let i = 0; i < 0.16 * SR; i++) { const k = (a + i) % song.n; side[k] = Math.min(side[k], 0.12 + 0.88 * Math.min(1, i / (0.1 * SR)) ** 1.5); }
for (const t of [dBass, dSub, dLead]) each(t, (v, i) => v * side[i]);
dDrum.toPeak(1.1); dSnare.toPeak(0.9); dSub.toPeak(0.5); dBass.toPeak(0.75); dLead.toPeak(0.95);
const drop = new Track(); for (const t of [dDrum, dSnare, dBass, dSub, dLead]) mixIn(drop, t, 1.25);
drop.soft(); drop.toPeak(0.95); cutAt(drop, drop.n - Math.round(1.2 * STEP)); // Ende frei, weil kurz vor der Eins eingeblendet wird
// Aufbau und Drop dürfen auf jedem Takt beginnen, deshalb liegt alles um je einen Takt versetzt bereit
const shifted = (src, name, count) => { for (let k = 0; k < count; k++) { const t = new Track(src.n); for (const c of ['l', 'r']) for (let i = 0; i < t.n; i++) t[c][(i + k * BAR) % t.n] = src[c][i]; t.save(name + k); } };
shifted(drop, 'techno_drop', 4); shifted(build, 'techno_build', 2); shifted(impact, 'techno_impact', 2);
song.n = BAR;

// ---------- Geräusche ohne Tonleiter ----------
fx('techno_pop', 0.14, 0.4, t => { const f = svf(); t.add(0, 0.13, 0, x => Math.tanh(3 * f(noise(), 700 + 900 * Math.exp(-x * 60), 0.5, 'ba')) * Math.min(1, x / 0.004) * Math.exp(-x * 38)); });
fx('techno_gold', 0.5, 0.45, t => { for (const [d, g] of [[0, 1], [3, 0.4]]) t.add(d * STEP, 0.16, 0, x => g * Math.tanh(2 * Math.sin(TAU * (260 * x + 75 * (1 - Math.exp(-x * 34))))) * Math.exp(-x * 17)); }, 0.2);
fx('techno_buy', 0.22, 0.4, t => { const f = svf(); t.add(0, 0.2, 0, x => f(Math.sign(Math.sin(TAU * (110 * x + 900 * x * x))), 1800, 0.5, 'lo') * Math.exp(-x * 14)); });
fx('techno_coin', 0.08, 0.3, t => t.add(0, 0.07, 0, x => Math.sign(Math.sin(TAU * 1397 * x)) * Math.exp(-x * 70)));
fx('techno_end', 2.6, 0.8, t => { const f = svf(); t.add(0, 1.8, 0, x => Math.tanh(3 * Math.sin(TAU * (32 * x + 9 * (1 - Math.exp(-x * 9)))) * Math.exp(-x * 2.2))); t.add(0, 1.2, 0, x => 0.5 * f(noise(), 3500 * Math.exp(-x * 2) + 200, 0.7, 'ba') * Math.exp(-x * 4)); }, 0.35);
fx('techno_horn', 1.3, 0.55, t => { // Airhorn zum Drop
  for (const [d, l] of [[0, 0.1], [0.14, 0.1], [0.28, 0.75]]) {
    const os = [466, 471, 587, 592, 699].map(f => [saw(), f]), f = svf();
    t.add(d, l, 0, x => Math.tanh(3 * f(os.reduce((a, [o, fr]) => a + o(fr * (1 - 0.06 * Math.exp(-x * 40))), 0) * 0.22, 2300, 0.5, 'ba')) * Math.min(1, x / 0.006) * Math.min(1, (l - x) / 0.03));
  }
}, 0.25);
fx('techno_shout', 0.7, 0.5, t => { // Meilenstein einer Serie: aufsteigender Laserschuss
  t.add(0, 0.28, 0, x => Math.tanh(2 * Math.sin(TAU * (300 * x + 2600 * x * x))) * Math.exp(-x * 6) * Math.min(1, (0.28 - x) / 0.05));
  const f = svf(); t.add(0, 0.2, 0, x => 0.8 * f(noise(), 1800, 0.6, 'ba') * Math.exp(-x * 22));
}, 0.3);
fx('ufo', 2.4, 0.5, t => { // Traktorstrahl: eierndes Theremin, das nach oben weggesaugt wird
  const f = svf(); let ph = 0;
  t.add(0, 2.3, 0, x => { const u = x / 2.3; ph += (190 + 900 * u ** 3) * 2 ** (0.35 * Math.sin(TAU * (6 + 7 * u) * x)) / SR; return (Math.sin(TAU * ph + 1.6 * Math.sin(TAU * ph * 0.5)) + 0.5 * f(noise(), 500 + 5000 * u * u, 0.4, 'ba') * u) * Math.min(1, x / 0.15) * Math.min(1, (2.3 - x) / 0.12); });
}, 0.4);
fx('herb', 1.3, 0.45, t => { // tief einatmen, dann flirrt es
  const f = svf(); t.add(0, 0.5, 0, x => 1.2 * f(noise(), 700 + 5200 * x, 0.5, 'ba') * Math.min(1, x / 0.2) * Math.min(1, (0.5 - x) / 0.05));
  for (let i = 0; i < 6; i++) t.add(Math.round((0.42 + i * 0.05) * SR), 0.5, i % 2 ? 0.7 : -0.7, x => 0.35 * Math.sin(TAU * hz(65 + [0, 3, 7, 8, 12, 15][i]) * x + 1.5 * Math.sin(TAU * 5 * x)) * Math.exp(-x * 7));
}, 0.4);
fx('kater', 1.7, 0.5, t => { // wie ein Plattenspieler, dem jemand den Stecker zieht
  const f = svf(); const ph = [0, 0, 0]; t.add(0, 1.6, 0, x => { const v = 2 ** (-3 * (x / 1.6) ** 1.5); let y = 0; [41, 48, 53].forEach((m, k) => { ph[k] = (ph[k] + hz(m) * v / SR) % 1; y += 2 * ph[k] - 1; }); return Math.tanh(1.5 * f(y, 200 + 2400 * v, 0.5, 'lo')) * Math.min(1, (1.6 - x) / 0.3); });
}, 0.2);
