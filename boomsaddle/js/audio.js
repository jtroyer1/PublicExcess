'use strict';
// All sound is synthesised. Three original surf instrumentals: plucked strings, spring reverb, a small kit.
// Tune notation, in sixteenths:  A4*4 = pick A4 four times (tremolo),  A4-4 = let it ring for four,  r4 = rest.
(() => {
  const { clamp, rand } = BS;
  const N = { C: 0, 'C#': 1, D: 2, 'D#': 3, E: 4, F: 5, 'F#': 6, G: 7, 'G#': 8, A: 9, 'A#': 10, B: 11 };
  const midi = n => { const m = /^([A-G]#?)(\d)$/.exec(n); return N[m[1]] + 12 * (+m[2] + 1); }, hz = m => 440 * 2 ** ((m - 69) / 12);
  const CH = { Am: [45, 52, 57, 60, 64], C: [48, 52, 55, 60, 64], Dm: [38, 50, 57, 62, 65], E: [40, 52, 56, 59, 64], Em: [40, 52, 55, 59, 64], F: [41, 53, 57, 60, 65], G: [43, 50, 55, 59, 67], 'A#': [46, 53, 58, 62, 65], A: [45, 52, 57, 61, 64], Gm: [43, 50, 55, 58, 62], B: [47, 54, 59, 63, 66], D: [38, 50, 57, 62, 66] };
  const parse = s => { const out = []; let t = 0; for (const w of s.replace(/\|/g, ' ').trim().split(/\s+/)) { let m; if ((m = /^r(\d+)$/.exec(w))) { t += +m[1]; continue; } m = /^([A-G]#?\d)([*-])(\d+)$/.exec(w); const n = midi(m[1]), l = +m[3]; if (m[2] === '*') for (let i = 0; i < l; i++) out.push([t + i, n, 1.15, i ? .72 + (i % 2) * .1 : 1]); else out.push([t, n, l, 1]); t += l; } return { ev: out, len: t }; };
  const SURF = { k: 'x.......x.x.....', s: '....x.x.....x...', h: 'x.x.x.x.x.x.x.x.' }, STOMP = { k: 'x..x..x.x..x..x.', s: '....x.......x.x.', h: 'x.x.x.x.x.x.x.x.' }, TOMS = { t: 'x.xxx.xxx.xxx.xx', k: 'x...x...x...x...', s: '............x.xx' }, GALLOP = { k: 'x...x...x...x...', s: '..xx..xx..xx..xx', h: 'x...x...x...x...' };
  const SONGS = [
    { name: 'Last Reel at Sundown', bpm: 164, order: 'ABACDB', parts: {
      A: { ch: 'Am Am Dm Em Am C F E', dr: SURF, lead: 'A4*4 E4*2 A4*2 B4*4 C5*4 | B4*2 A4*2 G4*4 A4*8 | D5*4 C5*2 A4*2 F4*4 A4*4 | B4*4 G4*4 E4*8 | A4*4 E4*2 A4*2 B4*4 C5*4 | E5*6 D5*2 C5*4 G4*4 | F4*4 A4*4 C5*4 B4*2 A4*2 | G#4*4 B4*4 E4*8' },
      B: { ch: 'F G Am Am F G E E', dr: SURF, organ: 1, lead: 'C5-6 A4-2 F4-4 A4-4 | D5-6 B4-2 G4-4 B4-4 | E5-6 C5-2 A4-8 | E5-2 D5-2 C5-2 B4-2 A4-8 | C5-6 A4-2 F4-4 C5-4 | D5-6 E5-2 D5-4 B4-4 | E5*8 D5*4 B4*4 | G#4*8 E4*8' },
      C: { ch: 'Am Am Am E', dr: TOMS, lead: 'A3-2 A3-2 C4-2 A3-2 E4-2 D4-2 C4-2 G3-2 | A3-2 A3-2 C4-2 A3-2 G3-2 E3-2 G3-4 | A3-2 A3-2 C4-2 A3-2 E4-2 G4-2 E4-2 D4-2 | E5*2 D5*2 C5*2 B4*2 A4*2 G#4*2 E4*4' },
      D: { ch: 'Dm Dm Am Am Dm F E E', dr: STOMP, organ: 1, lead: 'F5*4 E5*2 D5*2 A4*8 | F4*4 G4*4 A4*8 | E5*4 D5*2 C5*2 A4*8 | C4*4 D4*4 E4*8 | F5*4 E5*2 D5*2 F5*8 | A5*6 G5*2 F5*4 C5*4 | E5*16 | G#4*4 B4*4 D5*4 E5*4' } } },
    { name: 'Neon Undertow', bpm: 176, order: 'ABACBD', parts: {
      A: { ch: 'Em Em Am Em Em C Am B', dr: SURF, lead: 'E4-2 E4-2 G4-2 E4-2 A4-2 G4-2 E4-2 D4-2 | E4-2 E4-2 G4-2 A4-2 B4-4 r4 | A4-2 A4-2 C5-2 A4-2 E4-2 G4-2 A4-4 | G4-2 E4-2 D4-2 B3-2 E4-8 | E4-2 E4-2 G4-2 E4-2 B4-2 A4-2 G4-2 E4-2 | C5*6 B4*2 G4*4 E4*4 | A4*4 C5*4 E5*4 C5*4 | D#5*4 B4*4 F#4*8' },
      B: { ch: 'C D Em Em C D B B', dr: SURF, organ: 1, lead: 'E5*6 D5*2 C5*8 | F#5*6 E5*2 D5*8 | G5*4 F#5*2 E5*2 B4*8 | G4*4 A4*4 B4*8 | E5*6 G5*2 E5*8 | F#5*6 A5*2 F#5*8 | B4*4 D#5*4 F#5*4 A5*4 | B5*12 r4' },
      C: { ch: 'Em G Am B', dr: TOMS, lead: 'B4-3 A4-3 G4-2 E4-8 | B4-3 A4-3 G4-2 D4-8 | C5-3 B4-3 A4-2 E4-8 | D#4-2 F#4-2 B4-2 D#5-2 F#5-8' },
      D: { ch: 'Am Em Am Em Am Em B B', dr: STOMP, organ: 1, lead: 'C5-4 E5-4 A4-8 | B4-4 G4-4 E4-8 | C5-4 E5-4 A5-8 | G5-4 E5-4 B4-8 | C5*4 B4*2 A4*2 E5*8 | B4*4 A4*2 G4*2 E4*8 | F#4*4 A4*4 B4*4 D#5*4 | F#5*8 B4*8' } } },
    { name: 'Buzzard Stomp', bpm: 186, order: 'ABACBD', parts: {
      A: { ch: 'Dm Dm A# C Dm Dm Gm A', dr: GALLOP, lead: 'D4-2 D4-1 D4-1 F4-2 D4-2 A4-4 G4-2 F4-2 | D4-2 D4-1 D4-1 F4-2 G4-2 A4-8 | A#4-2 A#4-1 A#4-1 A4-2 F4-2 D4-4 F4-4 | G4-2 G4-1 G4-1 E4-2 C4-2 G4-8 | D5-2 D5-1 D5-1 C5-2 A4-2 F4-4 A4-4 | D5-2 D5-1 D5-1 F5-2 E5-2 D5-8 | A#4*4 D5*4 G4*8 | C#5*4 A4*4 E4*4 G4*4' },
      B: { ch: 'F C Dm A# F C A A', dr: SURF, organ: 1, lead: 'A4*4 C5*4 F5*8 | E5*4 C5*4 G4*8 | F5*4 E5*2 D5*2 A4*8 | A#4*4 D5*4 F5*8 | A5*6 G5*2 F5*8 | G5*6 F5*2 E5*8 | C#5*4 E5*4 A5*8 | G5*2 F5*2 E5*2 D5*2 C#5*8' },
      C: { ch: 'Dm Dm Dm A', dr: TOMS, lead: 'D4-4 r4 A3-2 C4-2 D4-4 | F4-4 r4 D4-2 C4-2 A3-4 | D4-4 r4 A4-2 G4-2 F4-4 | E4*2 F4*2 G4*2 A4*2 A#4*2 A4*2 G4*2 E4*2' },
      D: { ch: 'Gm Gm Dm Dm Gm A# A A', dr: GALLOP, organ: 1, lead: 'D5-6 A#4-2 G4-8 | G4-2 A4-2 A#4-2 C5-2 D5-8 | A4-6 F4-2 D4-8 | F4-2 G4-2 A4-2 C5-2 A4-8 | D5*6 F5*2 G5*8 | F5*6 D5*2 A#4*8 | E5*8 C#5*8 | A4*4 C#5*4 E5*4 G5*4' } } },
  ];

  class Audio {
    constructor(ctx) {
      const c = this.c = ctx, g = (v, to) => { const n = c.createGain(); n.gain.value = v; if (to) n.connect(to); return n; }; this.sr = c.sampleRate;
      const comp = c.createDynamicsCompressor(); comp.threshold.value = -14; comp.ratio.value = 5; comp.attack.value = .004; comp.release.value = .18; this.out = g(.7, c.destination); comp.connect(this.out);
      this.mus = g(.7, null); this.tone = c.createBiquadFilter(); this.tone.type = 'lowpass'; this.tone.frequency.value = 15000; this.mus.connect(this.tone); this.tone.connect(comp); this.fx = g(.8, comp);
      const verb = c.createConvolver(); verb.normalize = true; verb.buffer = this.spring(); const wet = g(.55, this.mus); verb.connect(wet); this.fxVerb = g(.22, null); const v2 = c.createConvolver(); v2.buffer = verb.buffer; this.fxVerb.connect(v2); v2.connect(this.fx);
      const drive = c.createWaveShaper(), cur = new Float32Array(1024); for (let i = 0; i < 1024; i++) { const x = i / 511.5 - 1; cur[i] = Math.tanh(x * 2.4) / 1.02; } drive.curve = cur;
      const bright = c.createBiquadFilter(); bright.type = 'peaking'; bright.frequency.value = 2900; bright.gain.value = 5; bright.Q.value = .8; this.lead = g(.62, drive); drive.connect(bright); const ld = g(.34, this.mus); bright.connect(ld); bright.connect(verb);
      this.chop = g(.26, this.mus); this.chop.connect(verb); const wob = g(.09, this.chop.gain), lfo = c.createOscillator(); lfo.frequency.value = 6.2; lfo.connect(wob); lfo.start();
      this.bass = g(.62, this.mus); this.kit = g(.62, this.mus); const kv = g(.12, verb); this.kit.connect(kv); this.org = g(.085, this.mus); const ov = g(.5, verb); this.org.connect(ov);
      this.strings = new Map(); this.noise = this.buf(1.5, () => Math.random() * 2 - 1); this.kits(); this.on = false; this.rate = 1;
    }
    buf(sec, f) { const n = Math.floor(sec * this.sr), b = this.c.createBuffer(1, n, this.sr), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = f(i / this.sr, i); return b; }
    spring() { // a splashy tank: decaying noise plus chirped repeats
      const c = this.c, n = Math.floor(1.9 * this.sr), b = c.createBuffer(2, n, this.sr); for (let ch = 0; ch < 2; ch++) { const d = b.getChannelData(ch); let lp = 0; for (let i = 0; i < n; i++) { const t = i / this.sr; lp += ((Math.random() * 2 - 1) - lp) * .42; d[i] = lp * Math.exp(-t * 3.4) * .5; } for (const base of [.037 + ch * .003, .043 + ch * .002]) for (let k = 1; k < 26; k++) { const s = Math.floor(k * base * this.sr), L = Math.floor(.026 * this.sr); for (let i = 0; i < L && s + i < n; i++) { const u = i / L; d[s + i] += Math.sin(2 * Math.PI * (3600 * u - 1500 * u * u) * .026) * Math.sin(u * Math.PI) * Math.exp(-k * base * 3) * .55 * (k % 2 ? 1 : -1); } } } return b;
    }
    pluck(m, kind) { // Karplus-Strong string
      const key = kind + m; if (this.strings.has(key)) return this.strings.get(key); const f = hz(m), sr = this.sr, P = sr / f, L = Math.floor(P), fr = P - L, ln = new Float32Array(L + 1), low = kind === 'b'; let p = 0;
      for (let i = 0; i <= L; i++) { const w = Math.random() * 2 - 1; p += (w - p) * (low ? .28 : .8); ln[i] = p; } const comb = Math.floor(L * .16); const ex = ln.slice(); for (let i = 0; i <= L; i++) ln[i] = ex[i] - .7 * ex[(i + comb) % (L + 1)];
      let i = 0; const decay = low ? .996 : Math.pow(.001, 1 / (f * 2.4)), b = this.buf(low ? 1.1 : 1.6, () => { const a = ln[i], n = ln[(i + 1) % (L + 1)], o = a * (1 - fr) + n * fr; ln[i] = (a * .5 + n * .5) * decay; i = (i + 1) % (L + 1); return o; }); const d = b.getChannelData(0); let mx = 0; for (const v of d) mx = Math.max(mx, Math.abs(v)); for (let q = 0; q < d.length; q++) d[q] *= (low ? .8 : .7) / mx * Math.min(1, q / 24) * Math.min(1, (d.length - q) / 900); this.strings.set(key, b); return b;
    }
    kits() {
      const r = () => Math.random() * 2 - 1; let lp = 0, hp = 0; this.dr = {
        k: this.buf(.3, t => Math.sin(2 * Math.PI * (48 * t + 9 * (1 - Math.exp(-t * 34)) * .25)) * Math.exp(-t * 13) + r() * Math.exp(-t * 300) * .3), s: this.buf(.26, t => { const n = r(); lp += (n - lp) * .5; return (n - lp * .6) * Math.exp(-t * 19) * .62 + Math.sin(2 * Math.PI * 196 * t) * Math.exp(-t * 26) * .5; }),
        h: this.buf(.07, t => { const n = r(), o = n - hp; hp = n; return o * .32 * Math.exp(-t * 60); }), t: this.buf(.34, t => Math.sin(2 * Math.PI * (92 * t + 3.2 * (1 - Math.exp(-t * 22)))) * Math.exp(-t * 10) * .9 + r() * Math.exp(-t * 120) * .15), c: this.buf(1.5, t => { const n = r(), o = n - hp; hp = n; return o * .4 * Math.exp(-t * 3); }) };
    }
    play(buf, t, to, vol = 1, rate = 1, dur) { const s = this.c.createBufferSource(), g = this.c.createGain(); s.buffer = buf; s.playbackRate.value = rate; g.gain.setValueAtTime(vol, t); if (dur) { g.gain.setValueAtTime(vol, t + dur); g.gain.exponentialRampToValueAtTime(.0008, t + dur + .035); } s.connect(g); g.connect(to); s.start(t); if (dur) s.stop(t + dur + .05); return s; }

    // ---- Band ------------------------------------------------------------------
    song(i, at) { const S = SONGS[i]; if (!S._) { S._ = {}; for (const k in S.parts) S._[k] = { ...S.parts[k], ch: S.parts[k].ch.split(' '), lead: parse(S.parts[k].lead) }; } this.cur = S; this.sec = 0; this.bar = 0; this.next = at ?? this.c.currentTime + .12; this.on = true; this.fresh = true; }
    stop() { this.on = false; }
    tick(ahead = .35) { if (!this.on) return; if (this.next < this.c.currentTime - .5) this.next = this.c.currentTime + .1; while (this.next < this.c.currentTime + ahead) this.barAt(); }
    barAt() {
      const S = this.cur, rt = this.rate, st = 60 / S.bpm / 4 / (rt > 1 ? 1.05 : 1), key = rt > 1 ? 1 : 0, P = S._[S.order[this.sec % S.order.length]], b = this.bar, t0 = this.next, ch = CH[P.ch[b % P.ch.length]], last = b === P.ch.length - 1, D = P.dr;
      if (this.fresh) { // pick slide to open
        for (let i = 0; i < 26; i++) this.play(this.pluck(88 - i * 1.8 | 0, 'g'), t0 + i * .02, this.lead, .32, 1, .03); this.next += .55; this.fresh = false; this.play(this.dr.c, this.next, this.kit, .7); return;
      }
      for (const [s, n, l, v] of P.lead.ev) if (s >= b * 16 && s < b * 16 + 16) this.play(this.pluck(n + key, 'g'), t0 + (s - b * 16) * st, this.lead, v * .8, 1, Math.max(.05, l * st * .96));
      for (let i = 0; i < 16; i++) {
        const t = t0 + i * st, fill = last && i >= 8; if (D.k?.[i] === 'x') this.play(this.dr.k, t, this.kit, 1); if (!fill && D.s?.[i] === 'x') this.play(this.dr.s, t, this.kit, i % 4 ? .62 : .95); if (D.h?.[i] === 'x') this.play(this.dr.h, t, this.kit, i % 4 ? .5 : .8, .95 + Math.random() * .1); if (D.t?.[i] === 'x') this.play(this.dr.t, t, this.kit, i % 4 ? .55 : .9, i > 11 ? 1.35 : 1); if (fill) this.play(i < 12 ? this.dr.s : this.dr.t, t, this.kit, .45 + (i - 8) * .06, i < 12 ? 1 : 1.5 - (i - 12) * .16);
        if (i % 2 === 0) { const f = [0, 0, 7, 0, 12, 7, 5, 7][i / 2] || 0; this.play(this.pluck(ch[0] - 12 + (P.organ ? 0 : f === 5 ? 7 : f) + key + (ch[0] < 41 ? 12 : 0), 'b'), t, this.bass, .9, 1, st * 1.7); }
      }
      for (const i of [4, 6, 12, 14]) ch.slice(2).forEach((n, k) => this.play(this.pluck(n + key, 'g'), t0 + i * st + k * .007, this.chop, .5, 1, st * 1.1));
      if (P.organ) for (const n of ch.slice(2)) for (const [m, v] of [[1, 1], [2, .55], [3, .25]]) { const o = this.c.createOscillator(), g = this.c.createGain(); o.type = 'square'; o.frequency.value = hz(n + key) * m; o.detune.setValueCurveAtTime(new Float32Array([0, 9, 0, -9, 0, 9, 0, -9, 0]), t0, st * 15.8); g.gain.setValueAtTime(0, t0); g.gain.linearRampToValueAtTime(v, t0 + .02); g.gain.setValueAtTime(v, t0 + st * 14); g.gain.linearRampToValueAtTime(0, t0 + st * 15.8); o.connect(g); g.connect(this.org); o.start(t0); o.stop(t0 + st * 16); }
      if (b === 0) this.play(this.dr.c, t0, this.kit, .55); this.next += st * 16; if (last) { this.bar = 0; this.sec++; } else this.bar++;
    }
    mood(m, dt) { const f = { ride: 15000, foot: 1500, out: 700, menu: 6000 }[m] || 15000; this.tone.frequency.value += (f - this.tone.frequency.value) * Math.min(1, dt * 5); }

    // ---- Effects -----------------------------------------------------------------
    where(p, ear) { if (!p || !ear) return [1, 0]; const dx = p.x - ear.x, dz = p.z - ear.z, d = Math.hypot(dx, dz); return [1 / (1 + (d / 17) ** 2), clamp((dx * -Math.cos(ear.yaw) + dz * Math.sin(ear.yaw)) / (d + 4), -1, 1)]; }
    bus(p, ear, v = 1) { const [g, pan] = this.where(p, ear); if (g * v < .012) return null; const n = this.c.createGain(), s = this.c.createStereoPanner(); n.gain.value = g * v; s.pan.value = pan * .8; n.connect(s); s.connect(this.fx); s.connect(this.fxVerb); return n; }
    hiss(to, t, dur, f0, f1, v, q = 1, type = 'bandpass') { const s = this.c.createBufferSource(), f = this.c.createBiquadFilter(), g = this.c.createGain(); s.buffer = this.noise; s.loop = true; s.loopStart = Math.random(); f.type = type; f.Q.value = q; f.frequency.setValueAtTime(f0, t); f.frequency.exponentialRampToValueAtTime(Math.max(30, f1), t + dur); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(.001, t + dur); s.connect(f); f.connect(g); g.connect(to); s.start(t, Math.random()); s.stop(t + dur + .02); }
    beep(to, t, dur, f0, f1, v, type = 'sine') { const o = this.c.createOscillator(), g = this.c.createGain(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur); g.gain.setValueAtTime(v, t); g.gain.exponentialRampToValueAtTime(.001, t + dur); o.connect(g); g.connect(to); o.start(t); o.stop(t + dur + .02); }
    yell(to, t, up) { const o = this.c.createOscillator(), g = this.c.createGain(), base = rand(230, 420), d = up ? .7 : .55; o.type = 'sawtooth'; o.frequency.setValueAtTime(base, t); o.frequency.linearRampToValueAtTime(base * 1.7, t + .1); o.frequency.exponentialRampToValueAtTime(base * (up ? 2.6 : .75), t + d); g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.5, t + .03); g.gain.linearRampToValueAtTime(0, t + d); for (const [f, q, v] of [[820, 7, 1], [1250, 9, .7], [2700, 10, .3]]) { const b = this.c.createBiquadFilter(), k = this.c.createGain(); b.type = 'bandpass'; b.frequency.value = f; b.Q.value = q; k.gain.value = v; o.connect(b); b.connect(k); k.connect(g); } g.connect(to); o.start(t); o.stop(t + d + .02); }
    cheer(v) { const t = this.c.currentTime, g = this.c.createGain(); g.gain.value = .5; g.connect(this.fx); for (const f of [620, 1100, 1900]) { const s = this.c.createBufferSource(), b = this.c.createBiquadFilter(), k = this.c.createGain(); s.buffer = this.noise; s.loop = true; b.type = 'bandpass'; b.frequency.value = f; b.Q.value = 1.6; k.gain.setValueAtTime(0, t); k.gain.linearRampToValueAtTime(v * .16, t + .25); k.gain.linearRampToValueAtTime(0, t + 1.5 + v); s.connect(b); b.connect(k); k.connect(g); s.start(t, Math.random()); s.stop(t + 2.6 + v); } }
    sfx(k, p, ear, a = {}) {
      const t = this.c.currentTime, b = v => this.bus(p, ear, v); let n;
      switch (k) {
        case 'fire': if ((n = b(.55))) { this.hiss(n, t, .13, 900, 4200, .7, 2); this.beep(n, t, .09, 320, 1300, .25, 'square'); } break;
        case 'attach': if ((n = b(.7))) { this.beep(n, t, .3, 1650, 1580, .3, 'triangle'); this.beep(n, t, .22, 2480, 2400, .2, 'triangle'); this.hiss(n, t, .06, 3000, 1500, .5); } break;
        case 'yank': case 'hitch': if ((n = b(.8))) { this.play(this.pluck(k === 'yank' ? 40 : 52, 'g'), t, n, .9, 1); this.play(this.pluck(k === 'yank' ? 47 : 59, 'g'), t + .05, n, .7, 1.02); this.hiss(n, t, .2, 500, 2600, .4, 3); } break;
        case 'snap': if ((n = b(.7))) { this.beep(n, t, .25, 2400, 160, .4, 'sawtooth'); this.hiss(n, t, .1, 5000, 900, .5); } break;
        case 'ram': case 'wall': if ((n = b(clamp((a.v || 20) / 30, .3, 1.2)))) { this.beep(n, t, .22, 170, 46, .9); this.hiss(n, t, .2, 1500, 240, .9, .7); this.beep(n, t, .16, 640, 520, .16, 'square'); } break;
        case 'boom': if ((n = b(1.7))) { this.hiss(n, t, 1.0, 1400, 60, 1, .5, 'lowpass'); this.beep(n, t, .7, 120, 26, 1); this.hiss(n, t + .04, .3, 3000, 500, .5); } break;
        case 'unseat': if ((n = b(1))) { this.yell(n, t); this.beep(n, t, .2, 240, 60, .6); } break; case 'out': if ((n = b(1.1))) { this.yell(n, t, true); this.beep(n, t + .05, .9, 300, 2300, .22); } break;
        case 'thump': if ((n = b(.6))) this.beep(n, t, .14, 150, 50, .8); break; case 'roll': if ((n = b(.5))) this.hiss(n, t, .28, 500, 1800, .5); break;
        case 'mount': if ((n = b(.8))) { this.hiss(n, t, .5, 200, 2200, .7); this.beep(n, t, .4, 60, 210, .5, 'sawtooth'); } break; case 'dry': this.beep(this.fx, t, .06, 500, 380, .25, 'square'); break; case 'strain': this.beep(this.fx, t, .08, 260, 420, .3, 'triangle'); break;
        case 'whoosh': if ((n = b(1.1))) this.hiss(n, t, .42, 1900, 320, .7, 1.4); break; case 'dodge': this.beep(this.fx, t, .12, 700, 1400, .25, 'triangle'); this.beep(this.fx, t + .09, .16, 1050, 2100, .25, 'triangle'); break;
        case 'land': if ((n = b(1))) { this.beep(n, t, .3, 130, 36, 1); this.hiss(n, t, .3, 900, 120, .7); } break; case 'count': this.beep(this.fx, t, .22, 440, 436, .4, 'square'); break; case 'go': this.beep(this.fx, t, .6, 880, 872, .4, 'square'); break;
        case 'ballhit': if ((n = b(clamp((a.v || 20) / 26, .3, 1.3)))) { this.beep(n, t, .26, 330, 118, .9, 'triangle'); this.beep(n, t, .1, 760, 520, .3); this.hiss(n, t, .06, 2600, 700, .5); } break;
        case 'bounce': if ((n = b(clamp((a.v || 8) / 14, .3, 1.1)))) { this.beep(n, t, .24, 150, 58, .9); this.hiss(n, t, .1, 700, 160, .4); } break;
        case 'goal': for (const [d, l] of [[0, .16], [.2, .16], [.4, .8]]) for (const f of [349, 440, 523]) this.beep(this.fx, t + d, l, f, f * .995, .13, 'sawtooth'); break;
        case 'lap': [660, 880, 1320].forEach((f, i) => this.beep(this.fx, t + i * .08, .2, f, f, .3, 'triangle')); break; case 'overtime': for (let i = 0; i < 3; i++) this.beep(this.fx, t + i * .34, .32, 330, 660, .3, 'sawtooth'); break; case 'ui': this.beep(this.fx, t, .05, 760, 900, .2, 'triangle'); break;
        case 'win': [[64, 0], [69, .11], [73, .22], [76, .33], [81, .44]].forEach(([m, d]) => this.play(this.pluck(m, 'g'), t + d, this.lead, .9, 1, .8)); break; case 'lose': [[57, 0], [56, .22], [55, .44], [52, .7]].forEach(([m, d]) => this.play(this.pluck(m, 'g'), t + d, this.lead, .8, 1, .6)); break;
      }
    }
    engine(on, speed, boost, strain) { // your own rocket, wind and cable
      if (!this.eng) { const c = this.c, mk = () => { const g = c.createGain(); g.gain.value = 0; g.connect(this.fx); return g; }, noise = () => { const s = c.createBufferSource(); s.buffer = this.noise; s.loop = true; s.start(); return s; }; const e = this.eng = { roar: mk(), hum: mk(), wire: mk(), f: c.createBiquadFilter(), o: c.createOscillator(), w: c.createOscillator() }; e.f.type = 'lowpass'; e.f.frequency.value = 300; e.f.Q.value = 1.2; noise().connect(e.f); e.f.connect(e.roar); e.o.type = 'sawtooth'; const lf = c.createBiquadFilter(); lf.type = 'lowpass'; lf.frequency.value = 420; e.o.connect(lf); lf.connect(e.hum); e.o.start(); e.w.type = 'triangle'; e.w.connect(e.wire); e.w.start(); }
      const e = this.eng, t = this.c.currentTime, s = (p, v, k = .08) => p.setTargetAtTime(v, t, k); s(e.roar.gain, on ? .14 + speed * .16 + boost * .22 : 0); s(e.f.frequency, 260 + speed * 900 + boost * 1500); s(e.hum.gain, on ? .07 + boost * .05 : 0); s(e.o.frequency, 44 + speed * 46 + boost * 30); s(e.wire.gain, strain * .045, .05); s(e.w.frequency, 420 + speed * 420 + Math.random() * 30, .04);
    }
  }
  BS.Audio = Audio; BS.SONGS = SONGS;
})();
