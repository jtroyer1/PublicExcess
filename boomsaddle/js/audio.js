'use strict';
// Sound. Everything you hear is a recording: the band was played into three tunes (audio/song*.js) and the
// effects and voices were layered from field recordings (audio/fx.js). This file decides what plays, how loud,
// how far off to the side, and gets the music out of the way when something blows up. Sources: audio/CREDITS.md
(() => {
  const { clamp, rand, pick } = BS;
  // Loop points are in seconds; each file carries a few bars past the loop so the echoes join up.
  const SONGS = [{ name: 'Last Reel at Sundown' }, { name: 'Neon Undertow' }, { name: 'Buzzard Stomp' }];
  const bytes = b64 => { const s = atob(b64), u = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) u[i] = s.charCodeAt(i); return u; };
  const script = src => new Promise((ok, no) => { const e = document.createElement('script'); e.src = src; e.onload = ok; e.onerror = () => { e.remove(); no(new Error('missing ' + src)); }; document.head.append(e); });
  const HIGH = new Set('Dot Mama Ginny Sister Vera Peggy Wanda Ada Faye Nan Iris'.split(' ')); // riders with the higher voices
  const LOUD = 26; // metres at which a sound has dropped to half
  // name: [recordings, volume, how much the pitch wanders]
  const FX = {
    fire: ['fire', 1.4, .07], attach: ['attach', 1.6, .08], yank: ['yank', 1.4, .06], hitch: ['yank', 1.3, .06], snap: ['snap', 1.5, .06], ram: ['ram', 1.55, .1], wall: ['wall', 1.3, .1], boom: ['boom', 1.25, .09],
    thump: ['thump', 1.2, .1], roll: ['roll', 1.1, .06], mount: ['mount', 1.1, .04], land: ['land', 1.2, .05], whoosh: ['whoosh', 1.3, .1], ballhit: ['clank', 1.25, .05], bounce: ['thump', 1.1, .1], zap: ['zap', 1.5, .06], skid: ['skid', .8, .08], steam: ['steam', .8, .08],
  };

  class Audio {
    constructor(ctx) {
      const c = this.c = ctx, g = (v, to) => { const n = c.createGain(); n.gain.value = v; if (to) n.connect(to); return n; };
      const lim = c.createDynamicsCompressor(); lim.threshold.value = -5; lim.knee.value = 4; lim.ratio.value = 14; lim.attack.value = .002; lim.release.value = .11; lim.connect(c.destination); this.lim = lim; this.out = g(.72, lim);
      this.tone = c.createBiquadFilter(); this.tone.type = 'lowpass'; this.tone.frequency.value = 18000; this.duck = g(1, this.out); this.tone.connect(this.duck); this.mus = g(.7, this.tone); this.fx = g(.8, this.out); this.big = g(.82, this.fx);
      const v = c.createConvolver(); v.buffer = this.room(); this.verb = g(.3, v); v.connect(this.big);
      this.bank = {}; this.sets = {}; this.live = []; this.lately = {}; this.songs = []; this.on = false; this.rate = 1; this.cur = SONGS[0]; this.ready = this.load();
    }
    room() { // an open lot with a long wall some way off
      const c = this.c, sr = c.sampleRate, n = Math.floor(1.1 * sr), b = c.createBuffer(2, n, sr); for (let ch = 0; ch < 2; ch++) { const d = b.getChannelData(ch); let lp = 0, e = 0; for (let i = 0; i < n; i++) { const t = i / sr; lp += (Math.random() * 2 - 1 - lp) * (.5 - .32 * t); d[i] = t < .018 + ch * .006 ? 0 : lp * (Math.exp(-t * 7) + (t > .16 + ch * .03 ? .7 * Math.exp(-(t - .16) * 11) : 0)); e += d[i] * d[i]; } const k = .9 / Math.sqrt(e); for (let i = 0; i < n; i++) d[i] *= k; } return b;
    }
    async load() {
      if (!BS.fxData) await script('audio/fx.js');
      await Promise.all(Object.entries(BS.fxData).map(async ([k, a]) => {
        const b = await this.c.decodeAudioData(bytes(a[0]).buffer), d = b.getChannelData(0); let i = 0; if (!a[2]) while (i < d.length && Math.abs(d[i]) < .012) i++; // skip the blank the encoder adds, so hits land on time
        this.bank[k] = { b, at: Math.max(0, i / b.sampleRate - .001), loop: a[2] ? [a[1], a[2]] : null }; const m = /^([a-z]+)\d+$/.exec(k); if (m) (this.sets[m[1]] ||= []).push(k);
      })); BS.fxData = null; for (const k in this.sets) this.sets[k].sort((p, q) => p.localeCompare(q, 'en', { numeric: true }));
    }

    // ---- Band ------------------------------------------------------------------
    async tune(i) { // one tune is held ready to play; the others stay packed
      const S = this.songs[i] ||= {}; if (!S.raw) S.raw = (async () => { if (!BS.songData?.[i]) await script(`audio/song${i}.js`); const d = BS.songData[i]; BS.songData[i] = null; S.loop = [d.a, d.b]; return bytes(d.mp3); })();
      const raw = await S.raw; if (this.buf?.i !== i) { const b = await this.c.decodeAudioData(raw.slice().buffer); this.buf = { i, b, loop: S.loop }; } return this.buf;
    }
    song(i) {
      this.cur = SONGS[i]; this.on = true; this.quiet(.12); const want = this.want = {};
      this.tune(i).then(q => { if (this.want !== want || !this.on) return; const c = this.c, s = c.createBufferSource(), g = c.createGain(); s.buffer = q.b; s.loop = true; [s.loopStart, s.loopEnd] = q.loop; s.connect(g); g.connect(this.mus); s.start(); this.deck = { s, g }; this.sped = 1; }).catch(e => { if (this.want === want) { this.on = false; this.lost = e; } });
    }
    quiet(t) { const d = this.deck, now = this.c.currentTime; this.deck = null; if (d) { d.g.gain.setValueAtTime(1, now); d.g.gain.linearRampToValueAtTime(0, now + t); d.s.stop(now + t + .02); } }
    stop() { this.on = false; this.want = null; this.quiet(.2); }
    tick() { if (this.deck && this.sped !== this.rate) { this.sped = this.rate; this.deck.s.playbackRate.setTargetAtTime(this.rate, this.c.currentTime, .4); } } // sudden death winds the band up
    mood(m, dt) { const f = { ride: 18000, foot: 7000, out: 2200, menu: 18000 }[m] || 18000; this.tone.frequency.value += (f - this.tone.frequency.value) * Math.min(1, dt * 5); }
    dip(to, hold = .25, back = .3) { const p = this.duck.gain, t = this.c.currentTime; if (t < (this.dipT || 0) && to >= this.dipV) return; this.dipT = t + hold; this.dipV = to; p.cancelScheduledValues(t); p.setTargetAtTime(to, t, .02); p.setTargetAtTime(1, t + hold, back); }

    // ---- Effects -----------------------------------------------------------------
    where(p, ear) { if (!p || !ear) return [1, 0, 0]; const dx = p.x - ear.x, dz = p.z - ear.z, d = Math.hypot(dx, dz); return [1 / (1 + (d / LOUD) ** 2), clamp((dx * -Math.cos(ear.yaw) + dz * Math.sin(ear.yaw)) / (d + 7), -1, 1), d]; }
    // Play one recording at a place. Far things are quieter, duller and wetter.
    shot(k, p, ear, v = 1, rate = 1, delay = 0) {
      const q = this.bank[k]; if (!q) return null; const [g, pan, d] = this.where(p, ear), c = this.c, t = c.currentTime + delay, vol = g * v; if (vol < .02) return null;
      this.live = this.live.filter(o => o.end > c.currentTime); if (this.live.length > 26) { const low = this.live.reduce((a, b) => b.vol < a.vol ? b : a); if (low.vol > vol) return null; try { low.s.stop(); } catch (e) { /* already over */ } this.live.splice(this.live.indexOf(low), 1); }
      const s = c.createBufferSource(), n = c.createGain(), w = c.createStereoPanner(); s.buffer = q.b; s.playbackRate.value = rate; n.gain.value = vol; w.pan.value = pan * .75; let o = n; s.connect(n);
      if (d > 30) { const f = c.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = clamp(26000 * Math.exp(-d / 48), 900, 18000); n.connect(f); o = f; }
      o.connect(w); w.connect(this.big); if (ear) { const r = c.createGain(); r.gain.value = clamp(.35 + d / 60, .35, 1.4); w.connect(r); r.connect(this.verb); }
      s.start(t, q.at); const e = { s, vol, end: t + (q.b.duration - q.at) / rate }; this.live.push(e); return e;
    }
    any(set, p, ear, v, wob = .06, delay = 0) { const a = this.sets[set]; return a && this.shot(pick(a), p, ear, v, 1 + rand(-wob, wob), delay); }
    voice(j) { // every rider keeps one scream for good
      const S = this.sets, i = BS.cast.findIndex(c => c.name === j?.name); if (!S.scream || !S.wail || !S.grunt) return null; const high = q => HIGH.has(q.name.split(' ')[0]), up = i >= 0 && high(BS.cast[i]), n = BS.cast.slice(0, Math.max(0, i)).filter(q => high(q) === up).length, a = up ? S.wail : S.scream;
      return { scream: a[n % a.length], grunt: S.grunt[n % S.grunt.length], rate: [1, .92, 1.09][Math.floor(n / a.length) % 3], up: up ? 1.28 : 1 };
    }
    yell(j, p, ear, v = 1, k = 'scream') { const q = this.voice(j); return q && this.shot(q[k], p, ear, v, q.rate * (k === 'grunt' ? q.up : 1) * rand(.97, 1.04), k === 'scream' ? .03 : 0); }
    cheer(v) { this.any('cheer', null, null, clamp(v, .2, 1.6) * .55, .04); }
    sfx(k, p, ear, a = {}) {
      const c = this.c, t = c.currentTime, F = FX[k]; if (c.state === 'suspended') return; const tag = k + (a.j ? a.j.id : ''); if (t - (this.lately[tag] ?? -9) < .05) return; this.lately[tag] = t;
      const near = p && ear ? this.where(p, ear)[0] : 1, hard = k === 'ram' || k === 'wall' ? clamp((a.v || 20) / 26, .35, 1.25) : k === 'ballhit' ? clamp((a.v || 20) / 24, .35, 1.3) : k === 'bounce' ? clamp((a.v || 8) / 12, .3, 1.1) : 1;
      if (F) this.any(F[0], p, ear, F[1] * hard, F[2]) || (this.bank[F[0]] && this.shot(F[0], p, ear, F[1] * hard, 1 + rand(-F[2], F[2])));
      switch (k) {
        case 'boom': if (near > .15) this.dip(1 - .55 * near, .5, .45); break;
        case 'wall': if (hard > .8) this.any('skid', p, ear, .5, .08, .05); break;
        case 'unseat': this.any('thump', p, ear, 1.1); this.yell(a.j, p, ear, 1.9); if (near > .3) this.dip(1 - .45 * near, .8, .4); break;
        case 'out': this.any('thump', p, ear, 1.2); this.any('ram', p, ear, .5); this.yell(a.j, p, ear, 2); if (near > .3) this.dip(1 - .5 * near, .9, .4); break;
        case 'zap': if (a.j) this.yell(a.j, p, ear, 1.6); if (near > .3) this.dip(1 - .4 * near, .5, .4); break;
        case 'oof': this.any('thump', p, ear, .9); if (a.j) this.yell(a.j, p, ear, 1.3, 'grunt'); break;
        case 'roll': if (a.j) this.yell(a.j, p, ear, .5, 'grunt'); break;
        case 'dry': this.shot('dry', null, null, .8); break; case 'strain': this.shot('strain', null, null, .6, rand(.9, 1.15)); break; case 'dodge': this.any('whoosh', null, null, .9); break; case 'ui': this.shot('ui', null, null, .7, rand(.96, 1.04)); break;
        case 'count': this.shot('clank0', null, null, .8, 1.1); break; case 'go': this.shot('horn', null, null, .9, 1.12); this.shot('mount', null, null, .8, .9); break; case 'lap': this.shot('clank0', null, null, .7, 1.3); this.shot('clank0', null, null, .8, 1.74, .16); break;
        case 'goal': this.shot('horn', null, null, 1); this.shot('horn', null, null, .5, 1.26, .02); this.dip(.4, 1.7, .5); break; case 'overtime': this.shot('siren', null, null, 1); this.dip(.55, 2.4, .6); break;
        case 'win': case 'lose': this.dip(.02, 2.9, .5); this.shot(k, null, null, 1.1); break;
      }
    }
    // A sound that keeps going: an engine, a flame, a cable under load.
    hum(k, to, rate = 1) { const q = this.bank[k]; if (!q) return null; const c = this.c, s = c.createBufferSource(), g = c.createGain(); s.buffer = q.b; s.loop = true; [s.loopStart, s.loopEnd] = q.loop; s.playbackRate.value = rate; g.gain.value = 0; s.connect(g); g.connect(to); s.start(0, q.loop[0] + Math.random() * (q.loop[1] - q.loop[0])); return { s, g }; }
    engine(on, speed, boost, strain, zap = 0) { // your own rocket and cable
      const e = this.eng ||= {}, t = this.c.currentTime, set = (p, v, k = .08) => p.setTargetAtTime(v, t, k); for (const k of ['engine', 'burn', 'scrape', 'crowd', 'arc']) e[k] ||= this.hum(k, this.fx); if (!e.engine || !e.burn || !e.scrape || !e.crowd || !e.arc) return; // still unpacking
      set(e.engine.g.gain, on ? .3 + speed * .22 : 0); set(e.engine.s.playbackRate, .78 + speed * .5 + boost * .12); set(e.burn.g.gain, on ? .06 + speed * .1 + boost * .42 : 0, boost ? .04 : .16); set(e.burn.s.playbackRate, .85 + speed * .25 + boost * .2);
      set(e.scrape.g.gain, on ? strain * .4 : 0, .04); set(e.scrape.s.playbackRate, .8 + speed * .5); set(e.crowd.g.gain, this.crowd || 0, .5);
      set(e.arc.g.gain, zap ? .25 + (zap / 3) ** 2 * 1.5 : 0, .04); set(e.arc.s.playbackRate, .75 + zap * .3); // the ball's current on its way up your line
    }
    // The nearest rivals' rockets, bending in pitch as they come and go.
    traffic(list, ear, v) {
      const T = this.cars ||= [], t = this.c.currentTime, by = list.map(r => ({ r, d: Math.hypot(r.p.x - ear.x, r.p.z - ear.z) })).filter(o => o.d < 75).sort((a, b) => a.d - b.d).slice(0, 5);
      if (!T.length) { if (!this.bank.engine || !this.bank.burn) return; for (let i = 0; i < 5; i++) { const w = this.c.createStereoPanner(); w.connect(this.fx); T.push({ w, h: this.hum(i % 2 ? 'burn' : 'engine', w, 1), base: .88 + i * .07, r: null }); } }
      for (const q of T) if (q.r && !by.some(o => o.r === q.r)) { q.r = null; q.h.g.gain.setTargetAtTime(0, t, .09); q.free = t + .3; }
      for (const o of by) { const q = T.find(z => z.r === o.r) || T.find(z => !z.r && !(z.free > t)); if (!q) continue; q.r = o.r; const [, pan] = this.where(o.r.p, ear), rx = (o.r.p.x - ear.x) / (o.d + .5), rz = (o.r.p.z - ear.z) / (o.d + .5), away = (o.r.v.x - v.x) * rx + (o.r.v.z - v.z) * rz, sp = Math.hypot(o.r.v.x, o.r.v.z) / 45; q.h.g.gain.setTargetAtTime((.2 + sp * .36) / (1 + (o.d / 13) ** 2), t, .05); q.w.pan.setTargetAtTime(pan * .85, t, .05); q.h.s.playbackRate.setTargetAtTime(q.base * (.8 + sp * .4) * clamp(1 / (1 + away / 170), .72, 1.4), t, .05); }
    }
  }
  BS.Audio = Audio; BS.SONGS = SONGS;
})();
