'use strict';
// Three arenas. Each returns a scene group, colliders, cable points, spawns and a palette.
(() => {
  const T = THREE, { Builder, mats, sign, INK, CREAM, STEEL } = BS;
  const GID = .03; // ground ink id: painted lines share it, so they get no outline

  class Arena {
    constructor(info, seed) {
      Object.assign(this, info); this.group = new T.Group(); this.circles = []; this.boxes = []; this.hooks = []; this.spin = []; this.drums = [];
      this.b = new Builder(); this.g = new Builder(); this.rnd = BS.rng(seed);
    }
    ground() { return 0; }
    r(a, b) { return a + this.rnd() * (b - a); }
    // core is how close a cable's line has to come to a post before it parts: the drawn thickness, where that is less than the collider.
    circle(x, z, r, top = 9, hook = true, y, core = r * .9) { const o = { x, z, r, top: this.ground(x, z) + top, hook, core }; this.circles.push(o); if (hook) this.hooks.push({ x, z, y: y ?? this.ground(x, z) + 2.2, r }); return o; }
    // low is for things hung in the air, like a crossbar; everything else goes down into the ground.
    box(x, z, hx, hz, rot = 0, top = 30, low = -99) { const o = { x, z, hx, hz, c: Math.cos(rot), s: Math.sin(rot), top, low, rad: Math.hypot(hx, hz) }; this.boxes.push(o); return o; }
    // Turns world x,z into a box's own axes and back.
    static local(o, x, z) { const dx = x - o.x, dz = z - o.z; return [dx * o.c - dz * o.s, dx * o.s + dz * o.c]; }
    static world(o, u, v) { return [u * o.c + v * o.s, -u * o.s + v * o.c]; }
    // Pushes a body out of walls, posts and the boundary. Returns the deepest hit normal, or null.
    resolve(p, rad, y) {
      let hit = null, best = 0;
      const push = (nx, nz, d) => { p.x += nx * d; p.z += nz * d; if (d > best) { best = d; hit = { nx, nz }; } };
      if (this.round) { const d = Math.hypot(p.x, p.z), m = this.round - rad; if (d > m) push(-p.x / d, -p.z / d, d - m); }
      else { if (p.x > this.hx - rad) push(-1, 0, p.x - this.hx + rad); if (p.x < rad - this.hx) push(1, 0, rad - this.hx - p.x); if (p.z > this.hz - rad) push(0, -1, p.z - this.hz + rad); if (p.z < rad - this.hz) push(0, 1, rad - this.hz - p.z); }
      for (const c of this.circles) { const dx = p.x - c.x, dz = p.z - c.z, m = c.r + rad; if (Math.abs(dx) < m && Math.abs(dz) < m && y < c.top) { const d = Math.hypot(dx, dz) || .01; if (d < m) push(dx / d, dz / d, m - d); } }
      for (const o of this.boxes) {
        if (y > o.top || y < o.low - 1 || Math.abs(p.x - o.x) > o.rad + rad || Math.abs(p.z - o.z) > o.rad + rad) continue;
        const [u, v] = Arena.local(o, p.x, p.z), cu = BS.clamp(u, -o.hx, o.hx), cv = BS.clamp(v, -o.hz, o.hz); let du = u - cu, dv = v - cv, d = Math.hypot(du, dv);
        if (d > rad) continue;
        if (d > .0001) { const [nx, nz] = Arena.world(o, du / d, dv / d); push(nx, nz, rad - d); }
        else { const eu = o.hx - Math.abs(u), ev = o.hz - Math.abs(v), [nx, nz] = eu < ev ? Arena.world(o, Math.sign(u) || 1, 0) : Arena.world(o, 0, Math.sign(v) || 1); push(nx, nz, Math.min(eu, ev) + rad); }
      }
      return hit;
    }
    // Distance to the first thing in the way, up to max.
    cast(x, z, dx, dz, max, rad, y, walls = true) {
      let t = max;
      if (walls) {
        if (this.round) { const R = this.round - rad, b = x * dx + z * dz, c = x * x + z * z - R * R, q = b * b - c; if (q > 0) t = Math.min(t, Math.max(0, -b + Math.sqrt(q))); }
        else { if (dx > 0) t = Math.min(t, (this.hx - rad - x) / dx); if (dx < 0) t = Math.min(t, (rad - this.hx - x) / dx); if (dz > 0) t = Math.min(t, (this.hz - rad - z) / dz); if (dz < 0) t = Math.min(t, (rad - this.hz - z) / dz); }
      }
      if (rad > .1) for (const c of this.circles) {
        if (y > c.top) continue; const ox = c.x - x, oz = c.z - z, f = ox * dx + oz * dz; if (f < 0 || f > t + c.r + rad) continue;
        const l = Math.abs(ox * dz - oz * dx), m = c.r + rad; if (l < m) t = Math.min(t, Math.max(0, f - Math.sqrt(m * m - l * l)));
      }
      for (const o of this.boxes) {
        if (y > o.top || y < o.low - 1) continue; const ex = o.x - x, ez = o.z - z; if (ex * ex + ez * ez > (t + o.rad + rad) ** 2) continue;
        const [u, v] = Arena.local(o, x, z), du = dx * o.c - dz * o.s, dv = dx * o.s + dz * o.c; let a = 0, b = t;
        for (const [p, d, h] of [[u, du, o.hx + rad], [v, dv, o.hz + rad]]) { if (Math.abs(d) < 1e-6) { if (Math.abs(p) > h) b = -1; } else { let q = (-h - p) / d, w = (h - p) / d; if (q > w) [q, w] = [w, q]; a = Math.max(a, q); b = Math.min(b, w); } }
        if (a <= b) t = Math.min(t, a);
      }
      return Math.max(0, t);
    }
    sees(a, b) { const dx = b.x - a.x, dz = b.z - a.z, d = Math.hypot(dx, dz) || .01; return this.cast(a.x, a.z, dx / d, dz / d, d, 0, this.ground(a.x, a.z) + 1.4, false) > d - .6; }
    // Moves a body and stops it at the first solid thing, however fast it is going. Returns the hit normal, or null.
    slide(p, v, dt, rad, y) { const n = Math.max(1, Math.ceil(Math.hypot(v.x, v.z) * dt / (rad * .8))); for (let i = 0; i < n; i++) { p.x += v.x * dt / n; p.z += v.z * dt / n; const hit = this.resolve(p, rad, y); if (hit) return hit; } return null; }
    // The same for a big ball, in three dimensions: it can bounce off a crossbar, a car roof or the top of a post.
    sphere(p, R) {
      const out = [], push = (dx, dy, dz, o) => { const d = Math.hypot(dx, dy, dz); if (d >= R || d < .001) return; const n = { nx: dx / d, ny: dy / d, nz: dz / d, o }; p.x += n.nx * (R - d); p.y += n.ny * (R - d); p.z += n.nz * (R - d); out.push(n); };
      for (const c of this.circles) { const dx = p.x - c.x, dz = p.z - c.z, d = Math.hypot(dx, dz) || .01, k = Math.min(1, c.r / d), y = Math.min(p.y, c.top); if (d > c.r + R) continue; if (k === 1 && y === p.y) push(dx / d * .01, 0, dz / d * .01, c); else push(dx * (1 - k), p.y - y, dz * (1 - k), c); }
      for (const o of this.boxes) {
        if (Math.abs(p.x - o.x) > o.rad + R || Math.abs(p.z - o.z) > o.rad + R) continue; const [u, v] = Arena.local(o, p.x, p.z), cu = BS.clamp(u, -o.hx, o.hx), cv = BS.clamp(v, -o.hz, o.hz), y = BS.clamp(p.y, o.low, o.top); let du = u - cu, dv = v - cv;
        if (!du && !dv && y === p.y) { const eu = o.hx - Math.abs(u), ev = o.hz - Math.abs(v); if (eu < ev) du = (Math.sign(u) || 1) * .01; else dv = (Math.sign(v) || 1) * .01; } const [dx, dz] = Arena.world(o, du, dv); push(dx, p.y - y, dz, o);
      }
      const w = this.edge(p, R); if (w) out.push({ nx: w.nx, ny: 0, nz: w.nz, o: null }); return out;
    }
    edge(p, rad) { const x = p.x, z = p.z; if (this.round) { const d = Math.hypot(x, z), m = this.round - rad; if (d > m) { p.x *= m / d; p.z *= m / d; } } else { p.x = BS.clamp(x, rad - this.hx, this.hx - rad); p.z = BS.clamp(z, rad - this.hz, this.hz - rad); } const dx = p.x - x, dz = p.z - z, d = Math.hypot(dx, dz); return d > 1e-6 ? { nx: dx / d, nz: dz / d } : null; }
    // Where a cable from a to b first touches something solid, or null. A post it is tied to does not count.
    // near remembers which side of the line each post was on, so a line swept fast cannot step over one.
    strike(a, b, tied, near) {
      const dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z, L2 = dx * dx + dz * dz; if (L2 < 1) return null; const L = Math.sqrt(L2); let best = 2;
      for (const c of this.circles) {
        const ox = c.x - a.x, oz = c.z - a.z, s = (ox * dz - oz * dx) / L; if (s > 3 || s < -3) { near?.delete(c); continue; }
        const u = (ox * dx + oz * dz) / L2; if (u <= 0 || u >= 1 || a.y + dy * u > c.top || tied.some(t => Math.abs(t.x - c.x) + Math.abs(t.z - c.z) < .1)) { near?.delete(c); continue; }
        const was = near?.get(c); near?.set(c, s); if (Math.abs(s) < c.core || was * s < 0) best = Math.min(best, u);
      }
      for (const o of this.boxes) {
        const ox = o.x - a.x, oz = o.z - a.z; if (Math.abs(ox * dz - oz * dx) > o.rad * L) continue; const [au, av] = Arena.local(o, a.x, a.z), [bu, bv] = Arena.local(o, b.x, b.z); let s = 0, e = 1;
        for (const [p, q, lo, hi] of [[au, bu, -o.hx, o.hx], [av, bv, -o.hz, o.hz], [a.y, b.y, o.low, o.top]]) { const d = q - p; if (Math.abs(d) < 1e-6) { if (p < lo || p > hi) e = -1; } else { const m = (lo - p) / d, n = (hi - p) / d; s = Math.max(s, Math.min(m, n)); e = Math.min(e, Math.max(m, n)); } }
        if (e > s && (e - s) * L > .15) best = Math.min(best, s);
      }
      return best > 1 ? null : { x: a.x + dx * best, y: a.y + dy * best, z: a.z + dz * best };
    }
    clear(x, z, rad) { const p = { x, z }; return !this.resolve(p, rad, this.ground(x, z) + 1); }
    open(rad = 3) { for (let i = 0; i < 80; i++) { const a = Math.random() * BS.TAU, d = Math.sqrt(Math.random()), x = this.round ? Math.cos(a) * d * this.round * .85 : BS.rand(-.88, .88) * this.hx, z = this.round ? Math.sin(a) * d * this.round * .85 : BS.rand(-.88, .88) * this.hz; if (this.clear(x, z, rad)) return { x, z }; } return { x: 0, z: 0 }; }
    paint(w, d, color, x, z, rot = 0, y = .03) { this.g.box(w, .02, d, color, { p: [x, y, z], r: [0, rot, 0], id: GID, glow: -1 }); } // glow below zero: road paint, worn through in places
    crowd(list) { // instanced spectators
      const b = new Builder().cyl(.3, .36, .8, '#fff', { p: [0, .4, 0], seg: 6, id: .4 }).ball(.27, '#d9b090', { p: [0, 1.0, 0], s: .8, seg: 8, seg2: 6, id: .4 });
      const m = new T.InstancedMesh(b.geo(), mats.crowd, list.length), mx = new T.Matrix4(), q = new T.Quaternion(), u = new T.Vector3(0, 1, 0), c = new T.Color();
      const cols = ['#8a4a2c', '#3c4a4c', '#8f7738', '#5a3a34', '#8b8272', '#3a3540', '#6e2c24', '#4a5a4a', '#2e2a28', '#6a5a48'];
      list.forEach((p, i) => { mx.compose(new T.Vector3(p[0], p[1], p[2]), q.setFromAxisAngle(u, p[3]), new T.Vector3(1, .85 + this.rnd() * .3, 1)); m.setMatrixAt(i, mx); m.setColorAt(i, c.set(cols[this.rnd() * cols.length | 0])); });
      m.frustumCulled = false; this.group.add(m);
    }
    put(mesh, x, y, z, ry = 0) { mesh.position.set(x, y, z); mesh.rotation.y = ry; this.group.add(mesh); return mesh; }
    done() { this.group.add(this.b.mesh(mats.solid), this.g.mesh(mats.ground, false, true)); return this; }
    dispose() { this.group.traverse(o => { if (o.isInstancedMesh) o.dispose(); if (o.geometry) o.geometry.dispose(); if (o.tex) { o.tex.dispose(); o.material.dispose(); } }); }

    // -- shared props
    car(x, z, rot, color, solid = true) {
      const m = new T.Matrix4().makeRotationFromEuler(new T.Euler(this.r(-.05, .05), rot, this.r(-.07, .07), 'YXZ')).setPosition(x, this.ground(x, z) - .08, z), b = this.b, w = [0, 0, Math.PI / 2]; // a stripped wreck
      b.box(2, .62, 4.9, color, { m, p: [0, .72, 0] }); b.box(2.04, .16, 4.96, INK, { m, p: [0, .5, 0] }); b.box(1.7, .1, 1.5, '#7a4a30', { m, p: [.1, 1.12, 1.6], r: [-.35, .1, 0] });
      b.slab([[-1.35, 0], [-.85, .68], [.75, .68], [1.35, 0]], 1.66, '#23262a', { m, p: [0, 1.03, -.2], r: [0, Math.PI / 2, 0] }); b.box(1.72, .09, 1.7, color, { m, p: [0, 1.73, -.15] });
      for (const s of [1, -1]) {
        b.slab([[-2.6, 0], [-2.75, .52], [-1.2, .1], [-1.0, 0]], .13, color, { m, p: [s * .93, 1.02, 0], r: [0, -Math.PI / 2, 0] });
        b.cyl(.17, .17, .1, '#3a3836', { m, p: [s * .68, .8, 2.45], r: [Math.PI / 2, 0, 0], seg: 8 });
        for (const q of [1.5, -1.5]) { if (this.rnd() < .35) continue; b.cyl(.4, .4, .28, INK, { m, p: [s * .9, .4, q], r: w, seg: 12 }); b.cyl(.2, .2, .3, '#8a6a50', { m, p: [s * .9, .4, q], r: w, seg: 10 }); }
      }
      if (solid) this.box(x, z, 1.05, 2.5, rot, this.ground(x, z) + 1.9);
    }
    scrap(n, far) { // plates, pipes and dead tyres kicked about the place; too small to matter to a rocket
      for (let i = 0; i < n; i++) {
        const t = this.rnd() * BS.TAU, d = Math.sqrt(this.rnd()), x = this.round ? Math.cos(t) * d * far : this.r(-far, far), z = this.round ? Math.sin(t) * d * far : this.r(-.72, .72) * far; if (!this.clear(x, z, 1.5)) continue; const y = this.ground(x, z), k = this.rnd(), ry = this.r(0, 6);
        if (k < .4) this.b.box(this.r(.5, 1.5), .06, this.r(.4, 1), ['#8a5a3c', '#6d6a66', '#5c4030'][i % 3], { p: [x, y + .08, z], r: [this.r(-.15, .15), ry, this.r(-.15, .15)] });
        else if (k < .65) this.b.cyl(.09, .09, this.r(1, 2.6), '#75655a', { p: [x, y + .1, z], r: [Math.PI / 2, ry, 0], seg: 7 });
        else this.b.add(new T.TorusGeometry(.36, .15, 6, 12), INK, { p: [x, y + .15, z], r: [Math.PI / 2 + this.r(-.1, .1), 0, 0], one: 1 });
      }
    }
    tyres(x, z, n = 3) { const y = this.ground(x, z); for (let i = 0; i < n; i++) this.b.add(new T.TorusGeometry(.42, .2, 6, 12), INK, { p: [x + this.r(-.1, .1), y + .2 + i * .38, z + this.r(-.1, .1)], r: [Math.PI / 2, 0, 0], one: 1 }); }
    stands(x, z, len, rot, rows = 6) {
      const m = new T.Matrix4().makeRotationY(rot).setPosition(x, 0, z), list = [], v = new T.Vector3();
      for (let i = 0; i < rows; i++) {
        this.b.box(len, .9 + i * .9, 1.6, i % 2 ? '#e9d3a8' : CREAM, { m, p: [0, (.9 + i * .9) / 2 + 1.2, -i * 1.6] });
        for (let q = -len / 2 + .6; q < len / 2; q += 1.15) if (this.rnd() < .84) { v.set(q + this.rnd() * .3, 2.1 + i * .9, -i * 1.6).applyMatrix4(m); list.push([v.x, v.y, v.z, rot]); }
      }
      this.b.box(len, 1.3, .3, '#ff7a2f', { m, p: [0, 1.9, .95] }); return list;
    }
  }

  // Lines, goals and nets for ball mode. Each goal wears the colour of the team defending it.
  function pitch(a) {
    const { b, g } = a, L = '#d9cdb4', X = 96, W = BS.BALL.MOUTH; a.goals = [{ x: -X, side: -1, team: 0 }, { x: X, side: 1, team: 1 }];
    a.paint(.7, 148, L, 0, 0); a.g.add(new T.RingGeometry(16, 16.8, 48), L, { p: [0, .035, 0], r: [-Math.PI / 2, 0, 0], id: GID }); a.g.add(new T.CircleGeometry(1.4, 20), L, { p: [0, .035, 0], r: [-Math.PI / 2, 0, 0], id: GID });
    for (const { x, side: s, team } of a.goals) {
      const { c, d, name, text } = BS.TEAMS[team], deep = 8, H = BS.BALL.BAR + .6;
      g.box(deep, .02, W * 2, c, { p: [x + s * deep / 2, .03, 0], id: GID, glow: -1 }); a.paint(.8, W * 2, L, x, 0, 0, .045); a.paint(.6, 60, L, x - s * 20, 0); for (const z of [-30, 30]) a.paint(20, .6, L, x - s * 10, z);
      for (const z of [-W - .9, W + .9]) { b.cyl(.85, .95, H, c, { p: [x, H / 2, z], seg: 12 }); for (const y of [2.4, 5, 7.6]) b.cyl(.98, .98, .7, L, { p: [x, y, z], seg: 12 }); b.ball(1.15, d, { p: [x, H + .7, z] }); a.circle(x, z, .95, H + 1.6); }
      b.cyl(.6, .6, W * 2 + 1.8, c, { p: [x, H, 0], r: [Math.PI / 2, 0, 0], seg: 10 }); a.box(x, 0, .5, W + .9, 0, H + .5, H - .5).bar = true;
      for (const z of [-W - .9, W + .9]) { a.box(x + s * (deep / 2 + .4), z, deep / 2, .3, 0, H); for (let y = 1; y < H; y += 1.6) b.box(deep, .1, .1, L, { p: [x + s * deep / 2, y, z], id: .7, glow: .1 }); for (let q = 1; q < deep; q += 1.6) b.box(.1, H, .1, L, { p: [x + s * q, H / 2, z], id: .7, glow: .1 }); }
      for (let y = 1; y < H; y += 1.6) b.box(.1, .1, W * 2 + 1.8, L, { p: [x + s * deep, y, 0], id: .7, glow: .1 }); for (let z = -W; z <= W; z += 1.6) b.box(.1, H, .1, L, { p: [x + s * deep, H / 2, z], id: .7, glow: .1 });
      // A roof of netting, strung up to the back so the ball rolls off it and out again.
      const lift = BS.BALL.ROOF * deep, ang = Math.atan(BS.BALL.ROOF), run = Math.hypot(deep, lift); for (let z = -W - .9; z <= W + 1; z += 2.78) b.box(run, .1, .1, L, { p: [x + s * deep / 2, H + lift / 2, z], r: [0, 0, s * ang], id: .7, glow: .1 }); for (let q = 1; q <= deep; q += 1.75) b.box(.1, .1, W * 2 + 1.8, L, { p: [x + s * q, H + q * BS.BALL.ROOF, 0], id: .7, glow: .1 });
      for (let z = -W; z <= W; z += 3.25) b.box(.1, lift, .1, L, { p: [x + s * deep, H + lift / 2, z], id: .7, glow: .1 });
      a.put(sign(name.toUpperCase(), 13, 3.6, '#15110e', text, { k: 40 }), x - s * .3, H + 2.6, 0, -s * Math.PI / 2); a.box(x - s * .3, 0, .2, 6.5, 0, H + 4.4, H + .8);
    }
  }

  // ---- 1. Sundown Drive-In: flat, open, full of posts -------------------------
  function driveIn(mode) {
    const ball = mode === 'ball';
    const a = new Arena({
      id: 'drivein', name: 'Sundown Drive-In', riders: 10, hx: 104, hz: 76, song: 0, dust: ['#9c7c5a', '#b0906a', '#84694e'], smokes: [[-60, 3, -120, 2.6], [150, 2, -60, 3.4], [-6, 9.5, 8, .8]],
      look: { lit: '#ffe3ba', shade: '#6e6066', exp: 1.22, fog: '#a8794f', fogR: [110, 420], g1: '#fff', top: '#2c2c33', mid: '#7a4636', low: '#d39350', cloud: '#5b4642', sunC: '#ffdf9c', sunAt: [.35, .16, -1], light: [.55, .5, -.6], ink: '#130d0d', dirt: '#8a6a4c', sunR: .09 },
    }, 11), { b, g } = a;
    g.box(900, .1, 900, '#7d624a', { p: [0, -.06, 0], id: GID, raw: 1 }); g.box(208, .06, 152, '#8d7156', { p: [0, -.02, 0], id: GID, raw: 1 });
    // Parking arcs, painted.
    for (let r = 0; r < 4; r++) for (let i = -9; i <= 9; i++) { const R = 60 + r * 26, t = i * 1.9 * 6 / R * 1.35, x = Math.sin(t) * R, z = -118 + Math.cos(t) * R; if (Math.abs(x) < 98 && z < 72 && z > -70 && !(ball && Math.abs(z) < 40)) a.paint(.35, 6, '#ffe0b8', x, z, t); }
    for (let i = 0; i < 26; i++) a.g.add(new T.CircleGeometry(a.r(1.5, 5), 12), '#6d5644', { p: [a.r(-98, 98), .015, a.r(-70, 70)], r: [-Math.PI / 2, 0, 0], id: GID, raw: 1 });
    // Speaker posts: the main cable points.
    for (const [R, n, step] of [[58, 5, .44], [86, 6, .34], [114, 7, .26], [142, 7, .215], [168, 7, .185]]) for (let i = 0; i < n; i++) {
      const t = (i - (n - 1) / 2) * step, x = Math.sin(t) * R, z = -112 + Math.cos(t) * R * .98; if (Math.abs(x) > 92 || z > 68 || (ball ? Math.abs(z) < 15 || Math.hypot(x, z) < 24 : Math.hypot(x, z - 6) < 21)) continue;
      b.cyl(.55, .7, .5, INK, { p: [x, .25, z] }); b.cyl(.2, .22, 5.4, '#5f6d6a', { p: [x, 2.9, z], seg: 8 }); b.box(1.7, .16, .2, INK, { p: [x, 2.35, z] });
      for (const s of [1, -1]) { b.box(.55, .85, .5, '#a8803a', { p: [x + s * .8, 2.1 - (s > 0 && i % 3 === 0 ? .5 : 0), z], r: [0, 0, s > 0 && i % 3 === 0 ? .5 : 0] }); b.cyl(.17, .17, .08, INK, { p: [x + s * .8, 2.15, z + .27], r: [Math.PI / 2, 0, 0] }); }
      b.add(new T.ConeGeometry(.8, .6, 10, 1, true), '#9a4a34', { p: [x, 5.7, z] }); b.ball(.2, '#ffd98a', { p: [x, 5.45, z], glow: i % 4 ? 1 : -.1, seg: 8 });
      a.circle(x, z, .5, 6, true, undefined, .3);
    }
    if (ball) pitch(a); else {
    // Snack bar in the middle.
    b.box(24, 5, 13, '#c4b08e', { p: [0, 2.5, 6] }); b.box(25.4, .7, 14.4, '#8f3b2a', { p: [0, 5.3, 6] }); b.box(24.2, 1.1, 13.2, '#1fb8a6', { p: [0, .55, 6] });
    for (let i = 0; i < 12; i++) for (const s of [1, -1]) b.box(2, .18, 2.6, i % 2 ? CREAM : '#a63a2a', { p: [-11 + i * 2, 4.1, 6 + s * 7.5], r: [s * .42, 0, 0] });
    for (const s of [1, -1]) { b.box(17, 1.8, .2, '#ffe9a3', { p: [0, 2.7, 6 + s * 6.55], glow: .8 }); b.box(.2, 1.8, 8, '#ffe9a3', { p: [s * 12.05, 2.7, 6], glow: .8 }); }
    a.box(0, 6, 12.6, 7.1, 0, 5.6);
    b.cyl(2.1, 2.1, 9, '#8a5a40', { p: [-5, 8, 6], r: [0, 0, Math.PI / 2], seg: 16 }); for (const q of [-8, -5, -2]) b.cyl(2.2, 2.2, .3, INK, { p: [q, 8, 6], r: [0, 0, Math.PI / 2], seg: 16 }); // fuel tank on the roof
    for (const [x, h] of [[4, 5], [6, 4], [8.6, 6.5]]) { b.cyl(.55, .6, h, '#6d6662', { p: [x, 5.6 + h / 2, 7], seg: 10 }); b.cyl(.8, .8, .3, INK, { p: [x, 5.8 + h, 7], seg: 10 }); }
    a.put(sign('EATS', 9, 3.2, '#15110e', '#ffd23a'), 0, 7.4, 13); a.put(sign('EATS', 9, 3.2, '#15110e', '#ffd23a'), 0, 7.4, -1, Math.PI);
    }
    // Parked cars.
    const cc = ['#5e7a72', '#8a4030', '#a3854a', '#4a5866', '#6e3a30', '#6b7048'];
    [[-62, 28, .5], [-56, 30, .45], [58, -8, -.4], [64, -11, -.45], [-34, -34, .2], [36, -44, -.2], [44, 46, 2.7], [-28, 56, .1], [-78, -28, .9], [80, 34, -1], [12, 48, 1.7]].filter(([, z]) => !ball || Math.abs(z) > 48).forEach(([x, z, r], i) => a.car(x, z, r, cc[i % 6]));
    // Fence, light strings and stands.
    for (const s of [1, -1]) { b.box(209, 1.5, .6, '#8d8172', { p: [0, .9, s * 76.6] }); b.box(209, .4, .8, '#8a3a28', { p: [0, 1.75, s * 76.6] }); b.box(.6, 1.5, 154, '#8d8172', { p: [s * 104.6, .9, 0] }); b.box(.8, .4, 154, '#8a3a28', { p: [s * 104.6, 1.75, 0] }); }
    const poles = []; for (let x = -96; x <= 96; x += 32) poles.push([x, 74.4], [x, -74.4]); for (let z = -48; z <= 48; z += 32) poles.push([102.4, z], [-102.4, z]);
    for (const [x, z] of poles) { b.cyl(.28, .34, 9, INK, { p: [x, 4.5, z], seg: 8 }); b.ball(.5, '#fff6c0', { p: [x, 9.2, z], glow: 1, seg: 8 }); a.circle(x, z, .4, 9); }
    const bulbs = (x1, z1, x2, z2) => { for (let i = 1; i < 14; i++) { const u = i / 14; b.ball(.2, '#ffcf7a', { p: [x1 + (x2 - x1) * u, 8.9 - Math.sin(u * Math.PI) * 2.2, z1 + (z2 - z1) * u], glow: (i * 7 + Math.round(x1)) % 3 ? 1 : -.1, seg: 6, seg2: 4 }); } };
    for (let x = -96; x < 96; x += 32) { bulbs(x, 74.4, x + 32, 74.4); bulbs(x, -74.4, x + 32, -74.4); }
    a.crowd([...a.stands(0, 82, 150, Math.PI), ...a.stands(111, 0, 100, -Math.PI / 2), ...a.stands(-111, 0, 100, Math.PI / 2)]);
    // The screen: shows the running score.
    b.box(82, 38, 1.6, '#fff1d6', { p: [0, 25, -98] }); for (let x = -36; x <= 36; x += 12) { b.box(1, 26, 1, INK, { p: [x, 12, -101], r: [.12, 0, 0] }); }
    a.screen = a.put(sign('BOOMSADDLE', 76, 32, '#15110e', '#ffd23a', { k: 13 }), 0, 25, -97);
    // Skyline of buttes and a water tower.
    for (let i = 0; i < 26; i++) { const t = i / 26 * BS.TAU + a.r(-.1, .1), R = a.r(260, 360), h = a.r(18, 62); b.cyl(a.r(14, 34), a.r(30, 52), h, i % 2 ? '#7a4a38' : '#5f3d34', { p: [Math.cos(t) * R, h / 2 - 1, Math.sin(t) * R], seg: 7, flat: 1, one: 1 }); }
    b.cyl(9, 9, 9, '#7d6a58', { p: [-132, 26, -78], seg: 14 }); b.add(new T.ConeGeometry(10, 5, 14), '#7a3a2a', { p: [-132, 33, -78] }); for (const [x, z] of [[-6, -6], [6, -6], [6, 6], [-6, 6]]) b.cyl(.6, .6, 23, INK, { p: [-132 + x, 11, -78 + z] });
    for (let i = 0; i < 44; i++) { const q = i % 2 ? 1 : -1; a.tyres(-98 + i * 4.5 + a.r(-1, 1), q * 76, 1 + a.rnd() * 3 | 0); }
    a.scrap(ball ? 40 : 90, 98);
    a.drumAt = ball ? [[0, 40], [0, -40], [-46, -56], [46, 56]] : [[-24, -20], [26, 26], [-50, 54], [70, 60], [-88, 10], [88, -40], [0, -58], [48, 14]];
    return a.done();
  }

  // ---- 2. Neon Block: four city blocks and a street circuit -------------------
  function neon(mode) {
    const race = mode === 'race', X = 58, Z = 46, W = 11; // street centre lines and half width
    const a = new Arena({
      id: 'neon', name: 'Neon Block', riders: 8, hx: 130.6, hz: 106.6, song: 1, dust: ['#5c5a58', '#787470', '#44423f'], smokes: [[0, .3, 8, .7], [-58, .3, 0, .6], [116, .3, -20, .7], [-116, .3, 40, .6]],
      look: { lit: '#e9dcc0', shade: '#6a6c7c', exp: 1.55, fog: '#2f2d30', fogR: [60, 300], fogAmt: .88, top: '#0b0c10', mid: '#1f1f26', low: '#6e3c22', cloud: '#19191d', sunC: '#d8cfae', sunAt: [-.5, .42, -1], light: [-.45, .7, -.45], ink: '#07060a', dirt: '#3a3632', night: true, sunR: .05 },
    }, 23), { b, g } = a;
    // Streets run along x = -116, 0, 116 and z = -92, 0, 92.
    const SX = [-116, 0, 116], SZ = [-92, 0, 92]; a.hx = 116 + W + 3.6; a.hz = 92 + W + 3.6;
    g.box(700, .1, 700, '#2c2b2c', { p: [0, -.1, 0], id: GID, raw: 1 }); g.box(a.hx * 2, .06, a.hz * 2, '#565351', { p: [0, -.04, 0], id: GID, raw: 1 });
    for (const z of SZ) for (let x = -108; x <= 108; x += 9) if (SX.every(s => Math.abs(x - s) > W + 2)) a.paint(4, .45, '#ffd23a', x, z);
    for (const x of SX) for (let z = -84; z <= 84; z += 9) if (SZ.every(s => Math.abs(z - s) > W + 2)) a.paint(.45, 4, '#ffd23a', x, z);
    for (const x of SX) for (const z of SZ) for (const s of [1, -1]) for (let k = -4; k <= 4; k++) { if (Math.abs(x + s * 14.5) < 116) a.paint(3, 1.1, '#d8d0c0', x + s * 14.5, z + k * 2.2); if (Math.abs(z + s * 14.5) < 92) a.paint(1.1, 3, '#d8d0c0', x + k * 2.2, z + s * 14.5); }
    const wall = ['#7d5a4a', '#6a4640', '#5b6068', '#8c5a40', '#56625e', '#6b5a52', '#4f5058', '#8a7350'], lampC = ['#ff4a30', '#ffb040', '#ffd070', '#8fd0a0'];
    let n = 0;
    const lamp = (x, z, c) => { b.cyl(.4, .55, .7, INK, { p: [x, .35, z], seg: 8 }); b.cyl(.17, .2, 7, '#5a5f5c', { p: [x, 3.6, z], seg: 8 }); b.box(1.4, .25, 1.4, INK, { p: [x, 7.1, z] }); b.ball(.75, c, { p: [x, 7.8, z], glow: 1, seg: 10 }); a.circle(x, z, .42, 9, true, undefined, .3); };
    // A row of buildings with shopfronts facing (nx, nz).
    const building = (x, z, w, d, h, col, faces) => {
      b.box(w, h, d, col, { p: [x, h / 2, z] }); b.box(w + .7, .7, d + .7, CREAM, { p: [x, h + .1, z] });
      for (const [nx, nz] of faces) {
        const span = nx ? d : w, off = (nx ? w : d) / 2, at = (u, y, o) => nx ? [x + nx * (off + o), y, z + u] : [x + u, y, z + nz * (off + o)], sz = (l, hh, t) => nx ? [t, hh, l] : [l, hh, t];
        const c = lampC[n % 4], aw = [[CREAM, '#8f3626'], ['#8a8272', '#3f5a54'], ['#a8803a', '#3a3634']][n % 3];
        b.box(...sz(span - 2.4, 2.3, .16), n % 3 ? '#e8b45a' : '#26282c', { p: at(0, 1.75, .08), glow: n % 3 ? .75 : 0 });
        for (let u = -span / 2 + 1.6, i = 0; u < span / 2 - 1; u += 1.5, i++) b.box(...sz(1.5, .16, 1.7), aw[i % 2], { p: at(u, 3.55, .8), r: nx ? [0, 0, -nx * .3] : [nz * .3, 0, 0] });
        b.box(...sz(span - 1, .16, .2), c, { p: at(0, 4.7, .1), glow: 1 });
        for (let y = 6.4; y < h - 1.6; y += 3) for (let u = -span / 2 + 2.2; u < span / 2 - 1.4; u += 2.9) { const on = a.rnd() < .24; b.box(...sz(1.5, 1.7, .1), on ? (a.rnd() < .7 ? '#ffe08a' : '#ff9a5a') : '#17171b', { p: at(u, y, .05), glow: on ? .9 : 0 }); }
        n++;
      }
      if (h > 17 && a.rnd() < .6) { b.cyl(1.7, 1.7, 2.6, '#a8623a', { p: [x, h + 3.4, z], seg: 10 }); b.add(new T.ConeGeometry(2, 1.4, 10), INK, { p: [x, h + 5.4, z] }); for (const s of [1, -1]) b.box(.25, 2, .25, INK, { p: [x + s, h + 1.2, z + s] }); }
    };
    const names = ['HOTEL', 'NOODLES', 'RECORDS', 'BOWL', 'PAWN', 'DINER', 'JUKEBOX', 'LOANS', 'WIGS', 'PIE'];
    for (const cx of [-X, X]) for (const cz of [-Z, Z]) {
      const hw = X - W, hd = Z - W; g.box(hw * 2, .24, hd * 2, '#8a847a', { p: [cx, .1, cz], id: .55 });
      const ix = hw - 4, iz = hd - 4; a.box(cx, cz, ix, iz, 0, 40);
      for (const sx of [1, -1]) for (const sz of [1, -1]) { // four corners, two mid-block
        const w = ix * .68, d = iz * .92, h = a.r(13, 25); building(cx + sx * (ix - w / 2), cz + sz * (iz - d / 2), w - .3, d - .3, h, wall[(n * 3 + 1) % 8], [[sx, 0], [0, sz]]);
        const px = cx + sx * (hw - 1.3), pz = cz + sz * (hd - 1.3); lamp(px, pz, lampC[n % 4]);
        const s = sign(names[n % 10].split('').join('\n'), 2.2, 9, '#15110e', lampC[(n + 1) % 4], { k: 40, plain: 0 }); a.put(s, cx + sx * (ix + 1.2), 12, cz + sz * (iz - 3), 0);
      }
      for (const sx of [1, -1]) building(cx, cz + sx * (iz - 7), ix * .62, 13.4, a.r(9, 13), wall[(n + 5) % 8], [[0, sx]]);
      for (const s of [1, -1]) { lamp(cx, cz + s * (hd - 1.3), lampC[(n + 2) % 4]); lamp(cx + s * (hw - 1.3), cz, lampC[(n + 3) % 4]); }
    }
    // The far side of the outer streets.
    const ex = a.hx, ez = a.hz;
    for (let x = -ex + 9; x < ex; x += 21) for (const s of [1, -1]) building(x, s * (ez + 7), 20.4, 14, a.r(12, 34), wall[(n * 5) % 8], [[0, -s]]);
    for (let z = -ez + 10; z < ez; z += 21) for (const s of [1, -1]) building(s * (ex + 7), z, 14, 20.4, a.r(12, 34), wall[(n * 3) % 8], [[-s, 0]]);
    for (let i = 0; i < 44; i++) { const t = i / 44 * BS.TAU, h = a.r(35, 95), R = a.r(200, 270); b.box(a.r(16, 28), h, a.r(16, 28), i % 2 ? '#3a3638' : '#2c2a2e', { p: [Math.cos(t) * R, h / 2, Math.sin(t) * R] }); }
    for (const s of [1, -1]) { g.box(ex * 2, .24, 3.6, '#8a847a', { p: [0, .1, s * (ez - 1.8)], id: .55 }); g.box(3.6, .24, ez * 2, '#8a847a', { p: [s * (ex - 1.8), .1, 0], id: .55 }); }
    const fans = []; for (let x = -ex + 6; x < ex - 5; x += 1.5) for (const s of [1, -1]) if (a.rnd() < .5) fans.push([x, .22, s * (ez - a.r(.5, 1.5)), s > 0 ? Math.PI : 0]);
    a.crowd(fans);
    [[-80, -83.5, 1.57, '#a3854a'], [30, 8.2, 1.57, '#7a3a30'], [-34, 83.5, -1.57, '#5e7a72'], [107.5, 36, 0, '#8a4030'], [-107.5, -30, 0, '#4a5866'], [70, -100, 1.57, '#6b7048']].forEach(c => a.car(...c));
    // Nodes for finding a way round the blocks.
    a.nodes = []; for (const z of SZ) for (const x of SX) a.nodes.push({ x, z });
    // Circuit: an S through the middle, with both kinds of corner.
    a.corners = [[116, 92], [116, 0], [0, 0], [0, -92], [-116, -92], [-116, 92]].map(([x, z]) => ({ x, z })); a.startAt = { x: -36, z: 92 };
    a.path = []; const cs = a.corners; for (let i = 0; i < cs.length; i++) { const p = cs[(i + 5) % 6], q = cs[i], r = cs[(i + 1) % 6], u = (A, B) => { const d = BS.dist2(A, B); return [(B.x - A.x) / d, (B.z - A.z) / d]; }, [ax, az] = u(p, q), [bx, bz] = u(q, r); a.path.push({ x: q.x - ax * 19, z: q.z - az * 19, k: i }, { x: q.x + bx * 19, z: q.z + bz * 19, k: i }); }
    if (race) {
      const gate = (x, z, along) => { for (let i = 0; i < 5; i++) { const o = (i - 2) * 5.6, px = along ? x + o : x, pz = along ? z : z + o; b.box(along ? 5 : .5, .5, along ? .5 : 5, i % 2 ? '#ff7a2f' : CREAM, { p: [px, 1.5, pz] }); b.box(along ? 5 : .5, .5, along ? .5 : 5, i % 2 ? CREAM : '#ff7a2f', { p: [px, .8, pz] }); b.ball(.28, '#ffb02e', { p: [px, 2.1, pz], glow: 1, seg: 6 }); } a.box(x, z, along ? 14.6 : .5, along ? .5 : 14.6, 0, 20); };
      gate(116, -16, true); gate(16, -92, false); gate(-16, 0, false); gate(0, 16, true); // shut the streets that are not on the circuit
      const arrow = (x, z, ry, right) => { const s = sign('', 12, 3.4, '#ffd23a', '#15110e', { k: 40 }), c = s.ctx, f = right ? 1 : -1; for (let i = -1; i < 2; i++) { const x0 = 240 + i * 120; c.beginPath(); for (const [u, v] of [[-34, -44], [4, -44], [40, 0], [4, 44], [-34, 44], [2, 0]]) c.lineTo(x0 + u * f, 68 + v); c.fill(); } s.tex.needsUpdate = true; a.put(s, x, 3.4, z, ry); };
      arrow(ex - .4, 92, -Math.PI / 2, false); arrow(116, -15.4, 0, false); arrow(-15.4, 0, Math.PI / 2, true); arrow(0, -ez + .4, 0, false); arrow(-ex + .4, -92, Math.PI / 2, false); arrow(-116, ez - .4, Math.PI, false);
      for (let i = 0; i < 12; i++) for (let k = 0; k < 2; k++) a.paint(1.6, 1.83, (i + k) % 2 ? '#fff' : '#1c1a19', -36 + k * 1.6, 92 - 10 + i * 1.83, 0, .04);
      for (const s of [1, -1]) { b.cyl(.5, .6, 9, '#8f3626', { p: [-36, 4.5, 92 + s * 13.2] }); a.circle(-36, 92 + s * 13.2, .6, 9); } a.put(sign('START  /  FINISH', 27, 3, '#15110e', '#ffe14d', { k: 36 }), -36, 8.4, 92, -Math.PI / 2);
    }
    a.scrap(110, 126);
    a.drumAt = race ? [] : [[0, 46], [58, 0], [-58, 0], [0, -46], [116, 60], [-116, -60]];
    return a.done();
  }

  // ---- 3. Buzzard Basin: rolling ground and a very full field ------------------
  function basin() {
    const a = new Arena({
      id: 'basin', name: 'Buzzard Basin', riders: 24, round: 132, hx: 132, hz: 132, song: 2, dust: ['#9c855f', '#ae9670', '#83704f'], smokes: [[-150, 14, -60, 3.6], [120, 16, 110, 3.2]],
      look: { lit: '#fff0cf', shade: '#7d7270', exp: 1.18, fog: '#c4ab80', fogR: [95, 380], g1: '#80613f', g2: '#c0a272', top: '#5d6c6c', mid: '#97957f', low: '#d9c596', cloud: '#cdbf9f', sunC: '#fff3cc', sunAt: [.6, .55, .5], light: [.6, .62, .42], ink: '#1a110d', dirt: '#a08258', dirtAmt: 0, sunR: .06 },
    }, 37), { b } = a;
    const lumps = [[-46, -38, 25, 5.6], [44, -52, 28, 4.8], [58, 40, 30, 6], [-30, 58, 27, 5], [-86, 14, 22, 4.2], [4, 4, 34, 3.4], [96, -14, 20, 3.8], [-12, -96, 24, 4.4], [22, 98, 20, 3.6], [-84, -70, 20, 3.4]];
    a.ground = (x, z) => { let h = Math.sin(x * .045 + 1) * Math.cos(z * .05) * .7; for (const [lx, lz, r, k] of lumps) { const d = ((x - lx) ** 2 + (z - lz) ** 2) / (r * r); if (d < 5) h += k * Math.exp(-d * 1.4); } const e = Math.hypot(x, z) - 122; return h + (e > 0 ? e * e * .035 : 0); };
    const geo = new T.PlaneGeometry(330, 330, 150, 150).rotateX(-Math.PI / 2), pos = geo.attributes.position, nor = geo.attributes.normal, nv = new T.Vector3();
    for (let i = 0; i < pos.count; i++) { const x = pos.getX(i), z = pos.getZ(i), y = Math.min(a.ground(x, z), 34); pos.setY(i, y); nv.set(a.ground(x - .5, z) - a.ground(x + .5, z), 1, a.ground(x, z - .5) - a.ground(x, z + .5)).normalize(); nor.setXYZ(i, nv.x, nv.y, nv.z); }
    a.group.add(new Builder().add(geo, '#fff', { id: GID }).mesh(mats.terrain, false, true));
    a.g.box(1200, .1, 1200, '#957450', { p: [0, -4, 0], id: GID, raw: 1 });
    const rockC = ['#9a5f42', '#a8744e', '#7f4f3c'], at = (x, z) => a.ground(x, z);
    // Canyon wall.
    for (let i = 0; i < 64; i++) { const t = i / 64 * BS.TAU, w = a.r(10, 13), R = 134.5 + w + a.r(0, 3), h = a.r(16, 34); b.cyl(a.r(7, 10), w, h, rockC[i % 3], { p: [Math.cos(t) * R, h / 2 + 1, Math.sin(t) * R], seg: 7, flat: 1, one: 1, r: [0, a.r(0, 3), 0] }); if (i % 2) b.cyl(a.r(6, 8), a.r(7, 9), 1.6, '#c2a27a', { p: [Math.cos(t) * R, h + 1.4, Math.sin(t) * R], seg: 7, one: 1 }); }
    for (let i = 0; i < 22; i++) { const t = i / 22 * BS.TAU, R = a.r(260, 380), h = a.r(50, 110); b.cyl(a.r(20, 40), a.r(34, 60), h, '#a5805e', { p: [Math.cos(t) * R, h / 2 - 5, Math.sin(t) * R], seg: 8, flat: 1, one: 1 }); }
    // Spires, cacti and oil pumps to swing from.
    const free = r => { for (let i = 0; i < 200; i++) { const t = a.rnd() * BS.TAU, d = Math.sqrt(a.rnd()) * 116, x = Math.cos(t) * d, z = Math.sin(t) * d; if (d > 14 && a.circles.every(c => Math.hypot(c.x - x, c.z - z) > c.r + r + 12)) return [x, z]; } return null; };
    for (let i = 0; i < 13; i++) { const p = free(3); if (!p) break; const [x, z] = p, y = at(x, z), h = a.r(8, 14), r = a.r(1.8, 2.7); b.cyl(r * .55, r, h * .6, rockC[i % 3], { p: [x, y + h * .3 - .5, z], seg: 7, flat: 1, one: 1 }); b.cyl(r * 1.05, r * .5, h * .4, rockC[(i + 1) % 3], { p: [x, y + h * .78 - .5, z], seg: 7, flat: 1, one: 1 }); a.circle(x, z, r * .85, h); }
    for (let i = 0; i < 26; i++) { const p = free(1); if (!p) break; const [x, z] = p, y = at(x, z), h = a.r(4.4, 6.4), gr = i % 2 ? '#5f6b48' : '#6f7550', q = a.r(0, 3), m = new T.Matrix4().makeRotationY(q).setPosition(x, y, z); b.cyl(.55, .62, h, gr, { m, p: [0, h / 2 - .2, 0], seg: 9 }); b.ball(.55, gr, { m, p: [0, h - .2, 0], seg: 9 }); for (const s of [1, -1]) { const ay = h * (.45 + s * .08); b.cyl(.3, .3, 1.2, gr, { m, p: [s * .9, ay, 0], r: [0, 0, Math.PI / 2], seg: 8 }); b.cyl(.3, .32, 1.5, gr, { m, p: [s * 1.45, ay + .7, 0], seg: 8 }); b.ball(.3, gr, { m, p: [s * 1.45, ay + 1.45, 0], seg: 8 }); }  a.circle(x, z, .62, h); }
    // Bones of something enormous: ride through the ribs.
    for (let i = 0; i < 6; i++) { const z = -14 + i * 7.5, x = 78, R = 9 - Math.abs(i - 2.5) * .7; for (const s of [1, -1]) { b.add(new T.TorusGeometry(R, .55 - i * .02, 7, 12, 1.75), '#d8ccb0', { p: [x, at(x, z) - .6, z], r: [0, s > 0 ? 0 : Math.PI, 0], one: 1 }); a.circle(x + s * (R - .1), z, .75, 7); } }
    for (let i = 0; i < 26; i++) { const z = -28 + i * 2, q = Math.abs((z + 14) / 7.5 - 2.5); b.add(new T.IcosahedronGeometry(1.5 - i * .025, 0), '#d8ccb0', { p: [78, at(78, z) + 8.5 - Math.min(q, 4) * .8, z], one: 1, id: .62 }); }
    { const y = at(78, -30) + 2.4; b.ball(3, '#d8ccb0', { p: [78, y, -32], s: [1, .85, 1.5] }); for (const s of [1, -1]) { b.ball(.85, INK, { p: [78 + s * 2, y + .9, -34], seg: 8 }); b.add(new T.ConeGeometry(.6, 3.4, 7), '#d8ccb0', { p: [78 + s * 2.6, y + 3, -30.5], r: [-.5, 0, -s * .6] }); } a.circle(78, -32, 3.4, 5); }
    for (const [x, z] of [[-62, 48], [30, -84], [-20, -60]]) { // windpumps
      const y = at(x, z); for (const [u, v] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) b.cyl(.14, .2, 11.4, INK, { p: [x + u * 1.05, y + 5.5, z + v * 1.05], r: [-v * .08, 0, u * .08], seg: 6 }); for (const q of [3, 6.4]) b.box(2.4, .2, 2.4, STEEL, { p: [x, y + q, z] });
      const w = new Builder(); for (let i = 0; i < 12; i++) w.box(.75, 2.4, .1, i % 2 ? '#8a3f2c' : '#9a9284', { m: new T.Matrix4().makeRotationZ(i / 12 * BS.TAU).multiply(new T.Matrix4().makeTranslation(0, 1.9, 0)), r: [0, .5, 0] }); w.ball(.45, '#ffd23a'); const m = w.mesh(mats.solid); m.position.set(x, y + 11.6, z + 1); a.group.add(m); a.spin.push(m); a.circle(x, z, 1.5, 11, true, undefined, 1.1);
    }
    const fans = []; for (let i = 0; i < 260; i++) { const t = i / 260 * BS.TAU, R = 132.6 + (i % 3) * 1.1; fans.push([Math.cos(t) * R, at(Math.cos(t) * R, Math.sin(t) * R), Math.sin(t) * R, Math.atan2(-Math.cos(t), -Math.sin(t))]); } a.crowd(fans);
    for (let i = 0; i < 90; i++) { const t = a.rnd() * BS.TAU, d = Math.sqrt(a.rnd()) * 126, x = Math.cos(t) * d, z = Math.sin(t) * d; b.add(new T.DodecahedronGeometry(a.r(.15, .45), 0), rockC[i % 3], { p: [x, at(x, z) + .05, z], one: 1 }); }
    for (const c of [[-40, 20, .6, '#6e3a30'], [52, -14, 2.2, '#5e7a72'], [-8, -44, 1.2, '#8a7a5a'], [24, 62, -.7, '#4a5866'], [-70, -40, .2, '#8a4030']]) if (a.clear(c[0], c[1], 5)) a.car(...c); a.scrap(120, 118);
    a.drumAt = [[14, -30], [-60, -8], [40, 16], [-16, 30], [66, -78], [-70, 78], [10, 74], [-104, -24], [104, 30]];
    return a.done();
  }

  BS.Arena = Arena;
  BS.arenas = {
    drivein: { build: driveIn, name: 'Sundown Drive-In', blurb: 'Flat, fast, full of posts. 10 riders.', modes: ['elimination', 'ball'], c: ['#ff7a5c', '#ffc46b'] },
    neon: { build: neon, name: 'Neon Block', blurb: 'A street circuit after dark. 8 riders.', modes: ['race', 'elimination'], c: ['#7b2fd0', '#ff4f9a'] },
    basin: { build: basin, name: 'Buzzard Basin', blurb: 'Rolling ground and a 24-rider free-for-all.', modes: ['elimination'], c: ['#12a5b5', '#ffd06a'] },
  };
})();
