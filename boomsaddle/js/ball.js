'use strict';
// Ball mode: two crews, one iron wrecking ball, a goal at each end. Adds to BS.Sim.
// Ram the ball, or hook it and tow it. Nobody is ever out; losing your seat only costs you time.
(() => {
  const { clamp, rand, dist2, angDiff } = BS, flat = v => Math.hypot(v.x, v.z);
  const R = 2.7, MOUTH = 13, BAR = 9.5, TARGET = 5, LIMIT = 180, CAP = 56, G = 27, ROOF = .3, SHOCK = 3;
  // Team 0 defends the goal at -x and attacks +x. c and d are the paint, text is for lettering.
  BS.TEAMS = [{ name: 'Cobalt', c: '#2f78c4', d: '#c9cfd2', text: '#8fc0ea' }, { name: 'Sulphur', c: '#f0b81e', d: '#2a2624', text: '#f0c63c' }];
  BS.BALL = { R, MOUTH, BAR, TARGET, ROOF, SHOCK };
  BS.kitOut = (st, t) => ({ ...st, a: BS.TEAMS[t].c, b: BS.TEAMS[t].d, kit: t });
  const SPOTS = [[-52, 0], [-36, -16], [-36, 16], [-62, -32], [-82, 6]], way = t => t === 0 ? 1 : -1;

  Object.assign(BS.Sim.prototype, {
    setupBall() { this.score = [0, 0]; this.golden = false; this.limit = LIMIT; this.ball = { ball: true, id: this.nid++, p: { x: 0, y: R, z: 0 }, v: { x: 0, y: 0, z: 0 } }; for (const j of this.jockeys) j.goals = 0; this.kickoff(3.2); },
    kickoff(count) {
      for (const c of [...this.cables]) this.cut(c); this.rockets.length = 0; this.queue.length = 0; this.drums.length = 0; for (const [x, z] of this.arena.drumAt) this.addDrum(x, z);
      Object.assign(this.ball, { p: { x: 0, y: R, z: 0 }, v: { x: 0, y: 0, z: 0 }, last: null, touch: [null, null], idle: 0, quiet: 0 }); for (const j of this.jockeys) j.zap = j.burnt = 0; const n = [0, 0];
      for (const j of this.jockeys) {
        const [x, z] = SPOTS[n[j.team]++], s = way(j.team), r = this.addRocket(x * s, z * s, s * Math.PI / 2, j.st); this.arena.resolve(r.p, 4, 1);
        Object.assign(j, { rocket: null, grip: 100, boost: 1, ammo: 3, dragT: 0, struggle: 0, roll: 0, was: { L: true, R: true } }); Object.assign(j.ai, { tgt: null, tt: 0, side: null, fired: false, hold: 0, job: null }); this.seat(j, r, true);
      }
      this.phase = 'count'; this.count = count; if (this.t) this.emit('kickoff', {});
    },
    touch(j) { if (!j) return; const b = this.ball; b.last = j; b.touch[j.team] = j; b.quiet = 0; },
    heave(j, c) { // an aimed shot: throws the ball the way your nose points and kills most of its swing
      const v = this.ball.v, x = Math.sin(j.rocket.yaw), z = Math.cos(j.rocket.yaw), f = v.x * x + v.z * z, k = .25; v.x = v.x * k + x * (f * (1 - k) + 17); v.z = v.z * k + z * (f * (1 - k) + 17); v.y += 3; this.touch(j); this.emit('heave', { j, p: c.pb });
    },
    // The ball against everything solid: posts, crossbars, signs, car roofs, the fence and the netting on top of the goals.
    knock() {
      const b = this.ball, p = b.p, v = b.v, hits = this.arena.sphere(p, R);
      for (const g of this.arena.goals) { const u = (p.x - g.x) * g.side; if (u < 0 || Math.abs(p.z) > MOUTH + 1.4) continue; const k = Math.hypot(1, ROOF), side = p.y > BAR + .6 + u * ROOF ? 1 : -1, d = (p.y - BAR - .6 - u * ROOF) / k * side; if (d >= R) continue; const n = { nx: -g.side * ROOF / k * side, ny: side / k, nz: 0, net: true }; p.x += n.nx * (R - d); p.y += n.ny * (R - d); hits.push(n); }
      for (const h of hits) {
        const vn = -(v.x * h.nx + v.y * h.ny + v.z * h.nz); if (vn <= 0) continue; const e = vn < 2.5 ? 1 : h.net ? 1.3 : 1.68; v.x += h.nx * vn * e; v.y += h.ny * vn * e; v.z += h.nz * vn * e;
        if (vn > 8 && !h.net) { const at = { x: p.x - h.nx * R, y: p.y - h.ny * R, z: p.z - h.nz * R }; this.emit('ballhit', { p: at, v: vn }); if (h.o?.bar) this.emit('bar', { p: at, j: b.last }); }
      }
    },
    // The ball is live. Current creeps up any line hooked to it; hang on for SHOCK seconds and it reaches you.
    // Every rider has their own clock, whichever side they are on. It runs down slowly, so tapping off and on does not dodge it.
    current(dt) {
      const b = this.ball, on = c => c.state === 'on' && (c.a.ref === b || c.b.ref === b);
      for (const j of this.jockeys) {
        j.burnt = Math.max(0, (j.burnt || 0) - dt); const mine = [j.cab.L, j.cab.R, j.cab.F].filter(c => c && on(c));
        if (!mine.length || this.phase !== 'play') { j.zap = Math.max(0, (j.zap || 0) - dt * .8); continue; }
        j.zap = (j.zap || 0) + dt; for (const c of mine) c.live = Math.min(1, j.zap / SHOCK); if (j.zap >= SHOCK) this.shock(j, null);
      }
      for (const c of [...this.cables]) if (c.side === 'W' && on(c) && this.phase === 'play') { // tied to something: it burns through, and shocks any rival on the far end
        c.live = Math.min(1, (c.live || 0) + dt / SHOCK); if (c.live < 1) continue; const v = this.rival(c.a) || this.rival(c.b); if (v && this.foe(v, c.owner)) this.shock(v, c.owner); this.cut(c, true);
      }
    },
    shock(j, by) {
      const b = this.ball, r = j.rocket; for (const k of ['L', 'R', 'F']) { const c = j.cab[k]; if (c && (c.a.ref === b || c.b.ref === b)) this.cut(c); j.cd[k] = Math.max(j.cd[k], .9); }
      j.zap = 0; j.burnt = 2; j.ai.side = null; this.emit('shock', { j, by, p: r ? r.p : j.p, q: b.p });
      if (!r) { this.trip(j, rand(-5, 5), rand(-5, 5)); return; }
      j.boost = 0; r.v.x *= .5; r.v.z *= .5; r.yr += rand(-1, 1) * 3; j.grip -= 50; j.hurtT = 0; if (by) { j.lastBy = by; j.lastT = this.t; } if (j.grip <= 0) this.unseat(j, by, 'SHOCKED'); // half your grip, however tough you are
    },
    ballStep(dt) {
      if (this.phase === 'goal' && (this.goalT -= dt) <= 0) { if (this.golden || Math.max(...this.score) >= TARGET) return this.fullTime(); this.kickoff(2.2); }
      if (this.phase === 'count' || this.phase === 'over') return;
      if (this.phase === 'play' && this.clock >= this.limit && !this.golden) { if (this.score[0] !== this.score[1]) return this.fullTime(); this.golden = true; this.emit('overtime', {}); }
      const a = this.arena, b = this.ball, p = b.p, v = b.v; v.y -= G * dt; const fast = Math.hypot(v.x, v.y, v.z), n = Math.max(1, Math.ceil(fast * dt / .7)); for (let i = 0; i < n; i++) { p.x += v.x * dt / n; p.y += v.y * dt / n; p.z += v.z * dt / n; this.knock(); } const floor = a.ground(p.x, p.z) + R;
      if (p.y < floor) { p.y = floor; if (v.y < -5) this.emit('bounce', { p, v: -v.y }); v.y = v.y < -3 ? -v.y * .5 : 0; const k = Math.exp(-dt * .3); v.x *= k; v.z *= k; }
      const sp = flat(v); if (sp > CAP) { v.x *= CAP / sp; v.z *= CAP / sp; }
      for (const r of this.rockets) {
        if (r.drop || Math.abs(r.p.y - p.y) > R + .7 || Math.abs(r.p.x - p.x) > 6 || Math.abs(r.p.z - p.z) > 6) continue; const ex = Math.sin(r.yaw) * 1.15, ez = Math.cos(r.yaw) * 1.15; let D = 99, nx = 0, nz = 0;
        for (const s of [1, -1]) { const x = p.x - r.p.x - ex * s, z = p.z - r.p.z - ez * s, d = Math.hypot(x, z) || .01; if (d < D) { D = d; nx = x / d; nz = z / d; } } if (D > R + .8) continue;
        const o = R + .8 - D; p.x += nx * o * .6; p.z += nz * o * .6; r.p.x -= nx * o * .4; r.p.z -= nz * o * .4; const into = -(v.x * nx + v.z * nz), rel = (r.v.x - v.x) * nx + (r.v.z - v.z) * nz, j = r.rider; if (rel <= 0) continue;
        if (j && into > 13 && b.last && this.foe(j, b.last)) this.hurt(j, (into - 9) * 2.5, b.last, 'BEANED'); // a ball coming at you is a weapon
        const rs = flat(r.v) || 1, hx = nx * .55 + r.v.x / rs * .45, hz = nz * .55 + r.v.z / rs * .45, hm = Math.hypot(hx, hz) || 1; // a glancing hit still goes roughly where you were heading
        v.x += hx / hm * rel * 1.16; v.z += hz / hm * rel * 1.16; if (p.y < floor + .3) v.y += rel * .15; r.v.x -= nx * rel * .28; r.v.z -= nz * rel * .28; if (j) this.touch(j); if (rel > 6) this.emit('ballhit', { p: { x: p.x - nx * R, y: p.y, z: p.z - nz * R }, v: rel, j });
      }
      for (const j of this.jockeys) if (!j.rocket && j.state !== 'out' && p.y - j.p.y < R + 1.6) { const x = j.p.x - p.x, z = j.p.z - p.z, d = Math.hypot(x, z) || .01; if (d > R + .5) continue; j.p.x = p.x + x / d * (R + .5); j.p.z = p.z + z / d * (R + .5); if (sp > 7 && j.roll <= 0) this.trip(j, v.x * .5, v.z * .5); }
      for (const d of [...this.drums]) if (dist2(d.p, p) < R + .7 && p.y - d.p.y < R + 1) { if (sp > 6) { d.by = b.last; this.blow(d); } else { d.v.x += (d.p.x - p.x) * 3; d.v.z += (d.p.z - p.z) * 3; } }
      this.current(dt); let held = false; for (const c of this.cables) if (c.state === 'on' && (c.b.ref === b || c.a.ref === b)) { held = true; if (c.taut && c.side !== 'W') this.touch(c.owner); }
      if (flat(v) > CAP) { const k = CAP / flat(v); v.x *= k; v.z *= k; } if (this.phase !== 'play') return;
      // The crowd throws it back if it dies against the fence or everybody forgets about it.
      const edge = Math.abs(p.x) > a.hx - 9 || Math.abs(p.z) > a.hz - 9; b.quiet += dt; b.idle = !held && sp < 5 ? b.idle + dt * (edge ? 1 : .4) : 0;
      if (b.idle > 3.5 || b.quiet > 13) { for (const c of [...this.cables]) if (c.b.ref === b || c.a.ref === b) this.cut(c, true); const d = Math.hypot(p.x, p.z) || 1; const up = p.y > BAR; v.x = -p.x / d * (up ? 9 : 27); v.z = -p.z / d * (up ? 9 : 27); v.y = up ? 24 : 13; b.idle = b.quiet = 0; b.last = null; b.touch = [null, null]; this.emit('thrown', { p }); }
      for (const g of a.goals) if ((p.x - g.x) * g.side > .8 && Math.abs(p.z) < MOUTH && p.y < BAR) return this.goal(1 - g.team, g);
    },
    goal(team, g) {
      const b = this.ball, own = !b.touch[team] && !!b.last, j = b.last && b.last.team === team ? b.last : b.touch[team]; this.score[team]++; if (j) j.goals++; this.phase = 'goal'; this.goalT = this.golden || this.score[team] >= TARGET ? 1.8 : 3.1; this.emit('goal', { team, j, own: own ? b.last : null, p: { x: g.x, y: 4, z: b.p.z } });
    },
    fullTime() { this.phase = 'over'; this.winTeam = this.score[0] > this.score[1] ? 0 : 1; this.winner = this.standing().find(j => j.team === this.winTeam); this.emit('over', { j: this.winner, team: this.winTeam }); },

    // ---- Team play for the bots -----------------------------------------------------
    jobs() { // two go for the ball, one minds the goal, the rest make trouble
      if (this.t < (this.jobsAt || 0)) return; this.jobsAt = this.t + .35; const b = this.ball;
      for (const t of [0, 1]) {
        const s = way(t), L = this.jockeys.filter(j => j.team === t && j !== this.player && j.rocket).map(j => ({ j, d: dist2(j.rocket.p, b.p) + ((j.rocket.p.x - b.p.x) * s > 4 ? 16 : 0) - (j.ai.job === 'ball' ? 9 : 0) })).sort((p, q) => p.d - q.d); const n = this.player && (t === this.player.team || this.skill === 0 || (this.skill === 1 && this.score[t] >= this.score[1 - t])) ? 1 : 2; // you are your side's second; Pros only send two when behind
        L.forEach((e, i) => e.j.ai.job = i < n ? 'ball' : 'rough'); if (!this.golden && L.length > n) { const k = L.slice(n).sort((p, q) => p.j.rocket.p.x * s - q.j.rocket.p.x * s)[0]; k.j.ai.job = 'keep'; }
      }
    },
    chase(j, sk) { // where this rider should be heading, or null to go and pick a fight
      this.jobs(); const ai = j.ai, r = j.rocket, b = this.ball, a = this.arena, s = way(j.team), gx = 96 * s; ai.slow = ai.rush = false; let job = ai.job || 'ball'; if (job === 'rough') return null;
      if (job === 'keep') { if (dist2(b.p, { x: -gx, z: 0 }) < 48 || (b.v.x * s < -14 && b.p.x * s < 0)) job = 'ball'; else { ai.slow = true; return { x: -gx + s * 19, z: clamp(b.p.z * .4, -11, 11) + Math.sin(this.t * .9 + j.id) * 13 }; } }
      const cb = [j.cab.L, j.cab.R].find(c => c && c.state === 'on' && c.b.ref === b); if (cb) { ai.rush = true; return { x: gx - s * 4, z: clamp(r.p.z * .3, -8, 8) }; }
      const d = dist2(r.p, b.p), t = clamp(d / Math.max(flat(r.v), 22), 0, 1.3) * (.55 + sk * .4), bx = clamp(b.p.x + b.v.x * t, -a.hx + 4, a.hx - 4), bz = clamp(b.p.z + b.v.z * t, -a.hz + 4, a.hz - 4), aim = Math.atan2(gx - bx, -bz + rand(-7, 7) * (1 - sk)), ux = Math.sin(aim), uz = Math.cos(aim), dx = bx - r.p.x, dz = bz - r.p.z, m = Math.hypot(dx, dz) || 1, along = (dx * ux + dz * uz) / m;
      if (along > .62 || (m < 9 && along > .2)) { ai.rush = true; const off = clamp(m * .28, 0, 3); return { x: bx - ux * off, z: bz - uz * off }; } // lined up: drive through it
      const side = Math.sign((r.p.x - bx) * -uz + (r.p.z - bz) * ux) || 1; return { x: clamp(bx - ux * 21 - uz * side * 9, -a.hx + 8, a.hx - 8), z: clamp(bz - uz * 21 + ux * side * 9, -a.hz + 8, a.hz - 8) }; // go round behind it
    },
    lasso(j, sk) { // throw a cable on the ball when already pointing the right way
      const ai = j.ai, r = j.rocket, b = this.ball, s = way(j.team); if (ai.job === 'rough' || j.burnt > 0 || j.zap > 1.3 || Math.random() > .12 + sk * .4) return; const d = dist2(r.p, b.p); if (d > 24 || Math.cos(angDiff(r.yaw, Math.atan2(96 * s - r.p.x, -r.p.z))) < .45 || (96 - b.p.x * s) < 22) return;
      for (const q of ['L', 'R']) { const T = this.alongside(j, q, 26); if (T && T.ref === b) { ai.side = q; ai.hold = rand(1.5 + sk * .6, 3.35 - sk * .4) - (j.zap || 0); ai.fired = false; return; } }
    },
    towing(j) { // let go once it is running for the goal mouth by itself
      const b = this.ball, s = way(j.team), run = b.v.x * s, left = 96 - b.p.x * s; if (left < 12 || (run > 12 && left < 34 && Math.abs(b.p.z + b.v.z * left / run) < MOUTH - 3)) j.ai.hold = 0;
    },
  });
})();
