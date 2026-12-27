'use strict';
// Everything you can see is built from primitives here: rockets, riders, signs, effects.
(() => {
  const T = THREE;
  const M = new T.Matrix4(), Q = new T.Quaternion(), E = new T.Euler(), P = new T.Vector3(), S = new T.Vector3(), V = new T.Vector3(), C = new T.Color(), N3 = new T.Matrix3(), D3 = new T.Vector3(), Q2 = new T.Quaternion(), UP3 = new T.Vector3(0, 1, 0);

  // Every colour goes through here on its way to a model: faded by the sun, dirtied by the road.
  const EARTH = new T.Color('#5d4a37'), HSL = {};
  const tone = (hex, out = new T.Color(), glow = 0, fresh = 0) => { out.set(hex).getHSL(HSL); return out.setHSL(HSL.h, HSL.s * (glow ? .85 : fresh ? .8 : .66), Math.min(.8, HSL.l * (glow ? .94 : fresh ? 1.12 : .78))).lerp(EARTH, glow || fresh ? 0 : .14); };
  BS.tone = hex => '#' + tone(hex).getHexString();

  // Merges primitives into one mesh. Each face group gets its own ink id, so its edges are drawn.
  let nextId = 1;
  class Builder {
    constructor(rest) { this.p = []; this.n = []; this.c = []; this.f = []; this.si = []; this.rest = rest; }
    add(geo, color, o = {}) {
      const g = geo.index ? geo.toNonIndexed() : geo;
      if (o.flat) g.computeVertexNormals();
      P.set(...(o.p || [0, 0, 0])); E.set(...(o.r || [0, 0, 0])); Q.setFromEuler(E);
      typeof o.s === 'number' ? S.setScalar(o.s) : S.set(...(o.s || [1, 1, 1]));
      M.compose(P, Q, S); if (o.m) M.premultiply(o.m);
      let bone = 0;
      if (this.rest) { bone = this.rest.index[o.bone] ?? 0; const a = this.rest.at[o.bone]; if (a) M.premultiply(new T.Matrix4().makeTranslation(...a)); }
      N3.getNormalMatrix(M);
      const pos = g.attributes.position, nor = g.attributes.normal, flip = M.determinant() < 0;
      const groups = !o.one && g.groups.length ? g.groups : [{ start: 0, count: pos.count }];
      for (const gr of groups) {
        const id = o.id ?? (.06 + (nextId++ * .61803 % 1) * .82); // above .9 is smoke, which takes no ink
        const col = Array.isArray(color) ? color[gr.materialIndex % color.length] : color;
        o.raw ? C.set(col) : tone(col, C, o.glow > 0, this.fresh);
        for (let k = 0; k < gr.count; k++) {
          let i = gr.start + k; if (flip) i = gr.start + k - k % 3 + (2 - k % 3);
          V.fromBufferAttribute(pos, i).applyMatrix4(M); this.p.push(V.x, V.y, V.z);
          V.fromBufferAttribute(nor, i).applyMatrix3(N3).normalize(); this.n.push(V.x, V.y, V.z);
          this.c.push(C.r, C.g, C.b); this.f.push(id, o.glow || 0); this.si.push(bone, 0, 0, 0);
        }
      }
      return this;
    }
    box(w, h, d, color, o) { return this.add(new T.BoxGeometry(w, h, d), color, o); }
    cyl(r1, r2, h, color, o = {}) { return this.add(new T.CylinderGeometry(r1, r2, h, o.seg || 10), color, o); }
    ball(r, color, o = {}) { return this.add(new T.SphereGeometry(r, o.seg || 12, o.seg2 || 8), color, o); }
    lathe(pts, color, o = {}) { return this.add(new T.LatheGeometry(pts.map(p => new T.Vector2(...p)), o.seg || 14), color, o); }
    slab(pts, depth, color, o) { const s = new T.Shape(pts.map(p => new T.Vector2(...p))); return this.add(new T.ExtrudeGeometry(s, { depth, bevelEnabled: false, curveSegments: 6 }).translate(0, 0, -depth / 2), color, o); }
    geo() {
      const g = new T.BufferGeometry(), a = (k, d, n, A = Float32Array) => g.setAttribute(k, new T.BufferAttribute(new A(d), n));
      a('position', this.p, 3); a('normal', this.n, 3); a('color', this.c, 3); a('fx', this.f, 2);
      if (this.rest) { a('skinIndex', this.si, 4, Uint16Array); const w = new Float32Array(this.si.length); for (let i = 0; i < w.length; i += 4) w[i] = 1; g.setAttribute('skinWeight', new T.BufferAttribute(w, 4)); }
      return g;
    }
    mesh(mat, cast = true, recv = true) { const m = new T.Mesh(this.geo(), mat); m.castShadow = cast; m.receiveShadow = recv; return m; }
  }

  const mats = { solid: BS.toon(), ground: BS.toon({ GROUND: 1 }), terrain: BS.toon({ GROUND: 1, TERRAIN: 1 }), skin: BS.toon({ RIM: 1 }), inst: BS.toon(), crowd: BS.toon({ CROWD: 1 }), metal: BS.toon({ METAL: 1, RIM: 1 }), rocket: BS.toon({ METAL: 1, SOOT: 1, RIM: 1 }), flame: BS.toon({ FLAME: 1 }), smoke: BS.smokeMat, decal: BS.toon({ GROUND: 1, DECAL: 1 }, { polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }) };

  const INK = '#2a1a33', CREAM = '#fff1d6', STEEL = '#aab4c4', LEATHER = '#7a3b22';

  // ---- Rockets -------------------------------------------------------------
  // Nose points down +z, origin at the middle of the tube.
  function rocketGeo(st) {
    const b = new Builder(), z = [Math.PI / 2, 0, 0]; b.fresh = 1; const long = new T.Matrix4().makeScale(.9, .9, 1.14), o = { r: z, m: long, seg: 16 }, IRON = '#5c5a58';
    b.lathe([[.30, -1.95], [.46, -1.5], [.56, -.8], [.58, -.1]], st.a, o); b.lathe([[.58, -.1], [.585, .2]], st.b, o); b.lathe([[.58, .2], [.53, .8], [.44, 1.25]], st.a, o);
    // Weld bands with bolts, and a patch over some old damage.
    for (const [q, R] of [[-1.42, .5], [-.72, .575], [.86, .535]]) { b.lathe([[R, q - .06], [R + .035, q - .05], [R + .035, q + .05], [R, q + .06]], IRON, { ...o, id: .22, one: 1 }); for (let i = 0; i < 9; i++) { const t = (i + .5) / 9 * BS.TAU; b.box(.075, .075, .07, IRON, { m: long, p: [Math.cos(t) * (R + .04), Math.sin(t) * (R + .04), q], r: [0, 0, t], id: .22 }); } }
    b.box(.05, .52, .62, IRON, { p: [.47, .16, -1.0], r: [0, 0, .32], id: .26 }); for (const u of [.24, -.24]) for (const v of [.2, -.2]) b.box(.09, .07, .07, INK, { p: [.49 - v * .3, .16 + v, -1.0 + u], r: [0, 0, .32], id: .26 });
    if (st.nose === 0) { b.lathe([[.44, 1.25], [.30, 1.75], [.17, 2.05]], st.b, o); b.lathe([[.17, 2.05], [.05, 2.5], [0, 2.62]], IRON, o); }
    else if (st.nose === 1) { b.lathe([[.44, 1.25], [.27, 1.7], [.2, 1.86]], st.b, o); b.lathe([[.24, 1.84], [.24, 1.92], [.08, 1.98], [0, 2.95]], IRON, o); for (let i = 0; i < 4; i++) b.add(new T.ConeGeometry(.07, .4, 5), IRON, { m: new T.Matrix4().makeRotationZ(i * Math.PI / 2), p: [.36, 0, 1.75], r: [0, 0, -Math.PI / 2] }); }
    else { b.lathe([[.5, 1.25], [.55, 1.5], [.5, 1.8], [0, 1.86]], IRON, o); for (let i = 0; i < 5; i++) { const t = i / 5 * BS.TAU; b.add(new T.ConeGeometry(.1, .5, 5), STEEL, { p: [Math.cos(t) * .3, Math.sin(t) * .3, 2.3], r: z }); } }
    b.cyl(.34, .25, .42, INK, { p: [0, 0, -2.3], r: z, seg: 12 }); b.cyl(.27, .27, .05, '#ff9a2e', { p: [0, 0, -2.5], r: z, glow: 1, seg: 12 });
    for (const s of [1, -1]) { b.cyl(.085, .085, 2.5, IRON, { p: [s * .4, -.4, -.75], r: z, seg: 7 }); b.cyl(.15, .1, .34, INK, { p: [s * .4, -.4, -2.1], r: z, seg: 8 }); } // side pipes
    b.box(.34, .42, .2, '#5e6b3c', { p: [0, .68, -1.12], r: [-.12, 0, 0] }); b.box(.36, .06, .22, LEATHER, { p: [0, .72, -1.12], r: [-.12, 0, 0] }); // fuel can
    // Fins, swept back.
    const fins = [
      [[-.8, 0], [-1.5, .6], [-2.6, 1.0], [-2.35, .42], [-2.1, 0]],
      [[-.9, 0], [-1.5, .8], [-1.72, .84], [-1.8, .6], [-2.1, .94], [-2.15, 0]],
      [[-1.0, 0], [-1.7, .5], [-2.7, .74], [-2.9, .5], [-2.1, 0]],
    ][st.fin];
    const n = st.fin === 1 ? 4 : 3;
    for (let i = 0; i < n; i++) {
      const roll = i / n * BS.TAU + (n === 4 ? Math.PI / 4 : 0);
      const m = new T.Matrix4().makeRotationZ(roll).multiply(new T.Matrix4().makeTranslation(0, .3, 0)).multiply(new T.Matrix4().makeRotationY(-Math.PI / 2));
      b.slab(fins, .08, st.b, { m });
    }
    // Saddle, bars, and the two cable drums (teal on the left, orange on the right).
    b.add(new T.SphereGeometry(.4, 10, 6), LEATHER, { p: [0, .5, -.35], s: [.85, .42, 1.25] });
    b.box(.5, .3, .12, LEATHER, { p: [0, .74, -.82], r: [-.3, 0, 0] });
    b.cyl(.05, .05, .5, INK, { p: [0, .72, .62], r: [.5, 0, 0] });
    b.cyl(.05, .05, .95, STEEL, { p: [0, .95, .74], r: [0, 0, Math.PI / 2] });
    for (const s of [1, -1]) {
      b.cyl(.075, .075, .24, st.b, { p: [s * .46, .95, .74], r: [0, 0, Math.PI / 2] });
      b.cyl(.24, .24, .2, s > 0 ? '#1fb8a6' : '#ff7a2f', { p: [s * .66, .02, .25], r: [0, 0, Math.PI / 2], seg: 12 });
      b.cyl(.06, .09, .4, INK, { p: [s * .72, .02, .55], r: z });
      b.box(.14, .08, .5, INK, { p: [s * .55, -.16, -.3] });
    }
    b.cyl(.14, .11, .16, INK, { p: [0, .5, 1.12], r: z }); b.cyl(.11, .11, .03, '#ffe3a0', { p: [0, .5, 1.21], r: z, glow: 1 });
    return b.geo();
  }
  function flameGeo() {
    const b = new Builder(), z = [-Math.PI / 2, 0, 0];
    b.add(new T.ConeGeometry(.33, 2.5, 10, 5), '#e8581a', { p: [0, 0, -1.25], r: z, glow: 1, one: 1, raw: 1, id: .97 });
    b.add(new T.ConeGeometry(.2, 1.3, 9), '#ffe2a0', { p: [0, .03, -.66], r: z, glow: 1, one: 1, raw: 1, s: [1.12, 1, 1.12], id: .97 });
    return b.geo();
  }
  const cache = new Map();
  const memo = (k, f) => { if (!cache.has(k)) cache.set(k, f()); return cache.get(k); };
  const paint = st => memo('r' + st.a + st.b + st.nose + st.fin, () => rocketGeo(st));
  function makeRocket(st) {
    const g = new T.Group(), body = new T.Mesh(paint(st), mats.rocket); g.st = st;
    body.castShadow = true; body.receiveShadow = true;
    const flame = new T.Mesh(memo('flame', flameGeo), mats.flame); flame.position.z = -2.4;
    g.add(body, flame); g.body = body; g.flame = flame;
    return g;
  }

  // ---- Riders --------------------------------------------------------------
  const BONES = [['hips', null, [0, .86, 0]], ['torso', 'hips', [0, .04, 0]], ['head', 'torso', [0, .58, 0]],
    ['armL', 'torso', [.3, .47, 0]], ['foreL', 'armL', [0, -.3, 0]], ['armR', 'torso', [-.3, .47, 0]], ['foreR', 'armR', [0, -.3, 0]],
    ['legL', 'hips', [.14, 0, 0]], ['shinL', 'legL', [0, -.42, 0]], ['legR', 'hips', [-.14, 0, 0]], ['shinR', 'legR', [0, -.42, 0]],
    ['tail1', 'torso', [0, .5, -.16]], ['tail2', 'tail1', [0, 0, -.42]]];
  const REST = { index: {}, at: {} };
  BONES.forEach(([n, par, o], i) => { REST.index[n] = i; const a = par ? REST.at[par] : [0, 0, 0]; REST.at[n] = [a[0] + o[0], a[1] + o[1], a[2] + o[2]]; });

  const HATS = {
    aviator(b, s) { const h = { bone: 'head' }; b.add(new T.SphereGeometry(.325, 14, 8, 0, BS.TAU, 0, 1.75), s.hatC, { ...h, p: [0, .28, -.02] }); b.box(.1, .26, .16, s.hatC, { ...h, p: [.29, .1, 0] }); b.box(.1, .26, .16, s.hatC, { ...h, p: [-.29, .1, 0] }); },
    stetson(b, s) { const h = { bone: 'head' }; b.cyl(.6, .6, .06, s.hatC, { ...h, p: [0, .44, 0], s: [1.05, 1, .85], seg: 16 }); b.cyl(.24, .33, .34, s.hatC, { ...h, p: [0, .62, 0], seg: 12 }); b.cyl(.34, .345, .08, s.b, { ...h, p: [0, .5, 0], seg: 12 }); },
    fishbowl(b, s) { const h = { bone: 'head' }; b.add(new T.SphereGeometry(.43, 16, 10, 0, BS.TAU, 0, 1.25), '#bfeef2', { ...h, p: [0, .24, -.06] }); b.cyl(.4, .42, .14, s.hatC, { ...h, p: [0, -.02, 0], seg: 16 }); b.cyl(.02, .02, .34, INK, { ...h, p: [.18, .78, 0] }); b.ball(.07, s.b, { ...h, p: [.18, .98, 0] }); },
    crest(b, s) { const h = { bone: 'head' }; b.add(new T.SphereGeometry(.335, 14, 8, 0, BS.TAU, 0, 1.6), s.hatC, { ...h, p: [0, .28, 0] }); b.slab([[-.42, .3], [-.36, .72], [0, .86], [.3, .62], [.33, .3]], .1, s.b, { ...h, r: [0, -Math.PI / 2, 0] }); },
    quiff(b, s) { const h = { bone: 'head' }; b.add(new T.SphereGeometry(.315, 12, 8, 0, BS.TAU, 0, 1.45), s.hatC, { ...h, p: [0, .29, -.05] }); b.ball(.2, s.hatC, { ...h, p: [0, .56, .16], s: [1.25, .8, 1.1] }); b.ball(.13, s.hatC, { ...h, p: [0, .7, .02] }); },
    bucket(b, s) { const h = { bone: 'head' }; b.add(new T.SphereGeometry(.36, 14, 8, 0, BS.TAU, 0, 1.7), s.hatC, { ...h, p: [0, .27, 0] }); b.box(.12, .02, .74, s.b, { ...h, p: [0, .63, 0] }); b.box(.6, .07, .2, s.b, { ...h, p: [0, .33, .32], r: [.2, 0, 0] }); },
  };
  function riderGeo(s) {
    const b = new Builder(REST); b.fresh = 1; const J = s.a, K = s.b, SK = s.skin;
    b.box(.44, .24, .3, INK, { bone: 'hips', p: [0, 0, 0] });
    b.box(.5, .54, .34, J, { bone: 'torso', p: [0, .3, 0] });
    b.box(.13, .55, .35, K, { bone: 'torso', p: [0, .3, .01] });
    b.box(.52, .09, .36, LEATHER, { bone: 'torso', p: [0, .06, 0] });
    b.box(.13, .11, .05, '#ffd23a', { bone: 'torso', p: [0, .06, .19] });
    b.cyl(.2, .22, .14, K, { bone: 'torso', p: [0, .59, 0] });
    b.ball(.3, SK, { bone: 'head', p: [0, .25, 0] });
    b.box(.63, .13, .5, INK, { bone: 'head', p: [0, .3, .0] });
    for (const x of [.12, -.12]) b.cyl(.115, .115, .1, s.lens, { bone: 'head', p: [x, .3, .27], r: [Math.PI / 2, 0, 0], glow: .12 });
    b.box(.4, .2, .16, K, { bone: 'head', p: [0, .09, .2], r: [.16, 0, 0] }); b.box(.13, .13, .1, K, { bone: 'head', p: [0, -.05, .23], r: [.3, 0, .78] }); // scarf
    for (const x of [1, -1]) { b.box(.26, .12, .34, LEATHER, { bone: x > 0 ? 'armL' : 'armR', p: [x * .04, .1, 0], r: [0, 0, -x * .25] }); b.box(.07, .6, .37, LEATHER, { bone: 'torso', p: [x * .13, .3, 0], r: [0, 0, x * .22] }); }
    HATS[s.hat](b, s);
    for (const [arm, fore] of [['armL', 'foreL'], ['armR', 'foreR']]) {
      b.ball(.15, K, { bone: arm }); b.cyl(.1, .1, .3, J, { bone: arm, p: [0, -.15, 0], seg: 8 });
      b.cyl(.1, .13, .26, J, { bone: fore, p: [0, -.12, 0], seg: 8 }); b.ball(.12, LEATHER, { bone: fore, p: [0, -.32, 0] });
    }
    // The wrist launcher used on foot.
    b.cyl(.09, .09, .34, STEEL, { bone: 'foreR', p: [-.14, -.22, 0], seg: 8 }); b.add(new T.ConeGeometry(.1, .2, 6), '#ff7a2f', { bone: 'foreR', p: [-.14, -.48, 0], r: [Math.PI, 0, 0] });
    for (const [leg, shin] of [['legL', 'shinL'], ['legR', 'shinR']]) {
      b.cyl(.13, .11, .42, s.pants, { bone: leg, p: [0, -.21, 0], seg: 8 }); b.cyl(.11, .12, .3, INK, { bone: shin, p: [0, -.16, 0], seg: 8 }); b.box(.2, .15, .36, INK, { bone: shin, p: [0, -.36, .06] });
    }
    b.box(.2, .05, .44, K, { bone: 'tail1', p: [0, 0, -.2] }); b.box(.24, .05, .44, K, { bone: 'tail2', p: [0, 0, -.2] });
    return b.geo();
  }
  function makeRider(s) {
    const mesh = new T.SkinnedMesh(memo('j' + s.name + (s.kit ?? ''), () => riderGeo(s)), mats.skin), bones = {};
    const list = BONES.map(([n, par, o]) => { const bn = new T.Bone(); bn.position.set(...o); if (par) bones[par].add(bn); bones[n] = bn; return bn; });
    mesh.add(bones.hips); mesh.bind(new T.Skeleton(list)); mesh.castShadow = true; mesh.receiveShadow = true; mesh.frustumCulled = false;
    const g = new T.Group(); g.add(mesh); g.bones = bones; g.mesh = mesh; bones.head.scale.setScalar(.8); g.cur = {}; list.forEach((_, i) => g.cur[BONES[i][0]] = [0, 0, 0]);
    return g;
  }

  // Poses are joint angles; pose() eases the skeleton toward one of them.
  const POSES = {
    ride: (t, a) => ({ hips: [.1, 0, -a.lean * .35], torso: [.42 + a.crouch * .3, a.lean * -.25, -a.lean * .25], head: [-.4 - a.crouch * .2, -a.lean * .45, 0], legL: [-1.12, 0, .62], shinL: [1.35, 0, -.1], legR: [-1.12, 0, -.62], shinR: [1.35, 0, .1],
      armL: a.hookL ? [-1.2, 0, 1.35] : [-1.5, 0, .28], foreL: a.hookL ? [-.1, 0, 0] : [-.22, 0, 0], armR: a.hookR ? [-1.2, 0, -1.35] : [-1.5, 0, -.28], foreR: a.hookR ? [-.1, 0, 0] : [-.22, 0, 0], tail1: [.1 + Math.sin(t * 17) * .22, Math.sin(t * 11) * .3, 0], tail2: [Math.sin(t * 17 - 1.2) * .4, Math.sin(t * 11 - 1) * .4, 0] }),
    run: (t, a) => { const s = Math.sin(t * 13), c = Math.cos(t * 13), m = a.speed; return { hips: [0, s * .12 * m, 0], torso: [.22 * m, -s * .2 * m, 0], head: [-.1, 0, 0], legL: [-s * 1.05 * m, 0, .04], shinL: [(.35 + Math.max(0, -c) * 1.2) * m, 0, 0], legR: [s * 1.05 * m, 0, -.04], shinR: [(.35 + Math.max(0, c) * 1.2) * m, 0, 0],
      armL: [s * .9 * m, 0, .2], foreL: [-1.2 * m - .2, 0, 0], armR: a.aim ? [-1.5, 0, 0] : [-s * .9 * m, 0, -.2], foreR: a.aim ? [0, 0, 0] : [-1.2 * m - .2, 0, 0], tail1: [-1.1 + m * .8 + Math.sin(t * 9) * .1, 0, 0], tail2: [Math.sin(t * 9 - 1) * .3, 0, 0] }; },
    flail: t => ({ hips: [0, 0, 0], torso: [Math.sin(t * 9) * .4, 0, 0], head: [Math.sin(t * 8) * .4, 0, 0], legL: [Math.sin(t * 14) * 1.1 - .4, 0, .5], shinL: [.8, 0, 0], legR: [Math.cos(t * 13) * 1.1 - .4, 0, -.5], shinR: [.8, 0, 0], armL: [Math.sin(t * 16) * 1.4, 0, 1.7], foreL: [-.4, 0, 0], armR: [Math.cos(t * 15) * 1.4, 0, -1.7], foreR: [-.4, 0, 0], tail1: [Math.sin(t * 12), 0, 0], tail2: [Math.cos(t * 12), 0, 0] }),
    down: () => ({ hips: [0, 0, 0], torso: [.1, 0, 0], head: [.2, .4, 0], legL: [-.3, 0, .35], shinL: [.5, 0, 0], legR: [.1, 0, -.3], shinR: [.2, 0, 0], armL: [0, 0, 1.4], foreL: [-.5, 0, 0], armR: [0, 0, -1.1], foreR: [-.9, 0, 0], tail1: [-1, 0, 0], tail2: [0, 0, 0] }),
    ski: t => ({ hips: [-.35, 0, 0], torso: [-.15, 0, Math.sin(t * 6) * .1], head: [.3, 0, 0], legL: [-.55, 0, .2], shinL: [.35, 0, 0], legR: [-.35, 0, -.2], shinR: [.25, 0, 0], armL: [-1.4, 0, -.3], foreL: [-.15, 0, 0], armR: [-1.45, 0, .1], foreR: [-.05, 0, 0], tail1: [.3 + Math.sin(t * 17) * .2, 0, 0], tail2: [Math.sin(t * 17) * .4, 0, 0] }),
    cheer: t => ({ hips: [0, 0, 0], torso: [-.1, Math.sin(t * 5) * .3, 0], head: [-.25, 0, 0], legL: [-1.12, 0, .62], shinL: [1.35, 0, -.1], legR: [-1.12, 0, -.62], shinR: [1.35, 0, .1], armL: [0, 0, 2.6 + Math.sin(t * 12) * .25], foreL: [0, 0, 0], armR: [0, 0, -2.6 + Math.sin(t * 12) * .25], foreR: [0, 0, 0], tail1: [-.6, 0, 0], tail2: [0, 0, 0] }),
  };
  function pose(g, name, t, a, dt) {
    const tgt = POSES[name](t, a), k = 1 - Math.exp(-(name === 'flail' ? 30 : 14) * dt);
    for (const n in tgt) { const c = g.cur[n], w = tgt[n]; for (let i = 0; i < 3; i++) c[i] += (w[i] - c[i]) * k; g.bones[n].rotation.set(c[0], c[1], c[2]); }
  }

  // ---- Cast ----------------------------------------------------------------
  // The first eight can be picked by the player; the rest fill out the big arena.
  const cast = [
    ['Dot Comet', '#f2385a', '#ffd23a', 'fishbowl', '#ff9e2c', '#f0b58a', 0, 0],
    ['Tex Mach', '#1fb8a6', '#fff1d6', 'stetson', '#8c4a2a', '#c98a5e', 0, 1],
    ['Mama Voltage', '#7b4ce0', '#ffe14d', 'quiff', '#ff5fa2', '#8a5638', 1, 1],
    ['Rex Exhaust', '#ff7a2f', '#2b3a8f', 'aviator', '#6b3420', '#f0b58a', 2, 0],
    ['Ginny Fuse', '#ff5fa2', '#2fd0e8', 'crest', '#2b3a8f', '#e2a377', 1, 2],
    ['Hank Flambé', '#ffc21f', '#d9292f', 'bucket', '#d9292f', '#f0b58a', 2, 1],
    ['Sister Throttle', '#33363f', '#ff3b30', 'aviator', '#e9e4d8', '#6e4229', 0, 2],
    ['Lou Nozzle', '#7ac943', '#5b2a86', 'crest', '#ffb02e', '#c98a5e', 1, 0],
    ['Vera Vapor', '#2f7de0', '#ff9e2c', 'fishbowl', '#fff1d6', '#e2a377', 2, 2], ['Moe Mentum', '#a8432a', '#9ff0dc', 'bucket', '#1fb8a6', '#8a5638', 0, 1],
    ['Peggy Pylon', '#ff8f1f', '#ffffff', 'crest', '#ff5a1f', '#f0b58a', 1, 1], ['Otto Bahn', '#5a6b8c', '#ffd23a', 'aviator', '#2a2f3d', '#e2a377', 2, 0],
    ['Wanda Whip', '#c2185b', '#f7e3b0', 'stetson', '#33242e', '#c98a5e', 0, 0], ['Kit Kerosene', '#009688', '#ff3d7f', 'quiff', '#2c1b14', '#6e4229', 1, 2],
    ['Cal Amity', '#d9a441', '#3b2a5e', 'stetson', '#f2e2c4', '#e2a377', 2, 1], ['Bobby Socket', '#3f51b5', '#7af0b2', 'bucket', '#ffd23a', '#f0b58a', 0, 2],
    ['Ada Blaze', '#e64a19', '#ffe9c9', 'quiff', '#b71c1c', '#8a5638', 1, 0], ['Stu Pendous', '#8bc34a', '#ff7043', 'bucket', '#37474f', '#f0b58a', 2, 2],
    ['Faye Tality', '#4a2c6f', '#ff5fa2', 'crest', '#0d0d14', '#e8c5a6', 0, 1], ['Dusty Burnham', '#b08d57', '#2f7de0', 'stetson', '#5c4326', '#c98a5e', 1, 1],
    ['Nan Nitro', '#00acc1', '#ffeb3b', 'aviator', '#c2185b', '#6e4229', 2, 0], ['Duke Duress', '#6d4c41', '#80deea', 'aviator', '#263238', '#e2a377', 0, 0],
    ['Iris Kablooey', '#ec407a', '#c6ff00', 'fishbowl', '#7b4ce0', '#8a5638', 1, 2], ['Gus Tanker', '#546e7a', '#ffab40', 'crest', '#d9292f', '#f0b58a', 2, 1],
  ].map(([name, a, b, hat, hatC, skin, nose, fin], i) => ({ name, a, b, hat, hatC, skin, nose, fin, lens: ['#7ff0ff', '#ffe14d', '#ff9ec4'][i % 3], pants: ['#3c4a70', '#e8d7b4', '#5a3a2c', '#2f3542'][i % 4], tash: [1, 5, 9, 14, 21].includes(i) }));

  // ---- Signs ---------------------------------------------------------------
  function sign(text, w, h, bg, fg, o = {}) {
    const cv = document.createElement('canvas'), k = o.k || 64; cv.width = Math.min(1024, w * k); cv.height = Math.min(1024, h * k);
    const c = cv.getContext('2d'), lines = text.split('\n');
    bg = BS.tone(bg); fg = BS.tone(fg); c.fillStyle = bg; c.fillRect(0, 0, cv.width, cv.height);
    c.strokeStyle = fg; c.lineWidth = cv.height * .035; if (!o.plain) c.strokeRect(c.lineWidth * 1.6, c.lineWidth * 1.6, cv.width - c.lineWidth * 3.2, cv.height - c.lineWidth * 3.2);
    c.fillStyle = fg; c.textAlign = 'center'; c.textBaseline = 'middle';
    let size = cv.height / lines.length * .72;
    const font = () => c.font = `${o.italic ? 'italic ' : ''}${size}px ${o.font || '"Big Shoulders Stencil", Impact, sans-serif'}`;
    font(); const wide = Math.max(...lines.map(l => c.measureText(l).width)); if (wide > cv.width * .84) { size *= cv.width * .84 / wide; font(); }
    lines.forEach((l, i) => c.fillText(l, cv.width / 2, cv.height * (i + .54) / lines.length));
    const t = new T.CanvasTexture(cv); t.anisotropy = 4;
    const m = new T.Mesh(new T.PlaneGeometry(w, h), BS.picture(t, .06 + (nextId++ * .61803 % 1) * .9)); m.canvas = cv; m.ctx = c; m.tex = t;
    return m;
  }

  // ---- Effects: solid cartoon puffs, embers and stars ------------------------
  class Fx {
    constructor(scene, smoke = scene) {
      const puff = new Builder().add(new T.PlaneGeometry(2, 2), '#fff', { raw: 1 }).geo(), ember = new Builder().box(1, 1, 1, '#fff', { id: .97, glow: 1, one: 1, raw: 1 }).geo(), chip = new Builder().box(1, .5, .7, '#fff', { raw: 1 }).geo();
      this.sets = {}; for (const [k, g, n, mat] of [['puff', puff, 900, mats.smoke], ['ember', ember, 520, mats.inst], ['chip', chip, 260, mats.inst]]) {
        const m = new T.InstancedMesh(g, mat, n); m.frustumCulled = false; m.castShadow = k === 'chip'; m.instanceMatrix.setUsage(T.DynamicDrawUsage);
        if (k === 'puff') { m.life = new T.InstancedBufferAttribute(new Float32Array(n * 2), 2); m.life.setUsage(T.DynamicDrawUsage); g.setAttribute('life', m.life); }
        m.setColorAt(0, C.set('#fff')); m.count = 0; (k === 'puff' ? smoke : scene).add(m); this.sets[k] = { m, n, list: [] };
      }
      // Scorches and scrapes that stay on the ground; the oldest is reused.
      const flat = new Builder().add(new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), '#fff', { id: .03, raw: 1 }).geo(); this.marks = new T.InstancedMesh(flat, mats.decal, 420); this.marks.frustumCulled = false; this.marks.receiveShadow = true; this.marks.setColorAt(0, C.set('#fff')); this.marks.count = 0; this.mark = 0; scene.add(this.marks);
      const seg = new Builder().cyl(1, 1, 1, '#fff', { seg: 6, one: 1, id: .31, glow: .8, raw: 1 }).geo().translate(0, .5, 0);
      this.rope = new T.InstancedMesh(seg, mats.inst, 900); this.rope.frustumCulled = false; this.rope.castShadow = true; this.rope.setColorAt(0, C.set('#fff')); this.rope.count = 0; scene.add(this.rope);
      const hook = new Builder().cyl(.08, .08, .4, STEEL, { p: [0, .2, 0] }).add(new T.TorusGeometry(.22, .07, 6, 10, 4.2), STEEL, { p: [0, -.15, 0], r: [0, 0, -.5] }).add(new T.TorusGeometry(.22, .07, 6, 10, 4.2), STEEL, { p: [0, -.15, 0], r: [0, Math.PI / 2, -.5] }).geo();
      this.hooks = new T.InstancedMesh(hook, mats.inst, 120); this.hooks.frustumCulled = false; this.hooks.setColorAt(0, C.set('#fff')); this.hooks.count = 0; scene.add(this.hooks);
    }
    spawn(kind, x, y, z, vx, vy, vz, size, life, color, o = {}) {
      const s = this.sets[kind]; if (s.list.length >= s.n) s.list.shift();
      s.list.push({ x, y, z, vx, vy, vz, size, life, t: 0, seed: Math.random(), c: new T.Color(color), g: o.g || 0, drag: o.drag ?? 2, grow: o.grow ?? .5, r: Math.random() * 6, sp: o.spin ?? 0 });
    }
    burst(kind, p, n, speed, size, life, colors, o = {}) {
      for (let i = 0; i < n; i++) { const a = Math.random() * BS.TAU, u = Math.random() * (o.up ?? 1), v = speed * (.4 + Math.random() * .6); this.spawn(kind, p.x, p.y + (o.y || 0), p.z, Math.cos(a) * v + (o.vx || 0), u * v, Math.sin(a) * v + (o.vz || 0), size * (.6 + Math.random() * .8), life * (.6 + Math.random() * .6), BS.pick(colors), o); }
    }
    scorch(x, z, w, l, yaw, ground, color = '#1b1512') { // a burn or scrape lying along the slope
      const e = .6, up = D3.set(ground(x - e, z) - ground(x + e, z), e * 2, ground(x, z - e) - ground(x, z + e)).normalize(), i = this.mark++ % 420; Q.setFromUnitVectors(UP3, up).multiply(Q2.setFromAxisAngle(UP3, yaw)); M.compose(P.set(x, ground(x, z) + .045 + (i % 7) * .003, z), Q, S.set(w, 1, l));
      this.marks.setMatrixAt(i, M); this.marks.setColorAt(i, C.set(color)); this.marks.count = Math.min(420, this.mark); this.marks.instanceMatrix.needsUpdate = true; this.marks.instanceColor.needsUpdate = true;
    }
    clear() { for (const k in this.sets) this.sets[k].list.length = 0; this.mark = 0; this.marks.count = 0; }
    step(dt, ground) {
      for (const k in this.sets) {
        const s = this.sets[k], L = s.list; let w = 0;
        for (const p of L) {
          p.t += dt; if (p.t >= p.life) continue;
          const d = Math.exp(-p.drag * dt); p.vx *= d; p.vz *= d; p.vy = p.vy * d - p.g * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; p.r += p.sp * dt;
          if (p.g) { const h = ground(p.x, p.z) + p.size * .4; if (p.y < h) { p.y = h; p.vy *= -.4; p.vx *= .7; p.vz *= .7; } }
          const u = p.t / p.life;
          if (k === 'puff') { const sc = p.size * (.55 + u * (1.3 + p.grow)); s.m.life.setXY(w, .16 + u * .72, p.seed); M.compose(P.set(p.x, p.y, p.z), Q.setFromEuler(E.set(p.r, p.r * .7, p.r * .4)), S.setScalar(sc)); }
          else if (k === 'ember') { const v = Math.hypot(p.vx, p.vy, p.vz) || .01, w2 = p.size * .2 * (1 - u); Q.setFromUnitVectors(D3.set(0, 0, 1), P.set(p.vx / v, p.vy / v, p.vz / v)); M.compose(P.set(p.x, p.y, p.z), Q, S.set(w2, w2, p.size * (1 - u) * (1 + v * .16))); }
          else M.compose(P.set(p.x, p.y, p.z), Q.setFromEuler(E.set(p.r, p.r * .7, p.r * .4)), S.setScalar(p.size * Math.max(1 - u * u * u, .001)));
          s.m.setMatrixAt(w, M); s.m.setColorAt(w, p.c); L[w++] = p;
        }
        L.length = w; s.m.count = w; s.m.instanceMatrix.needsUpdate = true; s.m.instanceColor.needsUpdate = true; if (s.m.life) s.m.life.needsUpdate = true;
      }
    }
    ropes(cables, t) {
      let n = 0, hn = 0; const A = new T.Vector3(), B = new T.Vector3(), D = new T.Vector3(), UP = new T.Vector3(0, 1, 0);
      for (const c of cables) {
        const a = c.pa, b = c.pb, len = Math.hypot(b.x - a.x, b.y - a.y, b.z - a.z), slack = BS.clamp((c.len - len) * .35, 0, 2.2), hot = c.live || 0, k = hot ? 20 : len > 6 ? 8 : 4, wob = c.wob > 0 ? c.wob : 0, back = !!c.b.ref?.ball; // hot: how far current has crept up the line from the ball
        A.set(a.x, a.y, a.z);
        for (let i = 1; i <= k; i++) {
          const u = i / k, arc = Math.sin(u * Math.PI);
          B.set(a.x + (b.x - a.x) * u, Math.max(.1 + c.floor(a.x + (b.x - a.x) * u, a.z + (b.z - a.z) * u), a.y + (b.y - a.y) * u - arc * slack + arc * Math.sin(t * 60 + u * 9) * wob * .5), a.z + (b.z - a.z) * u);
          const lit = hot && (back ? 1 - u : u) < hot; if (lit) { const z = .5 * arc; B.x += (Math.random() - .5) * z; B.y += (Math.random() - .3) * z; B.z += (Math.random() - .5) * z; } C.set(lit ? Math.random() < .5 ? '#f2fbff' : '#7fd0ff' : c.color); const w = lit ? .13 + Math.random() * .16 : .085;
          D.subVectors(B, A); const l = D.length() || .001; Q.setFromUnitVectors(UP, D.multiplyScalar(1 / l)); M.compose(A, Q, S.set(w, l * 1.02, w));
          if (n < 900) { this.rope.setMatrixAt(n, M); this.rope.setColorAt(n++, C); } A.copy(B);
        }
        if (hn < 120) { M.compose(A, Q, S.set(1, -1, 1).multiplyScalar(1.2)); this.hooks.setMatrixAt(hn, M); this.hooks.setColorAt(hn++, C.set('#fff')); }
      }
      this.rope.count = n; this.hooks.count = hn; for (const m of [this.rope, this.hooks]) { m.instanceMatrix.needsUpdate = true; m.instanceColor.needsUpdate = true; }
    }
  }

  function drumGeo() { return new Builder().cyl(.62, .62, 1.5, '#b8321f', { seg: 14 }).cyl(.66, .66, .12, INK, { p: [0, .35, 0], seg: 12 }).cyl(.66, .66, .12, INK, { p: [0, -.35, 0], seg: 12 }).cyl(.64, .64, .34, '#ffd23a', { seg: 12 }).geo(); }

  // The wrecking ball: plate iron, strapped and bolted, with worn paint so you can read its spin.
  function ballGeo(R) {
    const b = new Builder(), IRON = '#6b6763', cap = (a, l, c, id) => b.add(new T.SphereGeometry(R, 28, 5, 0, BS.TAU, a * Math.PI, l * Math.PI), c, { one: 1, id });
    cap(0, .16, '#c9402a', .2); cap(.16, .24, IRON, .44); cap(.4, .2, '#d8c9a4', .7); cap(.6, .24, IRON, .52); cap(.84, .16, '#c9402a', .3);
    for (const [r, id] of [[[0, 0, 0], .12], [[Math.PI / 2, 0, 0], .16], [[Math.PI / 2, 0, Math.PI / 2], .24]]) { b.add(new T.TorusGeometry(R + .02, .11, 5, 36), '#3c3836', { r, one: 1, id }); const m = new T.Matrix4().makeRotationFromEuler(new T.Euler(...r)); for (let i = 0; i < 18; i++) { const t = i / 18 * BS.TAU; b.box(.2, .16, .3, IRON, { m, p: [Math.cos(t) * (R + .1), Math.sin(t) * (R + .1), 0], r: [0, 0, t], id }); } }
    b.cyl(.55, .7, .3, '#3c3836', { p: [0, R + .1, 0] }); b.add(new T.TorusGeometry(.42, .12, 6, 14), IRON, { p: [0, R + .5, 0], one: 1 }); return b.geo();
  }

  Object.assign(BS, { Builder, mats, repaint: (m, st) => { m.st = st; m.body.geometry = paint(st); }, ballGeo: R => memo('ball' + R, () => ballGeo(R)), makeRocket, makeRider, pose, cast, sign, Fx, drumGeo: () => memo('drum', drumGeo), INK, CREAM, STEEL });
})();
