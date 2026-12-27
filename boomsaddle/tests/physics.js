// Referees bot matches: nothing solid may pass through anything else solid.  node tests/physics.js [matches] [arena or mode]
const { MATCHES } = require('./load.js'), N = +process.argv[2] || 2, DT = +process.env.DT || 1 / 60, { R, MOUTH, BAR } = BS.BALL; let bad = 0;
const seg = (a, b, x, z) => { const dx = b.x - a.x, dz = b.z - a.z, u = BS.clamp(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz || 1), 0, 1); return [Math.hypot(a.x + dx * u - x, a.z + dz * u - z), a.y + (b.y - a.y) * u]; };
const through = (o, a, b) => { // metres of a line that lie inside a box
  const [au, av] = BS.Arena.local(o, a.x, a.z), [bu, bv] = BS.Arena.local(o, b.x, b.z); let s = 0, e = 1; for (const [p, q, h] of [[au, bu, o.hx], [av, bv, o.hz], ...(o.low > -9 ? [[a.y - (o.top + o.low) / 2, b.y - (o.top + o.low) / 2, (o.top - o.low) / 2]] : [])]) { const d = q - p; if (Math.abs(d) < 1e-6) { if (Math.abs(p) > h) return 0; } else { let m = (-h - p) / d, n = (h - p) / d; if (m > n) [m, n] = [n, m]; s = Math.max(s, m); e = Math.min(e, n); } } if (e <= s || a.y + (b.y - a.y) * (s + e) / 2 > o.top) return 0; return (e - s) * Math.hypot(b.x - a.x, b.z - a.z);
};
for (const [id, mode] of MATCHES.filter(q => !process.argv[3] || q.join('/').includes(process.argv[3]))) {
  const found = {}, worst = {}, note = (k, v = 1, at = '') => { found[k] = (found[k] || 0) + 1; if (!(worst[k]?.v >= v)) worst[k] = { v, at }; }; let secs = 0, top = { rocket: 0, rider: 0, ball: 0 }; const live = new Set(), mark = (k, key, v, at) => { if (!live.has(k + key)) { live.add(k + key); note(k, v, at); } }, clear = (k, key) => live.delete(k + key);
  for (let m = 0; m < N; m++) {
    const a = BS.arenas[id].build(mode); let shoved = 0; const sim = new BS.Sim(a, { mode, skill: m % 3, attract: true, emit: (k, d) => { if (k === 'goal' && sim.ball.p.y > BAR - R + .3) note('goals scored through or over the bar', sim.ball.p.y); if (k === 'boom' || k === 'unseat' || k === 'mount' || k === 'kickoff') shoved = 2; } }); sim.phase = 'play'; const was = new Map();
    while (sim.phase !== 'over' && sim.t < 260) {
      const t0 = sim.t; sim.step(DT); secs += sim.t - t0; shoved--;
      for (const c of sim.cables) if (c.state === 'on') {
        const own = p => [c.a, c.b].some(e => e.kind === 'post' && Math.hypot(e.x - p.x, e.z - p.z) < .1); let hit = 0; for (const p of a.circles) { if (own(p)) continue; const [d, y] = seg(c.pa, c.pb, p.x, p.z); if (d < (p.core ? p.core * .97 : p.r * .7) && y < p.top) hit = 1; } hit ? mark('lines through posts', c.id, 1) : clear('lines through posts', c.id);
        let w = 0; for (const o of a.boxes) w = Math.max(w, through(o, c.pa, c.pb)); w > .6 ? mark('lines through walls', c.id, w) : clear('lines through walls', c.id);
      }
      const bodies = [...sim.rockets.filter(r => !r.drop).map(r => ['rocket', r, .95, r.p.y]), ...sim.jockeys.filter(j => !j.rocket && j.state !== 'out').map(j => ['rider', j, .55, j.p.y + .8]), ...sim.drums.map(d => ['drum', d, .7, d.p.y]), ...(sim.ball ? [['ball', sim.ball, R, sim.ball.p.y - R * .7]] : [])];
      for (const [k, q, rad, y] of bodies) {
        const sp = Math.hypot(q.v.x, q.v.z), id2 = q.id, at = `(${q.p.x.toFixed(0)}, ${q.p.z.toFixed(0)}) at ${sim.t.toFixed(1)} s`; if (k in top) top[k] = Math.max(top[k], sp); let deep = 0;
        for (const c of a.circles) if (y < c.top) deep = Math.max(deep, c.r + rad - Math.hypot(q.p.x - c.x, q.p.z - c.z)); for (const o of a.boxes) if (y < o.top && !(q.p.y < o.low)) { const [u, v] = BS.Arena.local(o, q.p.x, q.p.z), du = Math.max(0, Math.abs(u) - o.hx), dv = Math.max(0, Math.abs(v) - o.hz); if (du + dv > 0) deep = Math.max(deep, rad - Math.hypot(du, dv)); else deep = Math.max(deep, rad + Math.min(o.hx - Math.abs(u), o.hz - Math.abs(v))); }
        deep > .45 ? mark(`${k}s sunk into posts or walls`, id2, deep, at) : clear(`${k}s sunk into posts or walls`, id2);
        const w = was.get(q); if (w && !shoved && !w.drop) { const d = Math.hypot(q.p.x - w.x, q.p.z - w.z), max = Math.max(sp, w.sp) * DT + .7; if (d > max && d < 40) note(`${k}s jumping`, d - max + .7, at); for (const o of a.boxes) if (y < o.top && !(q.p.y < o.low) && Math.min(o.hx, o.hz) < .6) { const [u, v] = BS.Arena.local(o, q.p.x, q.p.z), [u0, v0] = BS.Arena.local(o, w.x, w.z), thin = o.hx < o.hz ? [u, u0, (v + v0) / 2, o.hz] : [v, v0, (u + u0) / 2, o.hx]; if (thin[0] * thin[1] < 0 && Math.abs(thin[2]) < thin[3]) note(`${k}s through a thin wall`, 1, at); } }
        was.set(q, { x: q.p.x, z: q.p.z, sp, drop: q.drop }); if (q.p.y < a.ground(q.p.x, q.p.z) - .4) note(`${k}s under the ground`, a.ground(q.p.x, q.p.z) - q.p.y, at);
      }
      const L = sim.rockets.filter(r => !r.drop); for (let i = 0; i < L.length; i++) for (let k = i + 1; k < L.length; k++) if (Math.abs(L[i].p.y - L[k].p.y) < 1.2) { const d = BS.dist2(L[i].p, L[k].p), key = L[i].id + '-' + L[k].id; d < .7 ? mark('rockets inside each other', key, .7 - d) : clear('rockets inside each other', key); }
      if (sim.ball) {
        const b = sim.ball.p; for (const g of a.goals) if (Math.abs(b.z) < MOUTH + 1) { const d = Math.hypot(b.x - g.x, b.y - BAR - .6); d < R + .1 ? mark('ball through the crossbar', g.team, R + .6 - d) : clear('ball through the crossbar', g.team); }
        for (const r of L) { const d = BS.dist2(r.p, b), key = 'b' + r.id; d < R - .6 && Math.abs(r.p.y - b.y) < R - .4 ? mark('rockets inside the ball', key, R - d) : clear('rockets inside the ball', key); }
      }
      live.size > 5000 && live.clear();
    }
  }
  const per = v => (v / secs * 60).toFixed(1); console.log(`${id}/${mode}: ${secs.toFixed(0)} s watched, top speeds ${Object.entries(top).filter(([, v]) => v).map(([k, v]) => `${k} ${v.toFixed(0)}`).join(', ')}`); for (const k in found) console.log(`   ${k}: ${found[k]} (${per(found[k])} a minute), worst ${worst[k].v.toFixed(2)} ${worst[k].at}`); if (!Object.keys(found).length) console.log('   clean'); bad += Object.values(found).filter(n => n / secs * 60 > .3).length; // a stray graze is fine; anything regular is a bug
}
process.exit(bad ? 1 : 0);
