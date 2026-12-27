'use strict';
// All sound is synthesised. Three original surf instrumentals. The guitar is wired the way the old records
// were: string, into a spring tank, into a small amp on the edge of breaking up, doubled left and right.
// Tune notation, in sixteenths:  A4*4 = pick A4 four times (tremolo),  A4-4 = let it ring for four,  r4 = rest.
// Long notes get the whammy bar; a ringing note that opens a phrase slides up into place.
(() => {
  const { clamp, rand } = BS;
  const N = { C: 0, 'C#': 1, D: 2, 'D#': 3, E: 4, F: 5, 'F#': 6, G: 7, 'G#': 8, A: 9, 'A#': 10, B: 11 };
  const midi = n => { const m = /^([A-G]#?)(\d)$/.exec(n); return N[m[1]] + 12 * (+m[2] + 1); }, hz = m => 440 * 2 ** ((m - 69) / 12);
  const CH = { Am: [45, 52, 57, 60, 64], C: [48, 52, 55, 60, 64], Dm: [38, 50, 57, 62, 65], E: [40, 52, 56, 59, 64], Em: [40, 52, 55, 59, 64], F: [41, 53, 57, 60, 65], G: [43, 50, 55, 59, 67], 'A#': [46, 53, 58, 62, 65], A: [45, 52, 57, 61, 64], Gm: [43, 50, 55, 58, 62], B: [47, 54, 59, 63, 66], D: [38, 50, 57, 62, 66] };
  const parse = s => { const out = []; let t = 0, open = 1; for (const w of s.trim().split(/\s+/)) { let m; if (w === '|') { open = 1; continue; } if ((m = /^r(\d+)$/.exec(w))) { t += +m[1]; continue; } m = /^([A-G]#?\d)([*-])(\d+)$/.exec(w); const n = midi(m[1]), l = +m[3]; if (m[2] === '*') for (let i = 0; i < l; i++) out.push([t + i, n, 1.1, i % 4 === 0 ? 1 : i % 2 ? .74 : .86]); else out.push([t, n, l, 1, open && l > 1]); t += l; open = 0; } return { ev: out, len: t }; };
  // k kick, s snare, h hat, r ride, t toms (1 high, 2 middle, 3 floor)
  const SURF = { k: 'x.......x.x.....', s: '....x.x.....x...', r: 'x.x.x.x.x.x.x.x.' }, STOMP = { k: 'x..x..x.x..x..x.', s: '....x.......x.x.', r: 'x...x.x.x...x.x.' }, TOMS = { t: '3.333.323.332.12', k: 'x...x...x...x...' }, GALLOP = { k: 'x.xxx.xxx.xxx.xx', s: '....x.......x...', h: 'x...x...x...x...', t: '3...............' };
  const SONGS = [
    { name: 'Last Reel at Sundown', bpm: 164, order: 'ABACDB', parts: {
      A: { ch: 'Am Am Dm Em Am C F E', dr: SURF, lead: 'A4*4 E4*2 A4*2 B4*4 C5*4 | B4*2 A4*2 G4*4 A4*8 | D5*4 C5*2 A4*2 F4*4 A4*4 | B4*4 G4*4 E4*8 | A4*4 E4*2 A4*2 B4*4 C5*4 | E5*6 D5*2 C5*4 G4*4 | F4*4 A4*4 C5*4 B4*2 A4*2 | G#4*4 B4*4 E4*8' },
      B: { ch: 'F G Am Am F G E E', dr: SURF, organ: 1, lead: 'C5-6 A4-2 F4-4 A4-4 | D5-6 B4-2 G4-4 B4-4 | E5-6 C5-2 A4-8 | E5-2 D5-2 C5-2 B4-2 A4-8 | C5-6 A4-2 F4-4 C5-4 | D5-6 E5-2 D5-4 B4-4 | E5*8 D5*4 B4*4 | G#4*8 E4*8' },
      C: { ch: 'Am Am Am E', dr: TOMS, bare: 1, lead: 'A3-2 A3-2 C4-2 A3-2 E4-2 D4-2 C4-2 G3-2 | A3-2 A3-2 C4-2 A3-2 G3-2 E3-2 G3-4 | A3-2 A3-2 C4-2 A3-2 E4-2 G4-2 E4-2 D4-2 | E5*2 D5*2 C5*2 B4*2 A4*2 G#4*2 E4*4' },
      D: { ch: 'Dm Dm Am Am Dm F E E', dr: STOMP, organ: 1, lead: 'F5*4 E5*2 D5*2 A4*8 | F4*4 G4*4 A4*8 | E5*4 D5*2 C5*2 A4*8 | C4*4 D4*4 E4*8 | F5*4 E5*2 D5*2 F5*8 | A5*6 G5*2 F5*4 C5*4 | E5*16 | G#4*4 B4*4 D5*4 E5*4' } } },
    { name: 'Neon Undertow', bpm: 176, order: 'ABACBD', parts: {
      A: { ch: 'Em Em Am Em Em C Am B', dr: SURF, oct: -1, lead: 'E4-2 E4-2 G4-2 E4-2 A4-2 G4-2 E4-2 D4-2 | E4-2 E4-2 G4-2 A4-2 B4-4 r4 | A4-2 A4-2 C5-2 A4-2 E4-2 G4-2 A4-4 | G4-2 E4-2 D4-2 B3-2 E4-8 | E4-2 E4-2 G4-2 E4-2 B4-2 A4-2 G4-2 E4-2 | C5*6 B4*2 G4*4 E4*4 | A4*4 C5*4 E5*4 C5*4 | D#5*4 B4*4 F#4*8' },
      B: { ch: 'C D Em Em C D B B', dr: SURF, organ: 1, lead: 'E5*6 D5*2 C5*8 | F#5*6 E5*2 D5*8 | G5*4 F#5*2 E5*2 B4*8 | G4*4 A4*4 B4*8 | E5*6 G5*2 E5*8 | F#5*6 A5*2 F#5*8 | B4*4 D#5*4 F#5*4 A5*4 | B5*12 r4' },
      C: { ch: 'Em G Am B', dr: TOMS, bare: 1, lead: 'B4-3 A4-3 G4-2 E4-8 | B4-3 A4-3 G4-2 D4-8 | C5-3 B4-3 A4-2 E4-8 | D#4-2 F#4-2 B4-2 D#5-2 F#5-8' },
      D: { ch: 'Am Em Am Em Am Em B B', dr: STOMP, organ: 1, lead: 'C5-4 E5-4 A4-8 | B4-4 G4-4 E4-8 | C5-4 E5-4 A5-8 | G5-4 E5-4 B4-8 | C5*4 B4*2 A4*2 E5*8 | B4*4 A4*2 G4*2 E4*8 | F#4*4 A4*4 B4*4 D#5*4 | F#5*8 B4*8' } } },
    { name: 'Buzzard Stomp', bpm: 186, order: 'ABACBD', parts: {
      A: { ch: 'Dm Dm A# C Dm Dm Gm A', dr: GALLOP, lead: 'D4-2 D4-1 D4-1 F4-2 D4-2 A4-4 G4-2 F4-2 | D4-2 D4-1 D4-1 F4-2 G4-2 A4-8 | A#4-2 A#4-1 A#4-1 A4-2 F4-2 D4-4 F4-4 | G4-2 G4-1 G4-1 E4-2 C4-2 G4-8 | D5-2 D5-1 D5-1 C5-2 A4-2 F4-4 A4-4 | D5-2 D5-1 D5-1 F5-2 E5-2 D5-8 | A#4*4 D5*4 G4*8 | C#5*4 A4*4 E4*4 G4*4' },
      B: { ch: 'F C Dm A# F C A A', dr: SURF, organ: 1, lead: 'A4*4 C5*4 F5*8 | E5*4 C5*4 G4*8 | F5*4 E5*2 D5*2 A4*8 | A#4*4 D5*4 F5*8 | A5*6 G5*2 F5*8 | G5*6 F5*2 E5*8 | C#5*4 E5*4 A5*8 | G5*2 F5*2 E5*2 D5*2 C#5*8' },
      C: { ch: 'Dm Dm Dm A', dr: TOMS, bare: 1, lead: 'D4-4 r4 A3-2 C4-2 D4-4 | F4-4 r4 D4-2 C4-2 A3-4 | D4-4 r4 A4-2 G4-2 F4-4 | E4*2 F4*2 G4*2 A4*2 A#4*2 A4*2 G4*2 E4*2' },
      D: { ch: 'Gm Gm Dm Dm Gm A# A A', dr: GALLOP, organ: 1, lead: 'D5-6 A#4-2 G4-8 | G4-2 A4-2 A#4-2 C5-2 D5-8 | A4-6 F4-2 D4-8 | F4-2 G4-2 A4-2 C5-2 A4-8 | D5*6 F5*2 G5*8 | F5*6 D5*2 A#4*8 | E5*8 C#5*8 | A4*4 C#5*4 E5*4 G5*4' } } },
  ];

  class Audio {
    constructor(ctx) {
      const c = this.c = ctx, g = (v, to) => { const n = c.createGain(); n.gain.value = v; if (to) n.connect(to); return n; }; this.sr = c.sampleRate;
      const comp = c.createDynamicsCompressor(); comp.threshold.value = -14; comp.ratio.value = 5; comp.attack.value = .004; comp.release.value = .18; this.out = g(.7, c.destination); const lim = c.createDynamicsCompressor(); lim.threshold.value = -5; lim.knee.value = 0; lim.ratio.value = 20; lim.attack.value = .001; lim.release.value = .08; comp.connect(lim); lim.connect(this.out);
      this.mus = g(.7, null); this.tone = c.createBiquadFilter(); this.tone.type = 'lowpass'; this.tone.frequency.value = 15000; this.mus.connect(this.tone); this.tone.connect(comp); this.fx = g(.8, g(1.6, comp));
      const filt = (type, f, q, gain) => { const n = c.createBiquadFilter(); n.type = type; n.frequency.value = f; if (q) n.Q.value = q; if (gain) n.gain.value = gain; return n; }, chain = (...n) => { for (let i = 1; i < n.length; i++) n[i - 1].connect(n[i]); return n[0]; }, conv = b => { const n = c.createConvolver(); n.normalize = false; n.buffer = b; return n; }, pan = v => { const n = c.createStereoPanner(); n.pan.value = v; return n; };
      const sat = k => { const w = c.createWaveShaper(), y = new Float32Array(2048); for (let i = 0; i < 2048; i++) { const x = i / 1023.5 - 1; y[i] = Math.tanh(x * k + .12) - Math.tanh(.12); } w.curve = y; w.oversample = '2x'; return w; };
      const tank = this.spring(), room = this.room(); this.fxVerb = g(.16, null); chain(this.fxVerb, conv(room), g(.5, this.fx));
      const band = g(.54, this.mus);
      // Lead: the tank comes before the amp, so the splash gets driven too. One amp each side, one a hair late.
      this.lead = g(1, null); const pre = filt('highpass', 140), mix = g(1, null); this.lead.connect(pre); pre.connect(g(.8, mix)); chain(pre, conv(tank), g(1.5, mix));
      for (const [side, k, ms, v] of [[-.55, 2.3, 0, .42], [.55, 2.7, .013, .38]]) { const d = c.createDelay(.05), p = pan(side); d.delayTime.value = ms; p.connect(band); chain(mix, d, filt('peaking', 750, .8, -2.5), sat(k), filt('peaking', 2500 + side * 450, .9, 5), filt('highpass', 130), filt('lowpass', 6000, .6), g(v, p)); }
      // Rhythm: clean, dry-ish, amp tremolo throbbing underneath.
      this.chop = g(.85, null); const thr = g(.78, null), wob = g(.22, thr.gain), lfo = c.createOscillator(); lfo.frequency.value = 5.8; lfo.connect(wob); lfo.start(); const cp = pan(-.32); chain(this.chop, filt('highpass', 260), sat(1.4), filt('peaking', 2200, .8, 4), thr, cp); cp.connect(band); chain(thr, conv(tank), g(.5, band));
      this.bass = g(.9, null); chain(this.bass, sat(1.7), filt('lowpass', 1500, .7), filt('peaking', 95, .9, 4), g(1, band));
      this.kit = g(1, null); const kb = sat(1.25); this.kit.connect(kb); kb.connect(g(.86, band)); chain(kb, filt('highpass', 160), conv(room), g(.34, band));
      this.org = g(.12, null); chain(this.org, filt('lowpass', 3400), pan(.3), band); chain(this.org, conv(tank), g(.3, band));
      this.strings = new Map(); this.noise = this.buf(1.5, () => Math.random() * 2 - 1); this.kits(); this.on = false; this.rate = 1;
    }
    buf(sec, f) { const n = Math.floor(sec * this.sr), b = this.c.createBuffer(1, n, this.sr), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = f(i / this.sr, i); return b; }
    spring() { // Three springs. Each trip down the wire smears the high notes behind the low ones: that is the drip.
      const sr = this.sr, n = Math.floor(2.1 * sr), b = this.c.createBuffer(2, n, sr), M = Math.max(2, Math.round(sr / 9400));
      for (let ch = 0; ch < 2; ch++) {
        const d = b.getChannelData(ch);
        for (const [ms, a, fb, v] of ch ? [[41.3, .62, -.76, 1], [35.1, .58, -.72, .8]] : [[39.2, .62, -.77, 1], [33.4, .58, -.73, .8]]) {
          const D = Math.floor(ms / 1000 * sr), K = 42, y = new Float32Array(n), x = new Float32Array(K * M), z = new Float32Array(K * M); let q = 0;
          for (let i = 0; i < n; i++) { let u = (i < 3 ? 1 : 0) + (i >= D ? fb * y[i - D] : 0); for (let k = 0; k < K; k++) { const o = k * M + q, w = a * u + x[o] - a * z[o]; x[o] = u; z[o] = w; u = w; } q = (q + 1) % M; y[i] = u; }
          for (let i = 0; i < n; i++) d[i] += y[i] * v;
        }
        let l1 = 0, l2 = 0, l3 = 0, h = 0, e = 0; for (let i = 0; i < n; i++) { const k = .46; l1 += (d[i] - l1) * k; l2 += (l1 - l2) * k; l3 += (l2 - l3) * k; h += (l3 - h) * .022; d[i] = (l3 - h) * Math.min(1, (n - i) / 9000); e += d[i] * d[i]; }
        const m = .72 / Math.sqrt(e); for (let i = 0; i < n; i++) d[i] *= m;
      } return b;
    }
    room() { const n = Math.floor(.42 * this.sr), b = this.c.createBuffer(2, n, this.sr); for (let ch = 0; ch < 2; ch++) { const d = b.getChannelData(ch); let lp = 0, e = 0; for (let i = 0; i < n; i++) { const t = i / this.sr; lp += (Math.random() * 2 - 1 - lp) * .5; d[i] = lp * Math.exp(-t * 13) * Math.min(1, i / 200); e += d[i] * d[i]; } for (let i = 0; i < n; i++) d[i] *= .8 / Math.sqrt(e); } return b; }
    pluck(m, kind) { // A string: two slightly mistuned loops of noise, picked near the bridge. g lead, r rhythm, m muted, b bass
      const key = kind + m; if (this.strings.has(key)) return this.strings.get(key); const f0 = hz(m), sr = this.sr, low = kind === 'b', sec = { g: 2.2, r: 1.4, m: .35, b: 1.2 }[kind], out = new Float32Array(Math.floor(sec * sr));
      for (const cents of low ? [0] : [-1.6, 1.8]) {
        const f = f0 * 2 ** (cents / 1200), damp = { g: .22, r: .16, m: .42, b: .34 }[kind], P = sr / f - damp / (1 - damp), N = Math.floor(P), fr = P - N, ln = new Float32Array(N + 1), t60 = { g: 3.6, r: 2.4, m: .22, b: 2 }[kind] * (220 / f) ** .35, k = Math.pow(.001, 1 / (f * t60)); let p = 0;
        for (let i = 0; i <= N; i++) { p += (Math.random() * 2 - 1 - p) * { g: .85, r: .95, m: .6, b: .3 }[kind]; ln[i] = p; } const ex = ln.slice(), cb = Math.max(1, Math.floor(N * .13)); for (let i = 0; i <= N; i++) ln[i] = ex[i] - .85 * ex[(i + cb) % (N + 1)];
        let i = 0, last = 0; for (let q = 0; q < out.length; q++) { const a = ln[i], b = ln[(i + 1) % (N + 1)], o = a * fr + b * (1 - fr); last = o * (1 - damp) + last * damp; ln[i] = last * k; i = (i + 1) % (N + 1); out[q] += o; }
      }
      let mx = 0; for (const v of out) mx = Math.max(mx, Math.abs(v)); let e = 0; const b = this.buf(sec, (t, q) => { const v = out[q] / mx * Math.min(1, q / 10) * Math.min(1, (out.length - q) / 900); if (t < .12) e += v * v; return v; }), d = b.getChannelData(0), g = Math.min(1.6, .24 / Math.sqrt(e / (.12 * sr))); for (let q = 0; q < d.length; q++) d[q] *= g; this.strings.set(key, b); return b;
    }
    kits() {
      const r = () => Math.random() * 2 - 1; let a = 0, b = 0, c = 0; const hi = k => { const n = r(); a += (n - a) * k; return n - a; }, metal = t => { let v = 0; for (const f of [2210, 3170, 3970, 4630, 5530, 6890]) v += Math.sign(Math.sin(2 * Math.PI * f * t + f)); return v / 6; };
      this.dr = {
        k: this.buf(.32, t => Math.tanh(1.9 * Math.sin(2 * Math.PI * (54 * t + 2.3 * (1 - Math.exp(-t * 46)))) * Math.exp(-t * 11)) + r() * Math.exp(-t * 420) * .5),
        s: this.buf(.34, t => { const w = hi(.32); b += (w - b) * .7; return b * (Math.exp(-t * 15) * .75 + Math.exp(-t * 90) * .6) + (Math.sin(2 * Math.PI * (188 * t + .5 * (1 - Math.exp(-t * 60)))) * .65 + Math.sin(2 * Math.PI * 331 * t) * .32) * Math.exp(-t * 21); }),
        h: this.buf(.08, t => (hi(.75) * .5 + metal(t) * .25) * Math.exp(-t * 58)), r: this.buf(.7, t => { const m = metal(t); c += (m - c) * .5; return (m - c) * .5 * Math.exp(-t * 7) + hi(.8) * .22 * Math.exp(-t * 12) + Math.sin(2 * Math.PI * 3350 * t) * .1 * Math.exp(-t * 30); }),
        t: this.buf(.55, t => Math.tanh(1.5 * Math.sin(2 * Math.PI * (84 * t + 1.7 * (1 - Math.exp(-t * 30)))) * Math.exp(-t * 7.5)) * .95 + r() * Math.exp(-t * 150) * .3),
        c: this.buf(2, t => (hi(.7) * .55 + metal(t * 1.13) * .16) * (Math.exp(-t * 2.4) * .8 + Math.exp(-t * 14) * .4)), p: this.buf(.012, t => hi(.5) * Math.exp(-t * 420)),
      };
    }
        play(buf, t, to, vol = 1, rate = 1, dur) { const s = this.c.createBufferSource(), g = this.c.createGain(); s.buffer = buf; s.playbackRate.value = rate; g.gain.setValueAtTime(vol, t); if (dur) { g.gain.setValueAtTime(vol, t + dur); g.gain.exponentialRampToValueAtTime(.0008, t + dur + .035); } s.connect(g); g.connect(to); s.start(t); if (dur) s.stop(t + dur + .05); return s; }

    // ---- Band ------------------------------------------------------------------
    song(i, at) { const S = SONGS[i]; if (!S._) { S._ = {}; for (const k in S.parts) S._[k] = { ...S.parts[k], ch: S.parts[k].ch.split(' '), lead: parse(S.parts[k].lead) }; } this.cur = S; this.sec = 0; this.bar = 0; this.next = at ?? this.c.currentTime + .12; this.on = true; this.fresh = true; }
    stop() { this.on = false; }
    tick(ahead = .35) { if (!this.on) return; if (this.next < this.c.currentTime - .5) this.next = this.c.currentTime + .1; while (this.next < this.c.currentTime + ahead) this.barAt(); }
    pick(n, t, dur, v, slide) { // one stroke on the lead guitar, with the bar on long notes
      const o = this.play(this.pluck(n, 'g'), t, this.lead, v, 1, dur), p = o.playbackRate; this.play(this.dr.p, t, this.lead, v * .5);
      if (dur > .42) { const k = 48, y = new Float32Array(k); for (let i = 0; i < k; i++) { const s = i / (k - 1) * dur, end = dur > .8 ? clamp((s - dur + .26) / .24, 0, 1) : 0; y[i] = 2 ** ((slide ? -2 * Math.max(0, 1 - s / .07) : 0) / 12 + (.28 * Math.sin(2 * Math.PI * 5.4 * s) * clamp((s - .16) / .3, 0, 1) - 1.6 * end) / 12); } p.setValueCurveAtTime(y, t, dur); }
      else if (slide) { p.setValueAtTime(2 ** (-2 / 12), t); p.exponentialRampToValueAtTime(1, t + .06); }
    }
    hit(k, t, v, rate = 1) { this.play(this.dr[k], t + Math.random() * .004, this.kit, v, rate); }
    barAt() {
      const S = this.cur, rt = this.rate, st = 60 / S.bpm / 4 / (rt > 1 ? 1.05 : 1), key = rt > 1 ? 1 : 0, P = S._[S.order[this.sec % S.order.length]], b = this.bar, t0 = this.next, ch = CH[P.ch[b % P.ch.length]], last = b === P.ch.length - 1, D = P.dr, root = ch[0] - 12 + key + (ch[0] < 41 ? 12 : 0);
      if (this.fresh) { // the opening: a tremolo-picked slide down the low string while the drums roll in
        const lo = ch[0] + key; for (let i = 0; i < 22; i++) { const n = lo + 24 - 24 * Math.min(1, i / 19) ** 1.15; this.pick(Math.round(n), t0 + i * st, st * 1.05, i % 2 ? .72 : .92); }
        for (let i = 8; i < 24; i++) this.hit(i < 16 ? 's' : 't', t0 + i * st, .3 + (i - 8) * .045, i < 16 ? 1 : 1.75 - (i - 16) * .09); this.hit('k', t0, 1); this.hit('c', t0, .7); this.next += st * 24; this.fresh = false; return;
      }
      for (const [s, n, l, v, slide] of P.lead.ev) if (s >= b * 16 && s < b * 16 + 16) this.pick(n + key + 12 * (P.oct || 0), t0 + (s - b * 16) * st, Math.max(.05, l * st * .98), v * (l > 2 ? .95 : .86), slide);
      for (let i = 0; i < 16; i++) {
        const t = t0 + i * st, on = (k, i) => D[k] && D[k][i] !== '.', fill = last && i >= 8;
        if (on('k', i)) this.hit('k', t, 1); if (!fill && on('s', i)) this.hit('s', t, i % 4 ? .78 : 1); if (on('h', i)) this.hit('h', t, i % 4 ? .5 : .8); if (on('r', i)) this.hit('r', t, i % 4 ? .42 : .66);
        if (on('t', i) && !fill) this.hit('t', t, i % 4 ? .62 : .95, { 1: 1.75, 2: 1.35, 3: 1 }[D.t[i]]);
        if (fill) this.hit(i < 12 ? 's' : 't', t, .55 + (i - 8) * .06, i < 12 ? 1 : 1.75 - (i - 12) * .22);
        if (i % 2 === 0) { const f = [0, 0, 7, 0, 12, 7, 5, 7][i / 2]; this.play(this.pluck(root + (P.organ ? 0 : f === 5 ? 7 : f), 'b'), t, this.bass, i % 4 ? .8 : 1, 1, st * 1.8); }
        if (!P.bare && i % 2 === 0 && ![4, 12].includes(i)) this.play(this.pluck(ch[0] + key + (ch[0] < 45 ? 12 : 0), 'm'), t, this.chop, .55, 1, st * 1.4); // muted chug between the chops
      }
      if (!P.bare) for (const i of [4, 12]) ch.slice(1).forEach((n, k) => this.play(this.pluck(n + key, 'r'), t0 + i * st + k * .009, this.chop, .62, 1, st * (i === 12 ? 3.4 : 2.2))); else this.play(this.pluck(root + 12, 'r'), t0, this.chop, .8, 1, st * 12);
      if (P.organ) for (const n of ch.slice(2)) for (const [m, v] of [[1, 1], [2, .55], [3, .25]]) { const o = this.c.createOscillator(), g = this.c.createGain(); o.type = 'square'; o.frequency.value = hz(n + key) * m; o.detune.setValueCurveAtTime(new Float32Array([0, 9, 0, -9, 0, 9, 0, -9, 0]), t0, st * 15.8); g.gain.setValueAtTime(0, t0); g.gain.linearRampToValueAtTime(v, t0 + .02); g.gain.setValueAtTime(v, t0 + st * 14); g.gain.linearRampToValueAtTime(0, t0 + st * 15.8); o.connect(g); g.connect(this.org); o.start(t0); o.stop(t0 + st * 16); }
      if (b === 0) this.hit('c', t0, .8); this.next += st * 16; if (last) { this.bar = 0; this.sec++; } else this.bar++;
    }
    mood(m, dt) { const f = { ride: 15000, foot: 5200, out: 1800, menu: 15000 }[m] || 15000; this.tone.frequency.value += (f - this.tone.frequency.value) * Math.min(1, dt * 5); }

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
        case 'win': [[64, 0], [69, .11], [73, .22], [76, .33], [81, .44]].forEach(([m, d]) => this.pick(m, t + d, .8, .9)); break; case 'lose': [[57, 0], [56, .22], [55, .44], [52, .7]].forEach(([m, d]) => this.pick(m, t + d, .7, .85)); break;
      }
    }
    engine(on, speed, boost, strain) { // your own rocket, wind and cable
      if (!this.eng) { const c = this.c, mk = () => { const g = c.createGain(); g.gain.value = 0; g.connect(this.fx); return g; }, noise = () => { const s = c.createBufferSource(); s.buffer = this.noise; s.loop = true; s.start(); return s; }; const e = this.eng = { roar: mk(), hum: mk(), wire: mk(), f: c.createBiquadFilter(), o: c.createOscillator(), w: c.createOscillator() }; e.f.type = 'lowpass'; e.f.frequency.value = 300; e.f.Q.value = 1.2; noise().connect(e.f); e.f.connect(e.roar); e.o.type = 'sawtooth'; const lf = c.createBiquadFilter(); lf.type = 'lowpass'; lf.frequency.value = 420; e.o.connect(lf); lf.connect(e.hum); e.o.start(); e.w.type = 'triangle'; e.w.connect(e.wire); e.w.start(); }
      const e = this.eng, t = this.c.currentTime, s = (p, v, k = .08) => p.setTargetAtTime(v, t, k); s(e.roar.gain, on ? .08 + speed * .1 + boost * .16 : 0); s(e.f.frequency, 260 + speed * 900 + boost * 1500); s(e.hum.gain, on ? .045 + boost * .035 : 0); s(e.o.frequency, 44 + speed * 46 + boost * 30); s(e.wire.gain, strain * .045, .05); s(e.w.frequency, 420 + speed * 420 + Math.random() * 30, .04);
    }
  }
  BS.Audio = Audio; BS.SONGS = SONGS;
})();
