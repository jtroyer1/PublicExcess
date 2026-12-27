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
    circle(x, z, r, top = 9, hook = true, y) { const o = { x, z, r, top: this.ground(x, z) + top, hook }; this.circles.push(o); if (hook) this.hooks.push({ x, z, y: y ?? this.ground(x, z) + 2.2, r }); return o; }
    box(x, z, hx, hz, rot = 0, top = 30) { this.boxes.push({ x, z, hx, hz, c: Math.cos(rot), s: Math.sin(rot), top, rad: Math.hypot(hx, hz) }); }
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
        if (y > o.top || Math.abs(p.x - o.x) > o.rad + rad || Math.abs(p.z - o.z) > o.rad + rad) continue;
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
        if (y > o.top) continue; const ex = o.x - x, ez = o.z - z; if (ex * ex + ez * ez > (t + o.rad + rad) ** 2) continue;
        const [u, v] = Arena.local(o, x, z), du = dx * o.c - dz * o.s, dv = dx * o.s + dz * o.c; let a = 0, b = t;
        for (const [p, d, h] of [[u, du, o.hx + rad], [v, dv, o.hz + rad]]) { if (Math.abs(d) < 1e-6) { if (Math.abs(p) > h) b = -1; } else { let q = (-h - p) / d, w = (h - p) / d; if (q > w) [q, w] = [w, q]; a = Math.max(a, q); b = Math.min(b, w); } }
        if (a <= b) t = Math.min(t, a);
      }
      return Math.max(0, t);
    }
    sees(a, b) { const dx = b.x - a.x, dz = b.z - a.z, d = Math.hypot(dx, dz) || .01; return this.cast(a.x, a.z, dx / d, dz / d, d, 0, this.ground(a.x, a.z) + 1.4, false) > d - .6; }
    clear(x, z, rad) { const p = { x, z }; return !this.resolve(p, rad, this.ground(x, z) + 1); }
    open(rad = 3) { for (let i = 0; i < 80; i++) { const a = Math.random() * BS.TAU, d = Math.sqrt(Math.random()), x = this.round ? Math.cos(a) * d * this.round * .85 : BS.rand(-.88, .88) * this.hx, z = this.round ? Math.sin(a) * d * this.round * .85 : BS.rand(-.88, .88) * this.hz; if (this.clear(x, z, rad)) return { x, z }; } return { x: 0, z: 0 }; }
    paint(w, d, color, x, z, rot = 0, y = .03) { this.g.box(w, .02, d, color, { p: [x, y, z], r: [0, rot, 0], id: GID }); }
    crowd(list) { // instanced spectators
      const b = new Builder().cyl(.3, .36, .8, '#fff', { p: [0, .4, 0], seg: 6, id: .4 }).ball(.27, '#ffd9b8', { p: [0, 1.02, 0], seg: 8, seg2: 6, id: .4 });
      const m = new T.InstancedMesh(b.geo(), mats.crowd, list.length), mx = new T.Matrix4(), q = new T.Quaternion(), u = new T.Vector3(0, 1, 0), c = new T.Color();
      const cols = ['#ff7a2f', '#1fb8a6', '#ffd23a', '#ff5fa2', '#fff1d6', '#7b4ce0', '#f2385a', '#2fd0e8'];
      list.forEach((p, i) => { mx.compose(new T.Vector3(p[0], p[1], p[2]), q.setFromAxisAngle(u, p[3]), new T.Vector3(1, .85 + this.rnd() * .3, 1)); m.setMatrixAt(i, mx); m.setColorAt(i, c.set(cols[this.rnd() * cols.length | 0])); });
      m.frustumCulled = false; this.group.add(m);
    }
    put(mesh, x, y, z, ry = 0) { mesh.position.set(x, y, z); mesh.rotation.y = ry; this.group.add(mesh); return mesh; }
    done() { this.group.add(this.b.mesh(mats.solid), this.g.mesh(mats.ground, false, true)); return this; }
    dispose() { this.group.traverse(o => { if (o.isInstancedMesh) o.dispose(); if (o.geometry) o.geometry.dispose(); if (o.tex) { o.tex.dispose(); o.material.dispose(); } }); }

    // -- shared props
    car(x, z, rot, color, solid = true) {
      const m = new T.Matrix4().makeRotationY(rot).setPosition(x, this.ground(x, z), z), b = this.b, w = [0, 0, Math.PI / 2];
      b.box(2, .62, 4.9, color, { m, p: [0, .72, 0] }); b.box(2.04, .16, 4.96, CREAM, { m, p: [0, .56, 0] });
      b.slab([[-1.35, 0], [-.85, .68], [.75, .68], [1.35, 0]], 1.66, '#9fe3ea', { m, p: [0, 1.03, -.2], r: [0, Math.PI / 2, 0] }); b.box(1.72, .09, 1.7, color, { m, p: [0, 1.73, -.15] });
      for (const s of [1, -1]) {
        b.slab([[-2.6, 0], [-2.75, .52], [-1.2, .1], [-1.0, 0]], .13, color, { m, p: [s * .93, 1.02, 0], r: [0, -Math.PI / 2, 0] });
        b.ball(.15, '#fff3b0', { m, p: [s * .68, .8, 2.45], glow: .8, seg: 8 }); b.ball(.12, '#ff3b30', { m, p: [s * .8, .85, -2.45], glow: .8, seg: 8 });
        for (const q of [1.5, -1.5]) { b.cyl(.4, .4, .28, INK, { m, p: [s * .9, .4, q], r: w, seg: 12 }); b.cyl(.2, .2, .3, CREAM, { m, p: [s * .9, .4, q], r: w, seg: 10 }); }
      }
      if (solid) this.box(x, z, 1.05, 2.5, rot, this.ground(x, z) + 1.9);
    }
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
    const { b, g } = a, L = '#fff1d6', X = 96, W = BS.BALL.MOUTH; a.goals = [{ x: -X, side: -1, team: 0 }, { x: X, side: 1, team: 1 }];
    a.paint(.7, 148, L, 0, 0); a.g.add(new T.RingGeometry(16, 16.8, 48), L, { p: [0, .035, 0], r: [-Math.PI / 2, 0, 0], id: GID }); a.g.add(new T.CircleGeometry(1.4, 20), L, { p: [0, .035, 0], r: [-Math.PI / 2, 0, 0], id: GID });
    for (const { x, side: s, team } of a.goals) {
      const { c, d, name, text } = BS.TEAMS[team], deep = 8, H = BS.BALL.BAR + .6;
      g.box(deep, .02, W * 2, c, { p: [x + s * deep / 2, .03, 0], id: GID }); a.paint(.8, W * 2, L, x, 0, 0, .045); a.paint(.6, 60, L, x - s * 20, 0); for (const z of [-30, 30]) a.paint(20, .6, L, x - s * 10, z);
      for (const z of [-W - .9, W + .9]) { b.cyl(.85, .95, H, c, { p: [x, H / 2, z], seg: 12 }); for (const y of [2.4, 5, 7.6]) b.cyl(.98, .98, .7, L, { p: [x, y, z], seg: 12 }); b.ball(1.15, d, { p: [x, H + .7, z] }); a.circle(x, z, .95, H); }
      b.cyl(.6, .6, W * 2 + 1.8, c, { p: [x, H, 0], r: [Math.PI / 2, 0, 0], seg: 10 });
      for (const z of [-W - .9, W + .9]) { a.box(x + s * (deep / 2 + .4), z, deep / 2, .3, 0, H); for (let y = 1; y < H; y += 1.6) b.box(deep, .1, .1, L, { p: [x + s * deep / 2, y, z], id: .7, glow: .5 }); for (let q = 1; q < deep; q += 1.6) b.box(.1, H, .1, L, { p: [x + s * q, H / 2, z], id: .7, glow: .5 }); }
      for (let y = 1; y < H; y += 1.6) b.box(.1, .1, W * 2 + 1.8, L, { p: [x + s * deep, y, 0], id: .7, glow: .5 }); for (let z = -W; z <= W; z += 1.6) b.box(.1, H, .1, L, { p: [x + s * deep, H / 2, z], id: .7, glow: .5 });
      a.put(sign(name.toUpperCase(), 13, 3.6, '#2b1036', text, { k: 40 }), x - s * .3, H + 2.6, 0, -s * Math.PI / 2);
    }
  }

  // ---- 1. Sundown Drive-In: flat, open, full of posts -------------------------
  function driveIn(mode) {
    const ball = mode === 'ball';
    const a = new Arena({
      id: 'drivein', name: 'Sundown Drive-In', riders: 10, hx: 104, hz: 76, song: 0, dust: ['#f7b58a', '#ffd3a6', '#e98f73'],
      look: { lit: '#fff4e0', shade: '#a06aa8', fog: '#ff9d73', fogR: [130, 460], g1: '#fff', top: '#8a2f8f', mid: '#ff5d6c', low: '#ffc46b', cloud: '#ffd9a8', sunC: '#fff0a8', sunAt: [.35, .16, -1], light: [.55, .62, -.55], ink: '#2b1036', sunR: .17 },
    }, 11), { b, g } = a;
    g.box(900, .1, 900, '#e8876a', { p: [0, -.06, 0], id: GID }); g.box(208, .06, 152, '#f2a57e', { p: [0, -.02, 0], id: GID });
    // Parking arcs, painted.
    for (let r = 0; r < 4; r++) for (let i = -9; i <= 9; i++) { const R = 60 + r * 26, t = i * 1.9 * 6 / R * 1.35, x = Math.sin(t) * R, z = -118 + Math.cos(t) * R; if (Math.abs(x) < 98 && z < 72 && z > -70 && !(ball && Math.abs(z) < 40)) a.paint(.35, 6, '#ffe0b8', x, z, t); }
    for (let i = 0; i < 26; i++) a.g.add(new T.CircleGeometry(a.r(1.5, 5), 12), '#e39070', { p: [a.r(-98, 98), .015, a.r(-70, 70)], r: [-Math.PI / 2, 0, 0], id: GID });
    // Speaker posts: the main cable points.
    for (const [R, n, step] of [[58, 5, .44], [86, 6, .34], [114, 7, .26], [142, 7, .215], [168, 7, .185]]) for (let i = 0; i < n; i++) {
      const t = (i - (n - 1) / 2) * step, x = Math.sin(t) * R, z = -112 + Math.cos(t) * R * .98; if (Math.abs(x) > 92 || z > 68 || (ball ? Math.abs(z) < 15 || Math.hypot(x, z) < 24 : Math.hypot(x, z - 6) < 21)) continue;
      b.cyl(.55, .7, .5, INK, { p: [x, .25, z] }); b.cyl(.2, .2, 5.4, '#1fb8a6', { p: [x, 2.9, z], seg: 8 }); b.box(1.7, .16, .2, INK, { p: [x, 2.35, z] });
      for (const s of [1, -1]) { b.box(.55, .85, .5, '#ffd23a', { p: [x + s * .8, 2.1, z] }); b.cyl(.17, .17, .08, INK, { p: [x + s * .8, 2.15, z + .27], r: [Math.PI / 2, 0, 0] }); }
      b.add(new T.SphereGeometry(.75, 12, 6, 0, BS.TAU, 0, 1.6), '#ff5a4a', { p: [x, 5.5, z] }); b.ball(.32, '#fff6c0', { p: [x, 5.45, z], glow: 1, seg: 8 });
      a.circle(x, z, .5, 6);
    }
    if (ball) pitch(a); else {
    // Snack bar in the middle.
    b.box(24, 5, 13, '#fff1d6', { p: [0, 2.5, 6] }); b.box(25.4, .7, 14.4, '#ff5a4a', { p: [0, 5.3, 6] }); b.box(24.2, 1.1, 13.2, '#1fb8a6', { p: [0, .55, 6] });
    for (let i = 0; i < 12; i++) for (const s of [1, -1]) b.box(2, .18, 2.6, i % 2 ? CREAM : '#ff5fa2', { p: [-11 + i * 2, 4.1, 6 + s * 7.5], r: [s * .42, 0, 0] });
    for (const s of [1, -1]) { b.box(17, 1.8, .2, '#ffe9a3', { p: [0, 2.7, 6 + s * 6.55], glow: .8 }); b.box(.2, 1.8, 8, '#ffe9a3', { p: [s * 12.05, 2.7, 6], glow: .8 }); }
    a.box(0, 6, 12.6, 7.1, 0, 5.6);
    b.cyl(2.6, 1.9, 6.4, '#ff3d5a', { p: [-7, 8.8, 6], seg: 14 }); b.cyl(2.63, 2.2, 2, CREAM, { p: [-7, 9.4, 6], seg: 14 }); b.cyl(2.8, 2.8, .35, CREAM, { p: [-7, 12.1, 6], seg: 14 }); b.cyl(.2, .2, 4.4, '#1fb8a6', { p: [-6.2, 14, 6], r: [0, 0, -.22] });
    for (let i = 0; i < 6; i++) b.box(.86, 5.6, 5, i % 2 ? CREAM : '#ff3d5a', { p: [4.9 + i * .86, 8.4, 6] });
    for (let i = 0; i < 34; i++) b.add(new T.IcosahedronGeometry(a.r(.6, 1), 0), i % 4 ? '#fff6d8' : '#ffe08a', { p: [a.r(4.8, 9.4), a.r(11, 12.6), a.r(3.8, 8.2)], one: 1 });
    a.put(sign('EATS', 9, 3.2, '#2b1036', '#ffd23a'), 0, 7.4, 13); a.put(sign('EATS', 9, 3.2, '#2b1036', '#ffd23a'), 0, 7.4, -1, Math.PI);
    }
    // Parked cars.
    const cc = ['#1fb8a6', '#ff5fa2', '#ffd23a', '#5a7be0', '#f2385a', '#8bc34a'];
    [[-62, 28, .5], [-56, 30, .45], [58, -8, -.4], [64, -11, -.45], [-34, -34, .2], [36, -44, -.2], [44, 46, 2.7], [-28, 56, .1], [-78, -28, .9], [80, 34, -1], [12, 48, 1.7]].filter(([, z]) => !ball || Math.abs(z) > 48).forEach(([x, z, r], i) => a.car(x, z, r, cc[i % 6]));
    // Fence, light strings and stands.
    for (const s of [1, -1]) { b.box(209, 1.5, .6, '#fff1d6', { p: [0, .9, s * 76.6] }); b.box(209, .4, .8, '#ff5a4a', { p: [0, 1.75, s * 76.6] }); b.box(.6, 1.5, 154, '#fff1d6', { p: [s * 104.6, .9, 0] }); b.box(.8, .4, 154, '#ff5a4a', { p: [s * 104.6, 1.75, 0] }); }
    const poles = []; for (let x = -96; x <= 96; x += 32) poles.push([x, 74.4], [x, -74.4]); for (let z = -48; z <= 48; z += 32) poles.push([102.4, z], [-102.4, z]);
    for (const [x, z] of poles) { b.cyl(.28, .34, 9, INK, { p: [x, 4.5, z], seg: 8 }); b.ball(.5, '#fff6c0', { p: [x, 9.2, z], glow: 1, seg: 8 }); a.circle(x, z, .4, 9); }
    const bulbs = (x1, z1, x2, z2) => { for (let i = 1; i < 14; i++) { const u = i / 14; b.ball(.2, ['#ffd23a', '#ff5fa2', '#7af0e0'][i % 3], { p: [x1 + (x2 - x1) * u, 8.9 - Math.sin(u * Math.PI) * 2.2, z1 + (z2 - z1) * u], glow: 1, seg: 6, seg2: 4 }); } };
    for (let x = -96; x < 96; x += 32) { bulbs(x, 74.4, x + 32, 74.4); bulbs(x, -74.4, x + 32, -74.4); }
    a.crowd([...a.stands(0, 82, 150, Math.PI), ...a.stands(111, 0, 100, -Math.PI / 2), ...a.stands(-111, 0, 100, Math.PI / 2)]);
    // The screen: shows the running score.
    b.box(82, 38, 1.6, '#fff1d6', { p: [0, 25, -98] }); for (let x = -36; x <= 36; x += 12) { b.box(1, 26, 1, INK, { p: [x, 12, -101], r: [.12, 0, 0] }); }
    a.screen = a.put(sign('BOOMSADDLE', 76, 32, '#241033', '#ffd23a', { k: 13 }), 0, 25, -97);
    // Skyline of buttes and a water tower.
    for (let i = 0; i < 26; i++) { const t = i / 26 * BS.TAU + a.r(-.1, .1), R = a.r(260, 360), h = a.r(18, 62); b.cyl(a.r(14, 34), a.r(30, 52), h, i % 2 ? '#c4516a' : '#a53f72', { p: [Math.cos(t) * R, h / 2 - 1, Math.sin(t) * R], seg: 7, flat: 1, one: 1 }); }
    b.cyl(9, 9, 9, '#1fb8a6', { p: [-132, 26, -78], seg: 14 }); b.add(new T.ConeGeometry(10, 5, 14), '#ff5a4a', { p: [-132, 33, -78] }); for (const [x, z] of [[-6, -6], [6, -6], [6, 6], [-6, 6]]) b.cyl(.6, .6, 23, INK, { p: [-132 + x, 11, -78 + z] });
    a.drumAt = ball ? [[0, 40], [0, -40], [-46, -56], [46, 56]] : [[-24, -20], [26, 26], [-50, 54], [70, 60], [-88, 10], [88, -40], [0, -58], [48, 14]];
    return a.done();
  }

  // ---- 2. Neon Block: four city blocks and a street circuit -------------------
  function neon(mode) {
    const race = mode === 'race', X = 58, Z = 46, W = 11; // street centre lines and half width
    const a = new Arena({
      id: 'neon', name: 'Neon Block', riders: 8, hx: 130.6, hz: 106.6, song: 1, dust: ['#8a7cc9', '#c2b6ff', '#5f55a8'],
      look: { lit: '#f4ecff', shade: '#5a4fa8', fog: '#3d2a8c', fogR: [70, 330], fogAmt: .85, top: '#120a3a', mid: '#4a1f8f', low: '#ff4f9a', cloud: '#35207a', sunC: '#ffe9c4', sunAt: [-.5, .42, -1], light: [-.45, .8, -.4], ink: '#0d0526', night: true, rays: .35, sunR: .11 },
    }, 23), { b, g } = a;
    // Streets run along x = -116, 0, 116 and z = -92, 0, 92.
    const SX = [-116, 0, 116], SZ = [-92, 0, 92]; a.hx = 116 + W + 3.6; a.hz = 92 + W + 3.6;
    g.box(700, .1, 700, '#3b3270', { p: [0, -.1, 0], id: GID }); g.box(a.hx * 2, .06, a.hz * 2, '#544a92', { p: [0, -.04, 0], id: GID });
    for (const z of SZ) for (let x = -108; x <= 108; x += 9) if (SX.every(s => Math.abs(x - s) > W + 2)) a.paint(4, .45, '#ffd23a', x, z);
    for (const x of SX) for (let z = -84; z <= 84; z += 9) if (SZ.every(s => Math.abs(z - s) > W + 2)) a.paint(.45, 4, '#ffd23a', x, z);
    for (const x of SX) for (const z of SZ) for (const s of [1, -1]) for (let k = -4; k <= 4; k++) { if (Math.abs(x + s * 14.5) < 116) a.paint(3, 1.1, '#cfc6ff', x + s * 14.5, z + k * 2.2); if (Math.abs(z + s * 14.5) < 92) a.paint(1.1, 3, '#cfc6ff', x + k * 2.2, z + s * 14.5); }
    const wall = ['#7a4fd0', '#c23f8f', '#3f6fd8', '#e0603f', '#2a9aa0', '#8f3fb0', '#5560c8', '#d08a2f'], lampC = ['#ff5fa2', '#4ff0ff', '#ffe14d', '#8cff9e'];
    let n = 0;
    const lamp = (x, z, c) => { b.cyl(.4, .55, .7, INK, { p: [x, .35, z], seg: 8 }); b.cyl(.17, .2, 7, '#4ad6c8', { p: [x, 3.6, z], seg: 8 }); b.box(1.4, .25, 1.4, INK, { p: [x, 7.1, z] }); b.ball(.75, c, { p: [x, 7.8, z], glow: 1, seg: 10 }); a.circle(x, z, .42, 9); };
    // A row of buildings with shopfronts facing (nx, nz).
    const building = (x, z, w, d, h, col, faces) => {
      b.box(w, h, d, col, { p: [x, h / 2, z] }); b.box(w + .7, .7, d + .7, CREAM, { p: [x, h + .1, z] });
      for (const [nx, nz] of faces) {
        const span = nx ? d : w, off = (nx ? w : d) / 2, at = (u, y, o) => nx ? [x + nx * (off + o), y, z + u] : [x + u, y, z + nz * (off + o)], sz = (l, hh, t) => nx ? [t, hh, l] : [l, hh, t];
        const c = lampC[n % 4], aw = [[CREAM, '#ff5a4a'], [CREAM, '#1fb8a6'], ['#ffe14d', '#7b4ce0']][n % 3];
        b.box(...sz(span - 2.4, 2.3, .16), n % 3 ? '#ffe9a3' : '#8ff0ff', { p: at(0, 1.75, .08), glow: .85 });
        for (let u = -span / 2 + 1.6, i = 0; u < span / 2 - 1; u += 1.5, i++) b.box(...sz(1.5, .16, 1.7), aw[i % 2], { p: at(u, 3.55, .8), r: nx ? [0, 0, -nx * .3] : [nz * .3, 0, 0] });
        b.box(...sz(span - 1, .16, .2), c, { p: at(0, 4.7, .1), glow: 1 });
        for (let y = 6.4; y < h - 1.6; y += 3) for (let u = -span / 2 + 2.2; u < span / 2 - 1.4; u += 2.9) { const on = a.rnd() < .5; b.box(...sz(1.5, 1.7, .1), on ? (a.rnd() < .7 ? '#ffe08a' : '#ff9ed0') : '#2a2160', { p: at(u, y, .05), glow: on ? .9 : 0 }); }
        n++;
      }
      if (h > 17 && a.rnd() < .6) { b.cyl(1.7, 1.7, 2.6, '#a8623a', { p: [x, h + 3.4, z], seg: 10 }); b.add(new T.ConeGeometry(2, 1.4, 10), INK, { p: [x, h + 5.4, z] }); for (const s of [1, -1]) b.box(.25, 2, .25, INK, { p: [x + s, h + 1.2, z + s] }); }
    };
    const names = ['HOTEL', 'NOODLES', 'RECORDS', 'BOWL', 'PAWN', 'DINER', 'JUKEBOX', 'LOANS', 'WIGS', 'PIE'];
    for (const cx of [-X, X]) for (const cz of [-Z, Z]) {
      const hw = X - W, hd = Z - W; g.box(hw * 2, .24, hd * 2, '#8d83c9', { p: [cx, .1, cz], id: .55 });
      const ix = hw - 4, iz = hd - 4; a.box(cx, cz, ix, iz, 0, 40);
      for (const sx of [1, -1]) for (const sz of [1, -1]) { // four corners, two mid-block
        const w = ix * .68, d = iz * .92, h = a.r(13, 25); building(cx + sx * (ix - w / 2), cz + sz * (iz - d / 2), w - .3, d - .3, h, wall[(n * 3 + 1) % 8], [[sx, 0], [0, sz]]);
        const px = cx + sx * (hw - 1.3), pz = cz + sz * (hd - 1.3); lamp(px, pz, lampC[n % 4]);
        const s = sign(names[n % 10].split('').join('\n'), 2.2, 9, '#1a0a40', lampC[(n + 1) % 4], { k: 40, plain: 0, font: 'Shrikhand, Georgia, serif' }); a.put(s, cx + sx * (ix + 1.2), 12, cz + sz * (iz - 3), 0);
      }
      for (const sx of [1, -1]) building(cx, cz + sx * (iz - 7), ix * .62, 13.4, a.r(9, 13), wall[(n + 5) % 8], [[0, sx]]);
      for (const s of [1, -1]) { lamp(cx, cz + s * (hd - 1.3), lampC[(n + 2) % 4]); lamp(cx + s * (hw - 1.3), cz, lampC[(n + 3) % 4]); }
    }
    // The far side of the outer streets.
    const ex = a.hx, ez = a.hz;
    for (let x = -ex + 9; x < ex; x += 21) for (const s of [1, -1]) building(x, s * (ez + 7), 20.4, 14, a.r(12, 34), wall[(n * 5) % 8], [[0, -s]]);
    for (let z = -ez + 10; z < ez; z += 21) for (const s of [1, -1]) building(s * (ex + 7), z, 14, 20.4, a.r(12, 34), wall[(n * 3) % 8], [[-s, 0]]);
    for (let i = 0; i < 44; i++) { const t = i / 44 * BS.TAU, h = a.r(35, 95), R = a.r(200, 270); b.box(a.r(16, 28), h, a.r(16, 28), i % 2 ? '#35247f' : '#2a1b6b', { p: [Math.cos(t) * R, h / 2, Math.sin(t) * R] }); }
    for (const s of [1, -1]) { g.box(ex * 2, .24, 3.6, '#8d83c9', { p: [0, .1, s * (ez - 1.8)], id: .55 }); g.box(3.6, .24, ez * 2, '#8d83c9', { p: [s * (ex - 1.8), .1, 0], id: .55 }); }
    const fans = []; for (let x = -ex + 6; x < ex - 5; x += 1.5) for (const s of [1, -1]) if (a.rnd() < .5) fans.push([x, .22, s * (ez - a.r(.5, 1.5)), s > 0 ? Math.PI : 0]);
    a.crowd(fans);
    [[-80, -83.5, 1.57, '#ffd23a'], [30, 8.2, 1.57, '#ff5fa2'], [-34, 83.5, -1.57, '#4ad6c8'], [107.5, 36, 0, '#f2385a'], [-107.5, -30, 0, '#5a7be0'], [70, -100, 1.57, '#8bc34a']].forEach(c => a.car(...c));
    // Nodes for finding a way round the blocks.
    a.nodes = []; for (const z of SZ) for (const x of SX) a.nodes.push({ x, z });
    // Circuit: an S through the middle, with both kinds of corner.
    a.corners = [[116, 92], [116, 0], [0, 0], [0, -92], [-116, -92], [-116, 92]].map(([x, z]) => ({ x, z })); a.startAt = { x: -36, z: 92 };
    a.path = []; const cs = a.corners; for (let i = 0; i < cs.length; i++) { const p = cs[(i + 5) % 6], q = cs[i], r = cs[(i + 1) % 6], u = (A, B) => { const d = BS.dist2(A, B); return [(B.x - A.x) / d, (B.z - A.z) / d]; }, [ax, az] = u(p, q), [bx, bz] = u(q, r); a.path.push({ x: q.x - ax * 19, z: q.z - az * 19, k: i }, { x: q.x + bx * 19, z: q.z + bz * 19, k: i }); }
    if (race) {
      const gate = (x, z, along) => { for (let i = 0; i < 5; i++) { const o = (i - 2) * 5.6, px = along ? x + o : x, pz = along ? z : z + o; b.box(along ? 5 : .5, .5, along ? .5 : 5, i % 2 ? '#ff7a2f' : CREAM, { p: [px, 1.5, pz] }); b.box(along ? 5 : .5, .5, along ? .5 : 5, i % 2 ? CREAM : '#ff7a2f', { p: [px, .8, pz] }); b.ball(.28, '#ffb02e', { p: [px, 2.1, pz], glow: 1, seg: 6 }); } a.box(x, z, along ? 14.6 : .5, along ? .5 : 14.6, 0, 20); };
      gate(116, -16, true); gate(16, -92, false); gate(-16, 0, false); gate(0, 16, true); // shut the streets that are not on the circuit
      const arrow = (x, z, ry, right) => { const s = sign('', 12, 3.4, '#ffd23a', '#1a0a40', { k: 40 }), c = s.ctx, f = right ? 1 : -1; for (let i = -1; i < 2; i++) { const x0 = 240 + i * 120; c.beginPath(); for (const [u, v] of [[-34, -44], [4, -44], [40, 0], [4, 44], [-34, 44], [2, 0]]) c.lineTo(x0 + u * f, 68 + v); c.fill(); } s.tex.needsUpdate = true; a.put(s, x, 3.4, z, ry); };
      arrow(ex - .4, 92, -Math.PI / 2, false); arrow(116, -14.8, 0, false); arrow(-14.8, 0, Math.PI / 2, true); arrow(0, -ez + .4, 0, false); arrow(-ex + .4, -92, Math.PI / 2, false); arrow(-116, ez - .4, Math.PI, false);
      for (let i = 0; i < 12; i++) for (let k = 0; k < 2; k++) a.paint(1.6, 1.83, (i + k) % 2 ? '#fff' : '#15102e', -36 + k * 1.6, 92 - 10 + i * 1.83, 0, .04);
      for (const s of [1, -1]) { b.cyl(.5, .6, 9, '#ff5fa2', { p: [-36, 4.5, 92 + s * 13.2] }); a.circle(-36, 92 + s * 13.2, .6, 9); } a.put(sign('START  /  FINISH', 27, 3, '#1a0a40', '#ffe14d', { k: 36 }), -36, 8.4, 92, -Math.PI / 2);
    }
    a.drumAt = race ? [] : [[0, 46], [58, 0], [-58, 0], [0, -46], [116, 60], [-116, -60]];
    return a.done();
  }

  // ---- 3. Buzzard Basin: rolling ground and a very full field ------------------
  function basin() {
    const a = new Arena({
      id: 'basin', name: 'Buzzard Basin', riders: 24, round: 132, hx: 132, hz: 132, song: 2, dust: ['#ffe2a0', '#ffd07a', '#fff0c9'],
      look: { lit: '#fffbe8', shade: '#7f8fc9', fog: '#aeeae0', fogR: [150, 480], g1: '#e9a44f', g2: '#ffe08c', top: '#0fa3b8', mid: '#5fd6d0', low: '#e3f7d8', cloud: '#ffffff', sunC: '#fff7c0', sunAt: [.6, .75, .4], light: [.55, .8, .38], ink: '#3a1a22', rays: .5, sunR: .08 },
    }, 37), { b } = a;
    const lumps = [[-46, -38, 25, 5.6], [44, -52, 28, 4.8], [58, 40, 30, 6], [-30, 58, 27, 5], [-86, 14, 22, 4.2], [4, 4, 34, 3.4], [96, -14, 20, 3.8], [-12, -96, 24, 4.4], [22, 98, 20, 3.6], [-84, -70, 20, 3.4]];
    a.ground = (x, z) => { let h = Math.sin(x * .045 + 1) * Math.cos(z * .05) * .7; for (const [lx, lz, r, k] of lumps) { const d = ((x - lx) ** 2 + (z - lz) ** 2) / (r * r); if (d < 5) h += k * Math.exp(-d * 1.4); } const e = Math.hypot(x, z) - 122; return h + (e > 0 ? e * e * .035 : 0); };
    const geo = new T.PlaneGeometry(330, 330, 150, 150).rotateX(-Math.PI / 2), pos = geo.attributes.position, nor = geo.attributes.normal, nv = new T.Vector3();
    for (let i = 0; i < pos.count; i++) { const x = pos.getX(i), z = pos.getZ(i), y = Math.min(a.ground(x, z), 34); pos.setY(i, y); nv.set(a.ground(x - .5, z) - a.ground(x + .5, z), 1, a.ground(x, z - .5) - a.ground(x, z + .5)).normalize(); nor.setXYZ(i, nv.x, nv.y, nv.z); }
    a.group.add(new Builder().add(geo, '#fff', { id: GID }).mesh(mats.terrain, false, true));
    a.g.box(1200, .1, 1200, '#e9a44f', { p: [0, -4, 0], id: GID });
    const rockC = ['#d9603f', '#e87b4a', '#c24a44'], at = (x, z) => a.ground(x, z);
    // Canyon wall.
    for (let i = 0; i < 64; i++) { const t = i / 64 * BS.TAU, R = 143 + a.r(-2, 5), h = a.r(16, 34); b.cyl(a.r(7, 10), a.r(10, 13), h, rockC[i % 3], { p: [Math.cos(t) * R, h / 2 + 1, Math.sin(t) * R], seg: 7, flat: 1, one: 1, r: [0, a.r(0, 3), 0] }); if (i % 2) b.cyl(a.r(6, 8), a.r(7, 9), 1.6, '#ffc38a', { p: [Math.cos(t) * R, h + 1.4, Math.sin(t) * R], seg: 7, one: 1 }); }
    for (let i = 0; i < 22; i++) { const t = i / 22 * BS.TAU, R = a.r(260, 380), h = a.r(50, 110); b.cyl(a.r(20, 40), a.r(34, 60), h, '#e58a63', { p: [Math.cos(t) * R, h / 2 - 5, Math.sin(t) * R], seg: 8, flat: 1, one: 1 }); }
    // Spires, cacti and oil pumps to swing from.
    const free = r => { for (let i = 0; i < 200; i++) { const t = a.rnd() * BS.TAU, d = Math.sqrt(a.rnd()) * 116, x = Math.cos(t) * d, z = Math.sin(t) * d; if (d > 14 && a.circles.every(c => Math.hypot(c.x - x, c.z - z) > c.r + r + 12)) return [x, z]; } return null; };
    for (let i = 0; i < 13; i++) { const p = free(3); if (!p) break; const [x, z] = p, y = at(x, z), h = a.r(8, 14), r = a.r(1.8, 2.7); b.cyl(r * .55, r, h * .6, rockC[i % 3], { p: [x, y + h * .3 - .5, z], seg: 7, flat: 1, one: 1 }); b.cyl(r * 1.05, r * .5, h * .4, rockC[(i + 1) % 3], { p: [x, y + h * .78 - .5, z], seg: 7, flat: 1, one: 1 }); a.circle(x, z, r * .85, h); }
    for (let i = 0; i < 26; i++) { const p = free(1); if (!p) break; const [x, z] = p, y = at(x, z), h = a.r(4.4, 6.4), gr = i % 2 ? '#2f9e6a' : '#46b46a', q = a.r(0, 3), m = new T.Matrix4().makeRotationY(q).setPosition(x, y, z); b.cyl(.55, .62, h, gr, { m, p: [0, h / 2 - .2, 0], seg: 9 }); b.ball(.55, gr, { m, p: [0, h - .2, 0], seg: 9 }); for (const s of [1, -1]) { const ay = h * (.45 + s * .08); b.cyl(.3, .3, 1.2, gr, { m, p: [s * .9, ay, 0], r: [0, 0, Math.PI / 2], seg: 8 }); b.cyl(.3, .32, 1.5, gr, { m, p: [s * 1.45, ay + .7, 0], seg: 8 }); b.ball(.3, gr, { m, p: [s * 1.45, ay + 1.45, 0], seg: 8 }); } b.ball(.28, '#ff5fa2', { m, p: [0, h + .4, 0], seg: 6 }); a.circle(x, z, .62, h); }
    // Bones of something enormous: ride through the ribs.
    for (let i = 0; i < 6; i++) { const z = -14 + i * 7.5, x = 78, R = 9 - Math.abs(i - 2.5) * .7; for (const s of [1, -1]) { b.add(new T.TorusGeometry(R, .55 - i * .02, 7, 12, 1.75), '#fff6de', { p: [x, at(x, z) - .6, z], r: [0, s > 0 ? 0 : Math.PI, 0], one: 1 }); a.circle(x + s * (R - .1), z, .75, 7); } }
    for (let i = 0; i < 26; i++) { const z = -28 + i * 2, q = Math.abs((z + 14) / 7.5 - 2.5); b.add(new T.IcosahedronGeometry(1.5 - i * .025, 0), '#fff6de', { p: [78, at(78, z) + 8.5 - Math.min(q, 4) * .8, z], one: 1, id: .62 }); }
    { const y = at(78, -30) + 2.4; b.ball(3, '#fff6de', { p: [78, y, -32], s: [1, .85, 1.5] }); for (const s of [1, -1]) { b.ball(.85, INK, { p: [78 + s * 2, y + .9, -34], seg: 8 }); b.add(new T.ConeGeometry(.6, 3.4, 7), '#fff6de', { p: [78 + s * 2.6, y + 3, -30.5], r: [-.5, 0, -s * .6] }); } a.circle(78, -32, 3.4, 5); }
    for (const [x, z] of [[-62, 48], [30, -84], [-20, -60]]) { // windpumps
      const y = at(x, z); for (const [u, v] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) b.cyl(.14, .2, 11.4, INK, { p: [x + u * 1.05, y + 5.5, z + v * 1.05], r: [-v * .08, 0, u * .08], seg: 6 }); for (const q of [3, 6.4]) b.box(2.4, .2, 2.4, STEEL, { p: [x, y + q, z] });
      const w = new Builder(); for (let i = 0; i < 12; i++) w.box(.75, 2.4, .1, i % 2 ? '#ff5a4a' : CREAM, { m: new T.Matrix4().makeRotationZ(i / 12 * BS.TAU).multiply(new T.Matrix4().makeTranslation(0, 1.9, 0)), r: [0, .5, 0] }); w.ball(.45, '#ffd23a'); const m = w.mesh(mats.solid); m.position.set(x, y + 11.6, z + 1); a.group.add(m); a.spin.push(m); a.circle(x, z, 1.5, 11);
    }
    const fans = []; for (let i = 0; i < 260; i++) { const t = i / 260 * BS.TAU, R = 131.6 + (i % 3) * 1.3; fans.push([Math.cos(t) * R, at(Math.cos(t) * R, Math.sin(t) * R), Math.sin(t) * R, Math.atan2(-Math.cos(t), -Math.sin(t))]); } a.crowd(fans);
    for (let i = 0; i < 90; i++) { const t = a.rnd() * BS.TAU, d = Math.sqrt(a.rnd()) * 126, x = Math.cos(t) * d, z = Math.sin(t) * d; b.add(new T.DodecahedronGeometry(a.r(.15, .45), 0), rockC[i % 3], { p: [x, at(x, z) + .05, z], one: 1 }); }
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
