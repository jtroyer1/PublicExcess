'use strict';
// The game itself: rockets, cables, riders on foot, and who is still in. No drawing here.
// Heading: forward = (sin yaw, cos yaw) on x,z. Steering right lowers yaw. "Left" is +1.
(() => {
  const { clamp, lerp, damp, dampAng, angDiff, rand, pick, dist2 } = BS;
  const CRUISE = 27, FULL = 37, SLOW = 12, BOOST = 53, REACH = 46, FOOT_REACH = 44, G = 27;
  const LEFT = '#8fc4b8', RIGHT = '#e0863a', FOOTC = '#e8c860', WIRE = '#c9b98f';
  // How hard it is to lose your seat (player by skill level, then rivals), and how much of a tug
  // reaches the rider when the hook is in the rocket instead of in them.
  const TOUGH = [.38, .5, .62], RIVAL = .62, VIA = .5, HULL = 100;
  const flat = v => Math.hypot(v.x, v.z);
  const vec = (x = 0, y = 0, z = 0) => ({ x, y, z });

  class Sim {
    constructor(arena, o) {
      Object.assign(this, { arena, mode: o.mode, skill: o.skill, emit: o.emit || (() => {}), t: 0, clock: 0, phase: 'count', count: 3.2, jockeys: [], rockets: [], cables: [], drums: [], queue: [], overtime: false, laps: 4, finished: 0, attract: !!o.attract, nid: 1 });
      if (this.attract) this.phase = 'play';
      const n = o.riders || arena.riders, order = [o.player ?? 0, ...BS.shuffle(BS.cast.map((_, i) => i).filter(i => i !== (o.player ?? 0)))].slice(0, n);
      const ball = this.mode === 'ball'; order.forEach((ci, i) => { this.addJockey(ball ? BS.kitOut(BS.cast[ci], i % 2) : BS.cast[ci], i === 0 && !this.attract); if (ball) this.jockeys[i].team = i % 2; });
      this.player = this.attract ? null : this.jockeys[0];
      this.limit = 100 + n * 4; if (ball) { this.setupBall(); return; }
      const slots = this.mode === 'race' ? this.jockeys.map((_, i) => ({ x: arena.startAt.x - 9 - Math.floor(i / 3) * 8, z: arena.startAt.z + (i % 3 - 1) * 6.5, yaw: Math.PI / 2 })) : this.ring(n);
      if (this.mode === 'race') slots.reverse(); // you start at the back
      this.jockeys.forEach((j, i) => { const s = slots[i], r = this.addRocket(s.x, s.z, s.yaw, j.st); this.seat(j, r, true); });
      for (const [x, z] of arena.drumAt || []) this.addDrum(x, z);
    }
    ring(n) {
      const a = this.arena, out = [], off = Math.random() * 6;
      for (let i = 0; i < n; i++) {
        const t = i / n * BS.TAU + off; let k = .72, x, z;
        do { x = Math.sin(t) * a.hx * k; z = Math.cos(t) * a.hz * k; k -= .03; } while (!a.clear(x, z, 3.4) && k > .2);
        if (a.nodes) { const nd = a.nodes.map(q => ({ q, d: Math.hypot(q.x - x, q.z - z) })).sort((p, q) => p.d - q.d)[0].q; if (!a.clear(x, z, 4)) { x = nd.x + rand(-6, 6); z = nd.z + rand(-6, 6); } }
        out.push({ x, z, yaw: Math.atan2(-x, -z) + .45 });
      }
      return BS.shuffle(out);
    }
    addJockey(st, human) {
      this.jockeys.push({ id: this.nid++, st, name: st.name, human, state: 'ride', p: vec(), v: vec(), yaw: 0, rocket: null, grip: 100, hurtT: 9, boost: 1, ammo: 3, cab: { L: null, R: null, F: null }, cd: { L: 0, R: 0, F: 0 }, was: {}, ctl: { steer: 0, thr: 0, mx: 0, mz: 0 }, aim: 0, aimP: 0, safe: 0, tum: 0, roll: 0, rollCd: 0, kos: 0, yanks: 0, struggle: 0, spin: vec(), ang: vec(), cp: 0, lap: 0, prog: 0, ai: { t: Math.random() * .2, dir: 0, tgt: null, tt: 0, hold: 0, side: null, lane: rand(-5, 5), nerve: rand(.6, 1.2) } });
    }
    addRocket(x, z, yaw, st) { const r = { id: this.nid++, st, p: vec(x, this.arena.ground(x, z) + 1.05, z), v: vec(), yaw, yr: 0, pitch: 0, roll: 0, rider: null, last: null, wild: 0, swing: 0, air: false, boosting: false, thr: 0, hot: 0, hull: HULL }; this.rockets.push(r); return r; }
    addDrum(x, z) { this.drums.push({ id: this.nid++, p: vec(x, this.arena.ground(x, z) + .75, z), v: vec(), a: 0, by: null }); }
    seat(j, r, quiet) {
      j.rocket = r; r.rider = j; r.last = j; if (this.ball) r.st = j.st; // stolen rockets change colours
       r.wild = 0; j.state = 'ride'; j.grip = Math.max(j.grip, 65); j.yaw = r.yaw; j.safe = 0; j.mountT = .6;
      this.cut(j.cab.F);
      if (!quiet) this.emit('mount', { j });
    }
    foe(a, b) { return a !== b && (a.team === undefined || a.team !== b.team); }
    get alive() { return this.jockeys.filter(j => j.state !== 'out'); }

    // ---- Anchors: the things a cable end can hold --------------------------------
    body(a) { return a.kind === 'post' || a.kind === 'tip' ? null : a.kind === 'jockey' ? (a.ref.rocket || a.ref) : a.ref; }
    rival(a) { return a.kind === 'jockey' ? a.ref : a.kind === 'rocket' ? a.ref.rider : null; } // whoever a cable end is bothering
    // Hooks go for the machine. They only catch the rider at arm's length, or once there is no rocket.
    snag(k, close) { return k.rocket && !close ? { kind: 'rocket', ref: k.rocket } : { kind: 'jockey', ref: k }; }
    im(a, c) { // inverse mass
      if (a.kind === 'post' || a.kind === 'tip') return 0; if (a.kind === 'drum') return 2.4; if (a.kind === 'ball') return 1.15;
      if (a.kind === 'jockey' && !a.ref.rocket) return c.owner === a.ref && a === c.a ? .85 : 2.6; return 1;
    }
    at(a, out, c) {
      if (a.kind === 'post' || a.kind === 'tip') { out.x = a.x; out.y = a.y; out.z = a.z; return out; }
      const q = this.body(a); out.x = q.p.x; out.y = q.p.y; out.z = q.p.z;
      if (a.kind === 'rocket' && a === c.a) { const s = c.side === 'L' ? .75 : -.75; out.x += Math.cos(q.yaw) * s; out.z -= Math.sin(q.yaw) * s; out.y += .1; }
      else if (a.kind === 'jockey') out.y += a.ref.rocket ? 1.2 : a.ref.state === 'tumble' ? .4 : 1.25;
      return out;
    }
    // Is there a clean line from here to there? Posts count, unless the hook is meant for that very post.
    clean(p, y, t) { return !this.arena.strike({ x: p.x, y, z: p.z }, t, t.ref && t.ref.r && !t.ref.p ? [t] : []); }
    alongside(j, side, limit = REACH) { // best thing to hook on one side of a moving rocket
      const r = j.rocket, sx = Math.cos(r.yaw) * (side === 'L' ? 1 : -1), sz = -Math.sin(r.yaw) * (side === 'L' ? 1 : -1), fx = Math.sin(r.yaw), fz = Math.cos(r.yaw), other = j.cab[side === 'L' ? 'R' : 'L'], list = [];
      const test = (x, y, z, bonus, make, ref) => {
        const dx = x - r.p.x, dz = z - r.p.z, d = Math.hypot(dx, dz); if (d > limit || d < 2.2) return; const s = dx * sx + dz * sz, f = dx * fx + dz * fz; if (s < .8) return;
        const an = Math.atan2(f, s); if (an < -.62 || an > 1.22 || (other && other.b.ref && (other.b.ref === ref || this.rival(other.b) === ref))) return; list.push({ x, y, z, d, score: d + Math.abs(an - .32) * 17 + bonus, make, ref });
      };
      for (const h of this.arena.hooks) test(h.x, h.y, h.z, 0, () => ({ kind: 'post', x: h.x, y: h.y, z: h.z }), h);
      if (this.ball && !(j.burnt > 0)) { const q = this.ball; test(q.p.x, q.p.y, q.p.z, -20, () => ({ kind: 'ball', ref: q }), q); }
      for (const k of this.jockeys) if (this.foe(j, k) && k.state !== 'out') { const q = k.rocket ? k.rocket.p : k.p; const close = k.rocket && dist2(q, r.p) < 5.5; test(q.x, q.y + (k.rocket && !close ? .3 : 1.2), q.z, k.rocket ? -11 : -4, () => this.snag(k, close), k); }
      for (const q of this.rockets) if (!q.rider && !q.drop) test(q.p.x, q.p.y, q.p.z, 9, () => ({ kind: 'rocket', ref: q }), q);
      for (const q of this.drums) test(q.p.x, q.p.y, q.p.z, 5, () => ({ kind: 'drum', ref: q }), q);
      list.sort((a, b) => a.score - b.score); for (let i = 0; i < Math.min(8, list.length); i++) if (this.clean(r.p, r.p.y + .1, list[i])) return list[i]; return null;
    }
    onFootTarget(j, yaw, pitch, cone, limit = FOOT_REACH) { // what the wrist launcher is pointing at
      const dx = Math.sin(yaw), dz = Math.cos(yaw); let best = null, bs = cone;
      const test = (x, y, z, w, make, ref, dy) => { const ex = x - j.p.x, ez = z - j.p.z, d = Math.hypot(ex, ez); if (d > limit || d < 1.5) return; const a = Math.hypot(angDiff(yaw, Math.atan2(ex, ez)), (dy || 0) * .8) * w * (.55 + d / limit); if (a < bs && this.clean(j.p, j.p.y + 1.25, { x, y, z, ref })) { bs = a; best = { x, y, z, d, make, ref }; } };
      if (this.ball && !(j.burnt > 0)) { const q = this.ball; test(q.p.x, q.p.y, q.p.z, .9, () => ({ kind: 'ball', ref: q }), q); }
      for (const k of this.jockeys) if (this.foe(j, k) && k.state !== 'out') { const q = k.rocket ? k.rocket.p : k.p; if (k.rocket) test(q.x, q.y + .2, q.z, .7, () => this.snag(k), k, Math.max(0, pitch - .06)); if (!k.rocket || dist2(q, j.p) < 16) test(q.x, q.y + 1.3, q.z, k.rocket ? 1 : .8, () => this.snag(k, true), k, k.rocket ? Math.max(0, .2 - pitch) : 0); } // to catch the rider: close in, aiming high
      for (const q of this.rockets) if (!q.rider && !q.drop) test(q.p.x, q.p.y + .3, q.p.z, .75, () => ({ kind: 'rocket', ref: q }), q);
      for (const q of this.drums) test(q.p.x, q.p.y, q.p.z, 1.3, () => ({ kind: 'drum', ref: q }), q);
      for (const h of this.arena.hooks) test(h.x, h.y, h.z, 1.5, () => ({ kind: 'post', x: h.x, y: h.y, z: h.z }), h);
      return best;
    }
    fire(j, side, tgt, dir) {
      const foot = side === 'F', a = foot ? { kind: 'jockey', ref: j } : { kind: 'rocket', ref: j.rocket }, c = { id: this.nid++, owner: j, side, a, b: null, tgt, state: 'fly', t: 0, len: 0, wob: 1, pa: vec(), pb: vec(), color: foot ? FOOTC : side === 'L' ? LEFT : RIGHT, cross: new Map(), taut: false, live: 0, floor: (x, z) => this.arena.ground(x, z) };
      this.at(a, c.pa, c); c.b = { kind: 'tip', x: c.pa.x, y: c.pa.y, z: c.pa.z }; c.dir = dir; c.pb = { ...c.pa }; this.cables.push(c); j.cab[side] = c; j.cd[side] = foot ? .45 : .28; this.emit('fire', { j, side, foot }); return c;
    }
    cut(c, snap, at) { if (!c) return; const i = this.cables.indexOf(c); if (i >= 0) this.cables.splice(i, 1); for (const k of ['L', 'R', 'F']) if (c.owner.cab[k] === c) c.owner.cab[k] = null; if (snap) this.emit('snap', { p: at || c.pb, j: c.owner, post: !!at }); }
    // A line that meets a post, a wall or a crossbar parts there. In flight, the hook just clangs off.
    parts(c) { const at = this.arena.strike(c.pa, c.pb, [c.a, c.b].filter(e => e.kind === 'post'), c.near ||= new Map()); if (!at) return false; this.cut(c, true, at); return true; }
    hitch(j) { // tie the two things you are holding to each other
      const { L, R } = j.cab; if (!L || !R || L.state !== 'on' || R.state !== 'on') return false;
      const c = { id: this.nid++, owner: j, side: 'W', a: L.b, b: R.b, state: 'on', t: 0, wob: 1, pa: vec(), pb: vec(), color: WIRE, cross: new Map(), life: 14, floor: L.floor };
      this.at(c.a, c.pa, c); this.at(c.b, c.pb, c); c.len = Math.max(4, this.span(c)); this.cut(L); this.cut(R); this.cables.push(c); this.emit('hitch', { j, p: c.pb }); return true;
    }

    // ---- Losing your seat, and losing outright -----------------------------------
    hurt(j, d, by, why) {
      if (by && by !== j && !this.foe(j, by)) return; // team-mates bounce off each other
      if (j.state !== 'ride' || d <= 0 || j.mountT > 0 || this.phase === 'count') return; d *= j.human ? TOUGH[this.skill] : RIVAL; if (this.ball) d *= .85; // more riding, less walking
      j.grip -= d; j.hurtT = 0; if (by && by !== j) { j.lastBy = by; j.lastT = this.t; } if (d > 6) this.emit('hurt', { j, d }); if (j.grip <= 0) this.unseat(j, by || (this.t - (j.lastT || -9) < 3 ? j.lastBy : null), why);
    }
    unseat(j, by, why, kick) {
      const r = j.rocket; if (!r) return; r.rider = null; r.wild = rand(.8, 1.5); r.yr = rand(-1.4, 1.4); j.rocket = null; this.cut(j.cab.L); this.cut(j.cab.R);
      j.state = 'tumble'; j.tum = 0; j.safe = j.human ? 1.9 : 1.0; j.own = r; j.p = { x: r.p.x, y: r.p.y + 1, z: r.p.z }; j.v = { x: r.v.x * .55 + (kick?.x || rand(-4, 4)), y: 9 + rand(3), z: r.v.z * .55 + (kick?.z || rand(-4, 4)) }; j.ang = { x: 0, y: r.yaw, z: 0 }; j.spin = { x: rand(6, 11), y: rand(-4, 4), z: rand(-5, 5) }; j.ammo = 3; j.grip = 0; j.struggle = 0; j.ai.side = null;
      if (by && by !== j) by.yanks++; this.emit('unseat', { j, by, why, p: j.p }); if (this.overtime) this.out(j, by, why);
    }
    out(j, by, why) {
      if (j.state === 'out') return; if (this.mode !== 'elimination') { j.state = 'tumble'; j.tum = 0; j.safe = 1.6; j.v.y = 11; j.spin = { x: 9, y: 2, z: 3 }; this.cut(j.cab.F); this.emit('flat', { j, by, p: j.p }); return; }
      const left = this.alive.length; if (left <= 1) return; j.place = left; j.state = 'out'; j.outT = 0; j.outBy = by; j.v = { x: j.v.x * .6 + (by?.rocket ? by.rocket.v.x * .45 : 0), y: 13, z: j.v.z * .6 + (by?.rocket ? by.rocket.v.z * .45 : 0) }; j.spin = { x: 13, y: 4, z: 6 }; for (const c of [...this.cables]) if (c.owner === j || c.b.ref === j || c.a.ref === j) this.cut(c);
      if (by && by !== j) by.kos++; this.emit('out', { j, by, why, p: j.p, left: left - 1 });
      if (left === 2) { this.phase = 'over'; this.winner = this.alive[0]; this.winner.place = 1; this.emit('over', { j: this.winner }); }
    }
    boom(p, by, why = 'BLOWN UP') {
      this.emit('boom', { p: { ...p } });
      for (const j of this.jockeys) { if (j.state === 'out') continue; const q = j.rocket ? j.rocket.p : j.p, d = dist2(p, q); if (d > 10) continue; const k = 1 - d / 10, nx = (q.x - p.x) / (d || 1), nz = (q.z - p.z) / (d || 1); if (j.rocket) { j.rocket.v.x += nx * k * 16; j.rocket.v.z += nz * k * 16; this.hurt(j, 120 * k, by, why); } else if (d < 4.6 && j.safe <= 0 && j.roll <= 0) this.out(j, by, why); else this.trip(j, nx * 14, nz * 14); }
      for (const r of [...this.rockets]) if (!r.drop && this.rockets.includes(r)) { const d = dist2(p, r.p); if (d > .1 && d < 9) this.dent(r, 75 * (1 - d / 9), by); }
      const B = this.ball; if (B && dist2(B.p, p) < 14) { const d = dist2(B.p, p) || 1, k = 1 - d / 14; B.v.x += (B.p.x - p.x) / d * k * 30; B.v.z += (B.p.z - p.z) / d * k * 30; B.v.y += 11 * k; }
      for (const d of [...this.drums]) if (dist2(d.p, p) < 8 && !d.gone) { d.fuse = d.fuse || rand(.1, .3); d.by = by; }
    }
    trip(j, vx, vz) { if (j.state !== 'foot') return; j.state = 'tumble'; j.tum = .35; j.v.x += vx; j.v.z += vz; j.v.y = 6; j.spin = { x: 8, y: 1, z: 2 }; j.safe = Math.max(j.safe, .35); this.cut(j.cab.F); }
    // Rockets soak up several knocks, trail smoke when they are nearly done, and never go up under a rider.
    dent(r, d, by) { r.hull -= r.rider ? d * .3 : d; if (r.rider) r.hull = Math.max(r.hull, 18); if (r.hull > 0) return false; this.wreck(r, by); return true; }
    wreck(r, by) { const i = this.rockets.indexOf(r); if (i < 0) return; this.rockets.splice(i, 1); for (const c of [...this.cables]) if (c.b.ref === r || c.a.ref === r) this.cut(c); this.boom(r.p, by); this.emit('gone', { r }); if (this.rockets.length + this.queue.length < this.alive.length) this.queue.push({ t: this.t + (this.mode === 'elimination' ? 4.5 : 2), st: r.st }); }

    // ---- One tick ------------------------------------------------------------------
    step(dt) {
      this.t += dt;
      if (this.phase === 'count') { const a = Math.ceil(this.count); this.count -= dt; const b = Math.ceil(this.count); if (b !== a && b > 0) this.emit('count', { n: b }); if (this.count <= 0) { this.phase = 'play'; this.emit('go', {}); } }
      const live = this.phase !== 'count'; if (this.phase === 'play') this.clock += dt;
      if (live && this.mode === 'elimination' && !this.overtime && this.clock > this.limit) { this.overtime = true; this.emit('overtime', {}); }
      for (const j of this.jockeys) {
        for (const k of ['L', 'R', 'F']) j.cd[k] = Math.max(0, j.cd[k] - dt); j.safe -= dt; j.hurtT += dt; j.rollCd -= dt; j.mountT -= dt; j.kick = Math.max(0, (j.kick || 0) - dt);
        if (!j.human && live && j.state !== 'out') BS.think(this, j, dt); if (!live) { j.ctl = { steer: 0, thr: 0, mx: 0, mz: 0 }; }
        if (j.state === 'ride') this.ride(j, dt, live); else if (j.state === 'foot') this.walk(j, dt); else if (j.state === 'tumble') this.tumble(j, dt); else if (j.outT !== undefined) { j.outT += dt; j.p.x += j.v.x * dt; j.p.y += j.v.y * dt; j.p.z += j.v.z * dt; j.v.y -= 28 * dt; j.ang.x += j.spin.x * dt; j.ang.z += j.spin.z * dt; const g = this.arena.ground(j.p.x, j.p.z); if (j.p.y < g) { if (j.v.y < -6) this.emit('thump', { p: j.p }); j.p.y = g; j.down = j.v.y > -7; j.v.y = j.down ? 0 : -j.v.y * .28; const k = j.down ? Math.exp(-dt * 7) : .55; j.v.x *= k; j.v.z *= k; if (j.down) j.spin = vec(); } this.arena.resolve(j.p, .6, j.p.y + .5); }
      }
      for (const r of [...this.rockets]) this.fly(r, dt, live);
      for (const d of [...this.drums]) this.rollDrum(d, dt);
      for (const c of [...this.cables]) this.cable(c, dt);
      for (let k = 0; k < 3; k++) for (const c of this.cables) this.pull(c, dt, k === 0);
      if (live) this.bump(dt);
      for (let i = this.queue.length - 1; i >= 0; i--) if (this.t > this.queue[i].t) this.supply(this.queue.splice(i, 1)[0].st);
      if (this.mode === 'race') this.race(dt); if (this.ball) this.ballStep(dt); if (this.mode !== 'elimination') for (const j of this.jockeys) this.stranded(j, dt);
      this.settle();
    }
    supply(st) {
      let at = this.arena.open(4); const need = this.jockeys.find(j => j.state === 'foot' && this.mode !== 'elimination'); if (need) { const p = { x: need.p.x + rand(-4, 4), z: need.p.z + rand(-4, 4) }; this.arena.resolve(p, 3, 1); at = p; }
      const r = this.addRocket(at.x, at.z, Math.random() * 6, st); if (need) { const c = this.ball ? this.ball.p : this.cps()[need.cp % 7]; r.yaw = Math.atan2(c.x - at.x, c.z - at.z); } r.p.y += 60; r.drop = true; r.v.y = -10; this.emit('drop', { r });
    }

    ride(j, dt, live) {
      const c = j.ctl, r = j.rocket; if (j.hurtT > 1.1 && !this.overtime) j.grip = Math.min(100, j.grip + 18 * dt); if (this.overtime && this.clock > this.limit + 50) this.hurt(j, 4 * dt, null, 'WORN OUT');
      if (j.state !== 'ride') return;
      r.boosting = !!c.boost && j.boost > .02 && live && !(j.boostLock && j.boost < .25); if (r.boosting) { j.boost -= dt * .42; j.boostLock = j.boost <= .03; } else j.boost = Math.min(1, j.boost + dt * (r.swing > 0 ? .34 : .11));
      if (live) for (const s of ['L', 'R']) { // hold to hang on, let go to let go
        const held = !!c[s], cb = j.cab[s]; if (held && !j.was[s] && !cb && j.cd[s] <= 0) this.fire(j, s, this.alongside(j, s)); if (!held && cb && cb.state !== 'back') this.cut(cb); j.was[s] = held;
      }
      if (c.act) { c.act = false; if (!this.hitch(j)) { const hv = [j.cab.L, j.cab.R].find(q => q && q.state === 'on' && q.b.kind === 'ball'); if (hv && j.boost > .22) { j.boost -= .22; hv.wob = 1; this.heave(j, hv); } const cb = [j.cab.L, j.cab.R].find(q => q && q.state === 'on' && this.rival(q.b)); if (cb && j.boost > .22) { j.boost -= .22; cb.len = Math.max(4, cb.len - 6); cb.wob = 1; this.emit('yank', { j, p: cb.pb }); const v = this.rival(cb.b), q = v.rocket; if (cb.b.kind === 'rocket') q.yaw += .3 * Math.sign(Math.cos(q.yaw) * (r.p.x - q.p.x) - Math.sin(q.yaw) * (r.p.z - q.p.z)); if (q) this.hurt(v, cb.b.kind === 'rocket' ? 40 : 60, j, 'YANKED'); } } }
      j.p = { ...r.p }; j.v = { ...r.v }; j.yaw = r.yaw;
    }
    // Keeps a rocket out of walls along its whole length: middle, nose and tail.
    shell(r) {
      const a = this.arena, p = r.p, fx = Math.sin(r.yaw) * 1.2, fz = Math.cos(r.yaw) * 1.2; let hit = a.resolve(p, .95, p.y);
      for (const s of [1, -1]) { const x = p.x + fx * s, z = p.z + fz * s, q = { x, z }, h = a.resolve(q, .7, p.y); if (h) { p.x += q.x - x; p.z += q.z - z; hit = hit || h; } } return hit;
    }
    // Whatever a cable, a ram or the ball has just done to them, nobody ends the tick inside something solid or under the ground.
    settle() {
      const a = this.arena; for (const r of this.rockets) if (!r.drop) { if (this.shell(r)) this.shell(r); r.p.y = Math.max(r.p.y, a.ground(r.p.x, r.p.z) + .7); }
      for (const j of this.jockeys) if (!j.rocket && j.state !== 'out') { a.resolve(j.p, .55, j.p.y + .8); j.p.y = Math.max(j.p.y, a.ground(j.p.x, j.p.z)); }
      for (const d of this.drums) a.resolve(d.p, .7, d.p.y); if (this.ball) a.sphere(this.ball.p, BS.BALL.R);
    }
    fly(r, dt, live) {
      const a = this.arena, j = r.rider, gy = a.ground(r.p.x, r.p.z), hover = j ? 1.05 : .72;
      if (r.drop) { r.v.y -= 20 * dt; r.p.y += r.v.y * dt; if (r.p.y <= gy + hover) { r.p.y = gy + hover; r.v.y = 0; r.drop = false; this.emit('land', { p: r.p }); for (const k of this.jockeys) if (k.state === 'foot' && dist2(k.p, r.p) < 2) this.trip(k, 6, 0); } return; }
      const fx = Math.sin(r.yaw), fz = Math.cos(r.yaw); let f = r.v.x * fx + r.v.z * fz, lx = r.v.x - fx * f, lz = r.v.z - fz * f; r.swing -= dt;
      if (j && live) {
        const c = j.ctl, top = j.human ? 1 : (.9 + this.skill * .045) * (j.pace || 1); let want = c.thr >= 0 ? lerp(CRUISE, FULL, c.thr) : lerp(CRUISE, SLOW, -c.thr); if (r.boosting) want = BOOST; want *= top; r.thr = want / FULL;
        const turn = lerp(2.25, 1.35, clamp((f - 12) / 34, 0, 1)); r.yr = damp(r.yr, -c.steer * turn, 9, dt);
        if (r.swing > 0 && flat(r.v) > 8) { r.yaw = dampAng(r.yaw, Math.atan2(r.v.x, r.v.z), 11, dt); r.yr *= .8; } r.yaw += r.yr * dt * (r.swing > 0 ? .25 : 1);
        f += clamp(want - f, -34 * dt, (r.boosting ? 46 : 24) * dt); const k = Math.exp(-dt * (r.air ? .6 : 3.4)); lx *= k; lz *= k;
      } else if (r.wild > 0) { r.wild -= dt; r.thr = .8; r.yaw += r.yr * dt; f += clamp(22 - f, -20 * dt, 20 * dt); lx *= .97; lz *= .97; }
      else { r.thr = 0; const k = Math.exp(-dt * 1.5); f *= k; lx *= k; lz *= k; r.yr *= k; r.yaw += r.yr * dt; }
      const gx = Math.sin(r.yaw), gz = Math.cos(r.yaw); r.v.x = gx * f + lx; r.v.z = gz * f + lz; const top = flat(r.v); if (top > 60) { r.v.x *= 60 / top; r.v.z *= 60 / top; }
      const vb = { x: r.v.x, z: r.v.z }, n = Math.max(1, Math.ceil(top * dt / .6)); let hit = null; for (let i = 0; i < n && !hit; i++) { r.p.x += r.v.x * dt / n; r.p.z += r.v.z * dt / n; hit = this.shell(r); } // walls and posts, in short steps so speed cannot skip one
      // Height: ride the ground, but fly off the crests.
      const g2 = a.ground(r.p.x, r.p.z), rise = (g2 - gy) / dt; r.v.y -= G * dt; r.p.y += r.v.y * dt; const floor = g2 + hover; r.air = r.p.y > floor + .5;
      if (r.p.y < floor) { if (r.v.y < rise - 13 && j) this.emit('thud', { p: r.p }); r.p.y = floor; r.v.y = Math.max(r.v.y, rise); } else if (r.p.y < floor + .25 && r.v.y < rise) r.v.y = damp(r.v.y, rise, 8, dt);
      const hs = Math.max(flat(r.v), 6); r.pitch = damp(r.pitch, clamp(-Math.atan2(r.v.y, hs), -.7, .7), r.air ? 3 : 9, dt); r.roll = damp(r.roll, clamp(-r.yr * .42 - (r.swing > 0 ? r.lean || 0 : 0), -.85, .85), 8, dt);
      if (hit) {
        const vn = -(vb.x * hit.nx + vb.z * hit.nz);
        if (vn > 0) { const e = vn > 14 ? 1.42 : 1.05; r.v.x += hit.nx * vn * e; r.v.z += hit.nz * vn * e; if (flat(r.v) > 3) r.yaw = dampAng(r.yaw, Math.atan2(r.v.x, r.v.z), 30, dt * (vn > 14 ? 3 : 1)); }
        if (vn > 9) { if (live && vn > 11 && this.dent(r, (vn - 8) * 1.8, r.last?.lastBy)) return; this.emit('wall', { p: { x: r.p.x - hit.nx, y: r.p.y, z: r.p.z - hit.nz }, v: vn, j }); if (j) this.hurt(j, (vn - 9) * 3.1, null, 'WIPED OUT'); }
      }
    }
    walk(j, dt) {
      const c = j.ctl, cb = j.cab.F; j.roll = Math.max(0, j.roll - dt); const dragged = this.cables.find(q => q.b.ref === j && q.owner !== j && q.taut), towed = cb && cb.state === 'on' && cb.taut && this.rival(cb.b);
      if (dragged && j.roll <= 0) { this.trip(j, 0, 0); return; }
      if (c.act) { c.act = false; if (cb && cb.state === 'on') cb.zip = true; else if (j.rollCd <= 0) { const m = Math.hypot(c.mx, c.mz), dx = m > .2 ? c.mx / m : Math.sin(j.yaw), dz = m > .2 ? c.mz / m : Math.cos(j.yaw); j.roll = .46; j.rollCd = 1.0; j.v.x = dx * 18; j.v.z = dz * 18; j.v.y = 5.5; j.yaw = Math.atan2(dx, dz); this.emit('roll', { j }); } }
      if (c.fire) { c.fire = false; if (cb) this.cut(cb); else if (j.ammo > 0 && j.cd.F <= 0) { j.ammo--; this.fire(j, 'F', c.tgt || null, { x: Math.sin(j.aim) * Math.cos(j.aimP), y: Math.sin(j.aimP), z: Math.cos(j.aim) * Math.cos(j.aimP) }); j.yaw = j.aim; } else if (j.ammo <= 0) this.emit('dry', { j }); }
      if (j.roll <= 0) { const k = towed || (cb && cb.zip && cb.state === 'on') ? 1.2 : 11, sp = 9.4; j.v.x = damp(j.v.x, c.mx * sp, k, dt); j.v.z = damp(j.v.z, c.mz * sp, k, dt); if (Math.hypot(c.mx, c.mz) > .15) j.yaw = dampAng(j.yaw, Math.atan2(c.mx, c.mz), 12, dt); }
      this.drift(j, dt); if (j.v.y === 0) j.air = false;
      if (!(j.kick > 0)) for (const r of this.rockets) if (!r.rider && !r.drop && dist2(r.p, j.p) < 2.5 && (r.wild <= 0 || cb?.b.ref === r)) { this.seat(j, r); break; } // walk into an empty rocket to ride it
    }
    drift(j, dt) {
      j.v.y -= G * dt; j.p.y += j.v.y * dt; const hit = this.arena.slide(j.p, j.v, dt, .55, j.p.y + .8), g = this.arena.ground(j.p.x, j.p.z); let land = 0; if (j.p.y < g) { land = -j.v.y; j.p.y = g; j.v.y = 0; }
      if (hit) { const vn = -(j.v.x * hit.nx + j.v.z * hit.nz); if (vn > 0) { j.v.x += hit.nx * vn * 1.4; j.v.z += hit.nz * vn * 1.4; } } return land;
    }
    tumble(j, dt) {
      j.tum += dt; const land = this.drift(j, dt); if (land > 5) { j.v.y = land * .42; j.spin.x *= .8; this.emit('thump', { j, p: j.p, v: land }); } const onG = j.p.y <= this.arena.ground(j.p.x, j.p.z) + .05; if (onG) { const k = Math.exp(-dt * 1.7); j.v.x *= k; j.v.z *= k; j.spin.x *= Math.exp(-dt * 2); }
      j.ang.x += j.spin.x * dt; j.ang.z += j.spin.z * dt * (onG ? 0 : 1);
      const rope = this.cables.find(q => q.b.ref === j && q.owner !== j);
      if (rope) { j.dragT = (j.dragT || 0) + dt; if (j.human) { if (j.ctl.act) { j.ctl.act = false; j.struggle += .21; this.emit('strain', { j }); } } else j.struggle += dt * (.3 + this.skill * .1) * j.ai.nerve; j.struggle = Math.max(0, j.struggle - dt * .12); if (j.struggle >= 1) { this.cut(rope, true); j.struggle = 0; j.dragT = 0; j.safe = Math.max(j.safe, .5); } else if (j.dragT > 3.6 && flat(j.v) > 8) { j.dragT = 0; this.out(j, rope.owner, 'DRAGGED OUT'); return; } } else j.dragT = 0;
      if (j.tum > 1.15 && flat(j.v) < 5 && onG && !(rope && rope.taut)) { j.state = 'foot'; j.v.x = j.v.z = 0; j.yaw = j.ang.y; j.aim = j.human ? j.aim : j.yaw; j.safe = Math.max(j.safe, j.human ? 2.2 - this.skill * .3 : 1.3); this.emit('up', { j }); }
      if (j.human) j.ctl.fire = false;
    }
    rollDrum(d, dt) {
      d.v.y -= G * dt; d.p.y += d.v.y * dt; const hit = this.arena.slide(d.p, d.v, dt, .7, d.p.y), g = this.arena.ground(d.p.x, d.p.z) + .75; if (d.p.y < g) { d.p.y = g; d.v.y = 0; const k = Math.exp(-dt * .9); d.v.x *= k; d.v.z *= k; } d.a += flat(d.v) * dt; const sp = flat(d.v);
      if (hit) { const vn = -(d.v.x * hit.nx + d.v.z * hit.nz); if (vn > 0) { d.v.x += hit.nx * vn * 1.5; d.v.z += hit.nz * vn * 1.5; } if (sp > 15) d.fuse = .01; } if (d.fuse) { d.fuse -= dt; if (d.fuse <= 0) this.blow(d); }
    }
    blow(d) { if (d.gone) return; d.gone = true; this.drums.splice(this.drums.indexOf(d), 1); for (const c of [...this.cables]) if (c.a.ref === d || c.b.ref === d) this.cut(c); this.boom(d.p, d.by); }

    // ---- Cables ----------------------------------------------------------------------
    cable(c, dt) {
      c.t += dt; c.wob = Math.max(0, c.wob - dt * 3); this.at(c.a, c.pa, c);
      if (c.state === 'fly') {
        const T = c.tgt, sp = 125 * dt, foot = c.side === 'F'; let q;
        if (T) { const nx = T.make(); q = nx.kind === 'post' ? T : this.at(nx, vec(), c); if (nx.kind === 'jockey' && nx.ref.state === 'out') { c.tgt = null; c.dir = c.dir || { x: 0, y: 0, z: 1 }; return; } }
        if (q) { const dx = q.x - c.b.x, dy = q.y - c.b.y, dz = q.z - c.b.z, d = Math.hypot(dx, dy, dz); if (d <= sp + .6) return this.grab(c, T.make()); c.b.x += dx / d * sp; c.b.y += dy / d * sp; c.b.z += dz / d * sp; }
        else { let D = c.dir; if (!D) { const r = c.owner.rocket, s = c.side === 'L' ? 1 : -1; D = c.dir = r ? { x: Math.cos(r.yaw) * s * .85 + Math.sin(r.yaw) * .5, y: .04, z: -Math.sin(r.yaw) * s * .85 + Math.cos(r.yaw) * .5 } : { x: 0, y: 0, z: 1 }; }
          c.b.x += D.x * sp; c.b.y += D.y * sp; c.b.z += D.z * sp; const near = foot && this.jockeys.find(k => this.foe(k, c.owner) && k.state !== 'out' && Math.hypot((k.rocket?.p || k.p).x - c.b.x, (k.rocket?.p || k.p).z - c.b.z) < 2.4); if (near) return this.grab(c, { kind: 'jockey', ref: near }); }
        this.at(c.b, c.pb, c); const hit = this.arena.strike(c.pa, c.pb, T && T.make().kind === 'post' ? [T] : []); if (hit) return this.cut(c, true, hit);
        if (dist2(c.pa, c.pb) > REACH + 6 || c.t > .8) { this.emit('miss', { j: c.owner, side: c.side }); this.cut(c); } return;
      }
      this.at(c.b, c.pb, c); if (this.parts(c)) return; const o = c.owner, d = dist2(c.pa, c.pb);
      if (c.life !== undefined) { c.life -= dt; if (c.life <= 0) return this.cut(c, true); const moves = c.a.kind !== 'post' || c.b.kind !== 'post'; if (moves) { c.len = Math.max(c.a.kind === 'ball' || c.b.kind === 'ball' ? 4.6 : 3, c.len - 11 * dt); if (c.taut) for (const e of [c.a, c.b]) { const v = this.rival(e); if (v?.rocket && this.cables.includes(c)) this.hurt(v, 62 * dt, o, 'HITCHED'); } } }
      else if (c.side === 'F') {
        const k = c.b.kind, r = c.b.ref, v = this.rival(c.b); let reel = 0; if (v) reel = v.rocket ? 9 : 24; else if (k === 'rocket') reel = 30; else if (k === 'drum') reel = 12; else if (k === 'ball') reel = 16; else if (c.zip) reel = 30; c.len = Math.max(1.2, Math.min(c.len, d + .5) - reel * dt);
        if (k === 'rocket' && d < 3 && !r.rider) return this.seat(o, r);
        if (v?.rocket && d < 3.2 && o.state === 'foot') { // up on the tail: wrestle for the seat
          const rk = v.rocket; c.fight = (c.fight || 0) + dt; this.hurt(v, 150 * dt, o, 'HIJACKED'); if (!v.rocket) { if (o.state === 'foot' && !rk.rider) { this.seat(o, rk); this.emit('hijack', { j: o, by: v }); } } else if (c.fight > 1.1) this.cut(c, true); return;
        }
        if ((k === 'post' && c.zip && d < 3) || (v && !v.rocket && d < 2.6) || (k === 'drum' && d < 3) || (k === 'ball' && d < 5) || c.t > 9) return this.cut(c);
        if (o.state !== 'foot') return this.cut(c);
      } else { // from the saddle
        const hard = (o.ctl.steer ? 4 : 3) + (c.t < .3 ? 3 : 0); c.len = Math.max({ post: 7, ball: 7.5 }[c.b.kind] || 5, c.len - hard * dt); if (c.b.kind === 'jockey' && c.b.ref.state === 'out') return this.cut(c);
        if (c.b.kind === 'rocket' && c.b.ref.rider && !this.foe(o, c.b.ref.rider)) return this.cut(c);
      }
      if (d > 64) return this.cut(c, true); c.len = Math.max(c.len, d - 2); this.trips(c); // the winch cannot get far ahead of a load that is stuck
    }
    span(c) { return dist2(this.body(c.a)?.p || c.a, this.body(c.b)?.p || c.b); } // middle to middle, which is what the pull works on
    grab(c, b) {
      c.b = b; c.state = 'on'; c.t = 0; c.wob = 1; this.at(b, c.pb, c); if (this.parts(c)) return; c.len = Math.max(4, this.span(c)); // it bites at full stretch and winches in from there, so catching a post never jerks you across the ground
      this.emit('attach', { j: c.owner, b, p: c.pb, foot: c.side === 'F' });
      const v = this.rival(b); if (v) { const o = c.owner, q = v.rocket; v.lastBy = o; v.lastT = this.t; if (c.side === 'F') { if (q) { const rel = Math.hypot(q.v.x - o.v.x, q.v.z - o.v.z); if (b.kind === 'rocket') q.yr += Math.sign(rand(-1, 1)) * 2.2; this.hurt(v, (34 + rel * 1.35) * (b.kind === 'rocket' ? VIA : 1), o, 'YANKED'); } else { this.trip(v, (o.p.x - v.p.x) * .6, (o.p.z - v.p.z) * .6); } } else if (!q && v.state === 'foot' && v.roll <= 0) this.trip(v, 0, 0); }
    }
    pull(c, dt, first) { // keep both ends within the cable's length; share the tug by weight
      if (c.state !== 'on') return; const A = this.body(c.a), B = this.body(c.b), ax = A ? A.p.x : c.a.x, az = A ? A.p.z : c.a.z, bx = B ? B.p.x : c.b.x, bz = B ? B.p.z : c.b.z, dx = bx - ax, dz = bz - az, d = Math.hypot(dx, dz) || .01; if (first) c.taut = d > c.len - .15; if (d <= c.len) return;
      const ia = this.im(c.a, c), ib = this.im(c.b, c), w = ia + ib; if (!w) return; const nx = dx / d, nz = dz / d, C = Math.min(d - c.len, .35), avx = A ? A.v.x : 0, avz = A ? A.v.z : 0, bvx = B ? B.v.x : 0, bvz = B ? B.v.z : 0, vn = (bvx - avx) * nx + (bvz - avz) * nz;
      if (A) { A.p.x += nx * C * ia / w; A.p.z += nz * C * ia / w; } if (B) { B.p.x -= nx * C * ib / w; B.p.z -= nz * C * ib / w; }
      for (const Q of [A, B]) if (Q) { if ('hull' in Q) this.shell(Q); else if (Q.ball) this.arena.sphere(Q.p, BS.BALL.R); else this.arena.resolve(Q.p, .6, Q.p.y); } // never dragged through a wall
      if (vn <= 0) return; const J = vn / w;
      for (const [Q, a, s, i, O] of [[A, c.a, 1, ia, ib], [B, c.b, -1, ib, ia]]) {
        if (!Q || !i) continue; const before = flat(Q.v); Q.v.x += nx * J * i * s; Q.v.z += nz * J * i * s;
        if (!O && 'swing' in Q) { const now = flat(Q.v); if (now > 4) { const k = lerp(now, before, .985) / now; Q.v.x *= k; Q.v.z *= k; } Q.swing = .12; const right = Math.cos(Q.yaw) * nx * s - Math.sin(Q.yaw) * nz * s; Q.lean = clamp(right * .75, -.75, .75); } // swing round a post, keep the speed
        const v = this.rival(a), m = a.kind === 'rocket' ? VIA : 1; if (v && v.rocket && v !== c.owner) { const tug = J * i; this.hurt(v, tug * 2.3 * m, c.owner, 'YANKED'); if (c.side === 'W' && tug > 9) this.hurt(v, 60 * m, c.owner, 'HITCHED'); }
      }
    }
    trips(c) { // a taut cable at head height clears saddles
      if (c.state !== 'on') return; const a = c.pa, b = c.pb, dx = b.x - a.x, dz = b.z - a.z, L2 = dx * dx + dz * dz; if (L2 < 9) return;
      for (const j of this.jockeys) {
        if (j.state === 'out' || j.state === 'tumble' || !this.foe(j, c.owner) || this.rival(c.a) === j || this.rival(c.b) === j || j.safe > 0) { c.cross.delete(j.id); continue; }
        const q = j.rocket ? j.rocket.p : j.p, u = ((q.x - a.x) * dx + (q.z - a.z) * dz) / L2, s = Math.sign((q.x - a.x) * dz - (q.z - a.z) * dx), was = c.cross.get(j.id); c.cross.set(j.id, u > .05 && u < .95 ? s : 0);
        if (!was || !s || was === s || u < .05 || u > .95) continue; const y = a.y + (b.y - a.y) * u - q.y; if (j.rocket ? y > 3 || y < -.9 : j.roll > 0 || y > 2.6) continue;
        const L = Math.sqrt(L2), A = this.body(c.a), B = this.body(c.b), wx = lerp(A ? A.v.x : 0, B ? B.v.x : 0, u), wz = lerp(A ? A.v.z : 0, B ? B.v.z : 0, u), v = j.rocket ? j.rocket.v : j.v, rel = Math.abs(((v.x - wx) * dz - (v.z - wz) * dx) / L); if (rel < 8) continue;
        c.wob = 1; this.emit('clothes', { j, by: c.owner, p: q }); if (j.rocket) this.hurt(j, 14 + rel * 2.1, c.owner, 'CLOTHESLINED'); else this.trip(j, wx * .5, wz * .5);
      }
    }

    // ---- Bodies hitting bodies ----------------------------------------------------------
    bump(dt) {
      const R = this.rockets, ends = r => { const x = Math.sin(r.yaw) * 1.15, z = Math.cos(r.yaw) * 1.15; return [[r.p.x + x, r.p.z + z], [r.p.x - x, r.p.z - z], [r.p.x, r.p.z]]; }; // nose, tail and middle
      for (let i = 0; i < R.length; i++) for (let k = i + 1; k < R.length; k++) {
        const a = R[i], b = R[k]; if (Math.abs(a.p.x - b.p.x) > 4.6 || Math.abs(a.p.z - b.p.z) > 4.6 || Math.abs(a.p.y - b.p.y) > 1.7 || a.drop || b.drop) continue; let D = 9, nx, nz;
        for (const [ax, az] of ends(a)) for (const [bx, bz] of ends(b)) { const x = bx - ax, z = bz - az, d = Math.hypot(x, z); if (d < D) { D = d; nx = x; nz = z; } } if (D > 1.7) continue; if (D < .05) { nx = b.p.x - a.p.x || .01; nz = b.p.z - a.p.z; } { const m = Math.hypot(nx, nz); nx /= m; nz /= m; }
        const o = (1.7 - D) / 2; a.p.x -= nx * o; a.p.z -= nz * o; b.p.x += nx * o; b.p.z += nz * o; const va = a.v.x * nx + a.v.z * nz, vb = b.v.x * nx + b.v.z * nz, rel = va - vb; if (rel <= 0) continue; const J = rel * .78; a.v.x -= nx * J; a.v.z -= nz * J; b.v.x += nx * J; b.v.z += nz * J; if (rel < 7) continue;
        const pa = Math.max(0, va), pb = Math.max(0, -vb), sum = pa + pb || 1, p = { x: (a.p.x + b.p.x) / 2, y: a.p.y + .4, z: (a.p.z + b.p.z) / 2 }; this.emit('ram', { p, v: rel, a: a.rider, b: b.rider }); const A = a.rider, B = b.rider; // whoever drove into it comes off better
        if (A) this.hurt(A, rel * (.35 + 1.75 * pb / sum), B || b.last, 'RAMMED'); if (B) this.hurt(B, rel * (.35 + 1.75 * pa / sum), A || a.last, 'RAMMED');
        if (rel > 13) for (const [w, by] of [[a, B], [b, A]]) if (this.rockets.includes(w)) this.dent(w, (rel - 8) * 1.1, by || w.last);
      }
      for (const j of this.jockeys) {
        if (j.state !== 'foot' && j.state !== 'tumble') continue; const cb = j.cab.F;
        for (const r of R) {
          if (r.drop || (j.own === r && j.safe > -1.2) || (cb && cb.b.ref && (cb.b.ref === r || cb.b.ref === r.rider))) continue; const sp = Math.hypot(r.v.x - j.v.x, r.v.z - j.v.z); if (sp < 10 || Math.abs(r.p.y - j.p.y - .9) > 1.9) continue; let hit = false; for (const [x, z] of ends(r)) if (Math.hypot(x - j.p.x, z - j.p.z) < 1.5) hit = true; if (!hit) continue;
          if (j.roll > 0) { if (j.dodged !== r) { j.dodged = r; this.emit('dodge', { j, p: j.p }); } continue; } if (j.safe > 0 || (r.rider && !this.foe(j, r.rider))) continue; this.out(j, r.rider || r.last, 'RUN OVER'); break;
        }
      }
      for (const d of [...this.drums]) for (const r of R) if (!r.drop && dist2(d.p, r.p) < 2.3 && Math.abs(d.p.y - r.p.y) < 2) { const sp = Math.hypot(r.v.x - d.v.x, r.v.z - d.v.z); if (sp > 14) { d.by = r.rider || r.last; const owner = this.cables.find(c => c.b.ref === d); if (owner && r.rider !== owner.owner) d.by = owner.owner; this.blow(d); break; } const n = dist2(d.p, r.p) || 1; d.v.x += (d.p.x - r.p.x) / n * 6; d.v.z += (d.p.z - r.p.z) / n * 6; }
    }

    // ---- Racing ---------------------------------------------------------------------------
    cps() { return this._cps || (this._cps = [...this.arena.corners, { x: this.arena.startAt.x, z: this.arena.startAt.z, line: true }]); }
    race(dt) {
      const cps = this.cps(), N = cps.length;
      for (const j of this.jockeys) {
        if (j.done) continue; const p = j.rocket ? j.rocket.p : j.p, c = cps[j.cp % N], pr = cps[(j.cp + N - 1) % N], d = dist2(p, c), seg = dist2(c, pr); j.prog = j.cp + clamp(1 - d / seg, -.9, .99); if (c.line ? p.x > c.x && p.x < c.x + 45 && Math.abs(p.z - c.z) < 16 : d < 20) { j.cp++; if (j.cp % N === 0) { j.lap++; const time = this.clock - (j.lapAt || 0); j.lapAt = this.clock; j.best = Math.min(j.best || 1e9, time); this.emit('lap', { j, time }); if (j.lap >= this.laps) { j.done = true; j.time = this.clock; j.place = ++this.finished; this.emit('finish', { j }); if (this.phase !== 'over' && (j.human || this.finished >= this.jockeys.length - 1)) { this.phase = 'over'; this.winner = this.jockeys.find(q => q.place === 1); this.emit('over', { j: this.winner }); } } } }
      }
      const lead = Math.max(...this.jockeys.map(j => j.prog)), me = this.player ? this.player.prog : lead; for (const j of this.jockeys) if (!j.human) j.pace = clamp(1 - (j.prog - me) * .035, .88, 1.1); // mild rubber band
    }
    stranded(j, dt) { // nobody is out in this mode, so send a rocket to anyone left without one
      if (j.state === 'foot') { j.footT = (j.footT || 0) + dt; if (j.footT > 5 && !this.queue.length && !this.rockets.some(r => !r.rider && dist2(r.p, j.p) < 34)) { j.footT = 0; const idle = this.rockets.findIndex(r => !r.rider && !r.drop); if (this.rockets.length > this.jockeys.length + 2 && idle >= 0) { this.emit('gone', { r: this.rockets[idle] }); this.rockets.splice(idle, 1); } this.supply(j.st); } } else j.footT = 0;
    }
    standing() { return [...this.jockeys].sort((a, b) => this.ball ? b.goals - a.goals || b.yanks - a.yanks : this.mode === 'race' ? (a.place || 99) - (b.place || 99) || b.prog - a.prog : (a.place || 0) - (b.place || 0) || b.kos - a.kos); }
  }

  // ---- Everyone else -------------------------------------------------------------------------
  const FEEL = [0, .28, -.28, .6, -.6, 1, -1, 1.5, -1.5, 2.2, -2.2];
  // Straight there, or the shortest way round by the street corners. Shut gates count as walls.
  function route(sim, from, to) {
    const a = sim.arena, N = a.nodes; if (!N || a.sees(from, to)) return to; const L = a.links ||= N.map(p => N.map(q => p !== q && (p.x === q.x || p.z === q.z) && a.sees(p, q) ? dist2(p, q) : 0));
    const D = N.map(n => a.sees(n, to) ? dist2(n, to) : 1e9); if (Math.min(...D) > 1e8) { const n = N.reduce((m, q) => dist2(q, to) < dist2(m, to) ? q : m); D[N.indexOf(n)] = dist2(n, to); }
    for (let k = 0, on = true; on && k < N.length; k++) { on = false; for (let i = 0; i < N.length; i++) for (let j = 0; j < N.length; j++) if (L[i][j] && L[i][j] + D[j] < D[i] - .01) { D[i] = L[i][j] + D[j]; on = true; } }
    let best = to, bs = 1e9; N.forEach((n, i) => { const d = dist2(from, n), s = d + D[i] + (d < 9 ? 500 : 0); if (s < bs && a.sees(from, n)) { bs = s; best = n; } }); return best; // standing on a corner, look to the next one
  }
  function feel(sim, p, yaw, want, look, rad, y) {
    let best = 0, bs = -1e9, ahead = look; for (const o of FEEL) { const a = yaw + o, d = sim.arena.cast(p.x, p.z, Math.sin(a), Math.cos(a), look, rad, y); if (!o) ahead = d; const s = Math.cos(angDiff(a, want)) + Math.min(1, d / look) * 1.9 - Math.abs(o) * .06 - (d < look * .33 ? 1.6 : 0); if (s > bs) { bs = s; best = a; } } return [best, ahead];
  }
  BS.think = (sim, j, dt) => {
    const ai = j.ai, c = j.ctl, sk = [.3, .62, .95][sim.skill]; ai.t -= dt; ai.tt -= dt; ai.hold -= dt; if (ai.t > 0) { if (j.state === 'ride') hands(sim, j); return; } ai.t = rand(.07, .13);
    if (j.state === 'ride') return drive(sim, j, sk); if (j.state === 'foot') return onFoot(sim, j, sk);
  };
  function hands(sim, j) { const ai = j.ai, c = j.ctl; if (ai.side) { const cb = j.cab[ai.side]; if (ai.hold <= 0 || (!cb && ai.fired)) { c[ai.side] = false; ai.side = null; ai.fired = false; } else { c[ai.side] = true; if (cb) ai.fired = true; } } }
  function drive(sim, j, sk) {
    const ai = j.ai, c = j.ctl, r = j.rocket, sp = flat(r.v), race = sim.mode === 'race'; let goal;
    if (race) { const P = sim.arena.path; if (ai.wp === undefined) ai.wp = 0; const cur = j.cp % 7; if (cur === 6) goal = { x: sim.arena.startAt.x + 30, z: sim.arena.startAt.z + ai.lane }; else { const e = P[cur * 2], x = P[cur * 2 + 1], corner = sim.arena.corners[cur]; goal = dist2(r.p, corner) > 24 ? { x: e.x + (Math.abs(e.z - corner.z) > 1 ? ai.lane : 0), z: e.z + (Math.abs(e.x - corner.x) > 1 ? ai.lane : 0) } : x; if (dist2(r.p, corner) < 21) goal = x; } }
    else if (!(goal = sim.ball && sim.chase(j, sk))) {
      const bad = !ai.tgt || ai.tgt.state === 'out' || ai.tt <= 0;
      if (bad) { // someone on foot is a gift; the player only gets so many hunters at once
        const on = sim.player ? sim.jockeys.filter(k => k !== j && k.state === 'ride' && k.ai.tgt === sim.player).length : 0; let best = null, bs = 1e9;
        for (const k of sim.jockeys) { if (!sim.foe(j, k) || k.state === 'out') continue; const p = k.rocket ? k.rocket.p : k.p; let s = (dist2(r.p, p) + (sim.ball ? dist2(sim.ball.p, p) * .6 : 0)) * rand(.7, 1.3) - (k.rocket ? 0 : 26 * sk) - (100 - k.grip) * .12; if (k.human && on >= (sim.ball ? 1 : [1, 2, 4][sim.skill])) s += 90; if (s < bs) { bs = s; best = k; } } ai.tgt = best; ai.tt = rand(1.6, 4);
      }
      const k = ai.tgt; if (!k) { goal = { x: 0, z: 0 }; } else { const p = k.rocket ? k.rocket.p : k.p, v = k.rocket ? k.rocket.v : k.v, d = dist2(r.p, p), lead = clamp(d / Math.max(sp, 14), 0, 1.3) * (.4 + sk * .6), side = k.rocket && d < 30 ? 5.5 * Math.sign(ai.lane || 1) : 0; goal = { x: p.x + v.x * lead + Math.cos(r.yaw) * side, z: p.z + v.z * lead - Math.sin(r.yaw) * side }; }
    }
    const to = route(sim, r.p, goal), want = Math.atan2(to.x - r.p.x, to.z - r.p.z), [dir, ahead] = feel(sim, r.p, r.yaw, want, clamp(sp * 1.15, 16, 44), 1.7, r.p.y), diff = angDiff(r.yaw, dir), off = angDiff(r.yaw, want);
    c.steer = clamp(-diff * 2.6, -1, 1); c.thr = ahead < sp * .55 || (ai.slow && sim.ball) ? -1 : Math.abs(off) > 1.1 ? -.3 : 1; c.boost = Math.abs(off) < .22 && ahead > 38 && j.boost > (ai.go ? .05 : .55) && Math.random() < .3 + sk && !(sim.ball && ai.slow); ai.go = c.boost;
    if (sim.ball && !ai.side) sim.lasso(j, sk);
    if (!ai.side && Math.random() < .25 + sk * .5) { // reach for a cable: corners first, then rivals
      const s = off > 0 ? 'L' : 'R'; if (Math.abs(off) > .75 && sp > 18) { const T = sim.alongside(j, s, 26); if (T && !T.ref.st && !T.ref.ball) { ai.side = s; ai.hold = clamp(Math.abs(off) / (sp / Math.max(T.d, 7)) * .92, .25, 2.2); ai.fired = false; } }
      else if (Math.random() < (race ? .06 : .3) * sk) for (const q of BS.shuffle(['L', 'R'])) { const T = sim.alongside(j, q, 27); if (T && T.ref.st && T.ref.name && !(T.ref.human && Math.random() > .35 + sk * .5)) { ai.side = q; ai.hold = rand(.9, 2.1); ai.fired = false; break; } }
    }
    const cb = ai.side && j.cab[ai.side]; if (cb && cb.state === 'on') { if (cb.b.kind === 'post') { if (Math.abs(off) < .3 || ahead < 7) ai.hold = 0; } else if (cb.b.kind === 'ball') sim.towing(j); else { const v = sim.rival(cb.b); c.steer = ai.side === 'L' ? .75 : -.75; if (ahead < 16) c.steer = clamp(-diff * 2.6, -1, 1); if (v && Math.random() < .10 * sk) c.act = true; if (!v?.rocket && cb.t > (cb.b.kind === 'rocket' ? .4 : 1.6 + sk)) ai.hold = 0; } } hands(sim, j);
  }
  function onFoot(sim, j, sk) {
    const ai = j.ai, c = j.ctl; let best = null, bs = 1e9; for (const r of sim.rockets) { if (r.rider || r.drop && r.p.y > 30) continue; const d = dist2(r.p, j.p); if (d < bs) { bs = d; best = r; } }
    let goal = best ? route(sim, j.p, best.p) : null, threat = null, tt = 1.1;
    for (const r of sim.rockets) { if ((!r.rider && r.wild <= 0) || r.drop) continue; const dx = j.p.x - r.p.x, dz = j.p.z - r.p.z, v2 = r.v.x ** 2 + r.v.z ** 2; if (v2 < 100) continue; const t = (dx * r.v.x + dz * r.v.z) / v2; if (t < 0 || t > tt) continue; const m = Math.hypot(dx - r.v.x * t, dz - r.v.z * t); if (m < 3.4) { threat = r; tt = t; } }
    let mx = 0, mz = 0; if (threat) { const s = Math.hypot(threat.v.x, threat.v.z), nx = -threat.v.z / s, nz = threat.v.x / s, side = (j.p.x - threat.p.x) * nx + (j.p.z - threat.p.z) * nz >= 0 ? 1 : -1; mx = nx * side; mz = nz * side; if (tt < .5 && j.rollCd <= 0 && Math.random() < .15 + sk * .42) c.act = true; }
    else { const w = goal ? Math.atan2(goal.x - j.p.x, goal.z - j.p.z) : Math.atan2(-j.p.x, -j.p.z), [d] = feel(sim, j.p, w, w, 9, .7, j.p.y + .8); mx = Math.sin(d); mz = Math.cos(d); if (!goal) { mx *= .4; mz *= .4; } }
    c.mx = mx; c.mz = mz; const cb = j.cab.F; if (cb) { if (cb.state === 'on' && cb.b.kind === 'post') cb.t > .2 && (c.act = true); return; } if (!j.ammo || j.cd.F > 0 || (ai.shot = (ai.shot ?? rand(.4, 1.2)) - .1) > 0) return;
    const shoot = T => { j.aim = Math.atan2(T.x - j.p.x, T.z - j.p.z); j.aimP = .03; c.tgt = Math.random() < .35 + sk * .6 ? T : null; if (!c.tgt) j.aim += rand(-.25, .25); c.fire = true; ai.shot = rand(.5, 1.7 - sk * .6); };
    if (best && bs > 9 && bs < 40 && best.wild <= 0 && !best.drop && sim.clean(j.p, j.p.y + 1.25, best.p)) return shoot({ x: best.p.x, y: best.p.y, z: best.p.z, make: () => ({ kind: 'rocket', ref: best }), ref: best });
    const prey = sim.jockeys.filter(k => sim.foe(j, k) && k.state === 'ride' && dist2(k.rocket.p, j.p) < 27 && sim.clean(j.p, j.p.y + 1.25, k.rocket.p)).sort((a, b) => dist2(a.rocket.p, j.p) - dist2(b.rocket.p, j.p))[0]; const high = Math.random() < .15; if (prey && !(prey.human && Math.random() > .3 + sk * .5)) shoot({ x: prey.rocket.p.x, y: prey.rocket.p.y + 1, z: prey.rocket.p.z, make: () => sim.snag(prey, high), ref: prey });
  }
  BS.Sim = Sim; BS.FULL = FULL; BS.CABLE = { LEFT, RIGHT, FOOTC, WIRE };
})();
