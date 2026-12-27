'use strict';
// Cel shading, drawn dirty. One scene pass writes two-tone colour with pen hatching, grime and
// paint chips, plus an "ink id" in alpha.
// A second, full-screen pass draws ink wherever the id or the depth jumps, so every
// crease, silhouette and overlap gets a line without drawing the scene twice.
(() => {
  const T = THREE;
  T.ColorManagement.enabled = false;

  const shared = {
    uLit: { value: new T.Color(1, 1, 1) }, uShade: { value: new T.Color(.4, .36, .38) }, uInkC: { value: new T.Color(.08, .05, .05) },
    uFog: { value: new T.Color() }, uFogR: { value: new T.Vector2(120, 420) },
    uTime: { value: 0 }, uCheer: { value: 0 }, uGrit: { value: null }, uDust: { value: new T.Color() }, uDustAmt: { value: .5 },
    uG1: { value: new T.Color() }, uG2: { value: new T.Color() }, uFogAmt: { value: .8 },
  };

  // One tiling texture carries all the dirt: r blotches, g scratches, b pen strokes, a speckle.
  function grit(N = 512) {
    const rnd = BS.rng(5), lat = {}, noise = (x, y, P) => { const L = lat[P] ||= Float32Array.from({ length: P * P }, rnd), i = Math.floor(x), j = Math.floor(y), u = x - i, v = y - j, a = u * u * (3 - 2 * u), b = v * v * (3 - 2 * v), g = (q, w) => L[(w % P) * P + q % P]; return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b; };
    const d = new Uint8Array(N * N * 4), sc = new Float32Array(N * N);
    for (let k = 0; k < 230; k++) { let x = rnd() * N, y = rnd() * N; const t = (rnd() < .7 ? .35 : 1.8) + rnd() * .5, l = 14 + rnd() ** 2 * 150, c = Math.cos(t), q = Math.sin(t), w = .4 + rnd() * .6; for (let i = 0; i < l; i++) { x += c; y += q; const o = ((Math.floor(y) % N + N) % N) * N + (Math.floor(x) % N + N) % N; sc[o] = Math.max(sc[o], w * Math.sin(i / l * Math.PI) ** .4); } }
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      const u = x / N, v = y / N, o = y * N + x; let f = 0, amp = .5; for (const P of [4, 8, 16, 32, 64]) { f += noise(u * P, v * P, P) * amp; amp *= .56; }
      const wob = (noise(u * 6, v * 6, 6) - .5) * .55 + (noise(u * 32, v * 32, 32) - .5) * .3, ln = Math.abs(((v * 26 + wob) % 1 + 1) % 1 - .5) * 2, br = noise(u * 9, v * 52, 52) * .5; // distance from the middle of a stroke, broken up along its length
      d[o * 4] = clamp255((f / 1.02 - .5) * 1.75 + .5); d[o * 4 + 1] = sc[o] * 255; d[o * 4 + 2] = clamp255((1 - ln) * .82 + br * .4); d[o * 4 + 3] = clamp255(rnd() * .55 + noise(u * 128, v * 128, 128) * .45);
    }
    { // the same dirt as see-through pictures for the menus: a light one behind text, a heavy one for edges
      const cv = document.createElement('canvas'); cv.width = cv.height = N; const c = cv.getContext('2d'), im = c.createImageData(N, N);
      for (const [name, k] of [['--dust', .2], ['--grit', .95]]) { for (let i = 0; i < d.length; i += 4) { const a = Math.max((d[i] > 172 ? 1 : 0) * k, d[i + 1] / 255 * Math.min(.32, k * 1.5), d[i + 3] > 200 ? .13 : 0); im.data[i] = 21; im.data[i + 1] = 17; im.data[i + 2] = 14; im.data[i + 3] = a * 255; } c.putImageData(im, 0, 0); document.documentElement.style.setProperty(name, `url(${cv.toDataURL()})`); }
    }
    const t = new T.DataTexture(d, N, N); t.wrapS = t.wrapT = T.RepeatWrapping; t.magFilter = T.LinearFilter; t.minFilter = T.LinearMipmapLinearFilter; t.generateMipmaps = true; t.needsUpdate = true; return t;
  }
  const clamp255 = v => v <= 0 ? 0 : v >= 1 ? 255 : v * 255 | 0;

  const VERT = `
    attribute vec2 fx;
    varying vec3 vCol; varying vec2 vFx; varying vec3 vN; varying vec3 vV; varying vec3 vW; varying vec3 vO; varying vec3 vM;
    uniform float uTime, uCheer;
    #include <common>
    #include <skinning_pars_vertex>
    #include <shadowmap_pars_vertex>
    void main(){
      vCol = color; vFx = fx; vO = position; vM = normal;
      #ifdef USE_INSTANCING
        vO += instanceMatrix[3].xyz * .37;
      #endif
      #ifdef USE_INSTANCING_COLOR
        vCol *= instanceColor;
      #endif
      #include <beginnormal_vertex>
      #include <skinbase_vertex>
      #include <skinnormal_vertex>
      #include <defaultnormal_vertex>
      vN = normalize(transformedNormal);
      #include <begin_vertex>
      #ifdef CROWD
        float ph = instanceMatrix[3].x * 1.7 + instanceMatrix[3].z * 2.3;
        transformed.y += abs(sin(uTime * (3. + sin(ph)) + ph)) * (.03 + uCheer * .55);
      #endif
      #include <skinning_vertex>
      #include <project_vertex>
      vV = -mvPosition.xyz;
      vec4 wp = vec4(transformed, 1.);
      #ifdef USE_INSTANCING
        wp = instanceMatrix * wp;
      #endif
      vW = (modelMatrix * wp).xyz;
      #include <worldpos_vertex>
      #include <shadowmap_vertex>
    }`;

  const FRAG = `
    #ifdef RIM
      #define INK .45
    #else
      #define INK .62
    #endif
    uniform vec3 uLit, uShade, uInkC, uFog, uG1, uG2, uDust; uniform vec2 uFogR; uniform float uFogAmt, uDustAmt, uTime; uniform sampler2D uGrit;
    varying vec3 vCol; varying vec2 vFx; varying vec3 vN; varying vec3 vV; varying vec3 vW; varying vec3 vO; varying vec3 vM;
    #include <common>
    #include <packing>
    #include <lights_pars_begin>
    #include <shadowmap_pars_fragment>
    #include <shadowmask_pars_fragment>
    vec2 flat2(vec3 p, vec3 n){ vec3 a = abs(n); return a.y > max(a.x, a.z) ? p.xz : a.x > a.z ? p.zy : p.xy; }
    // Pen strokes that stay the same size on screen: two scales, faded into each other by distance.
    float pen(vec2 uv, float dist, float ink){
      float l = log2(max(dist, 3.) / 3.), f = fract(l), s = exp2(-floor(l)) * .95;
      return smoothstep(1. - ink - .07, 1. - ink + .07, mix(texture2D(uGrit, uv * s).b, texture2D(uGrit, uv * s * .5).b, f));
    }
    void main(){
      vec3 N = normalize(vN), V = normalize(vV); float D = length(vV);
      if (!gl_FrontFacing) N = -N;
      float nl = dot(N, directionalLights[0].direction);
      float sh = smoothstep(.35, .65, getShadowMask());
      #ifdef GROUND
        vec2 uv = vW.xz;
      #else
        vec2 uv = flat2(vO, vM);
      #endif
      vec4 big = texture2D(uGrit, uv * .031), mid = texture2D(uGrit, uv * .17), fine = texture2D(uGrit, uv * .83);
      float dirt = big.r * .55 + mid.r * .45;
      vec3 base = vCol;
      #ifdef FLAME
        if (texture2D(uGrit, vec2(uv.x * .4 + uTime * .7, uv.y * .22 + uTime * 2.3)).r < smoothstep(-.1, -1.9, vO.z) * .78) discard;
      #endif
      #ifdef DECAL
        float rr = length(vO.xz) * 2.; if (rr + (mid.r - .5) * .9 + (fine.r - .5) * .35 > .8) discard;
      #endif
      if (vFx.y < -.5 && mid.r * .7 + fine.r * .3 > .54) discard; // worn road paint
      #ifdef TERRAIN
        float lv = floor(vW.y / 1.15 + .35 + (dirt - .5) * 1.5);
        base = mix(uG1, uG2, clamp(lv / 5., 0., 1.)) * vCol;
      #endif
      float glow = max(vFx.y, 0.);
      #ifdef FLAME
        base = mix(vec3(1., .93, .7), base, smoothstep(.35, -1.5, vO.z + (mid.r - .5) * 1.2)) * 1.1;
      #endif
      base *= mix(1., mix(.72, 1.1, smoothstep(.3, .66, dirt)) * (.86 + fine.a * .26), 1. - glow);
      #ifdef GROUND
        base *= 1. - .34 * smoothstep(.62, .7, texture2D(uGrit, uv * .011 + .3).r) - .16 * smoothstep(.57, .6, mid.r); // stains
        base = mix(base, base * .5, texture2D(uGrit, uv * .052).g * .75); // cracks
      #else
        #ifdef METAL
          float w = texture2D(uGrit, uv * .29 + vCol.r).r + texture2D(uGrit, uv * .5 + vCol.b).g * .22, chip = smoothstep(.565, .58, w), rim = smoothstep(.54, .555, w) - chip;
          base = mix(base, mix(vec3(.34, .16, .08), vec3(.47, .45, .42), step(.62, w)) * (.75 + fine.a * .4), chip * (1. - glow)); base *= 1. - rim * .55;
          #ifdef SOOT
            base *= mix(mix(.6, 1., smoothstep(-2.7, -1.7, vO.z + (mid.r - .5) * 1.6)), 1., glow); // from the tail forward
          #endif
        #else
          float side = 1. - smoothstep(.5, .8, abs(vM.y)); base *= 1. - .38 * side * (1. - glow) * smoothstep(.5, .68, texture2D(uGrit, vec2(uv.x * .16, uv.y * .018)).r); // rain streaks
          base *= 1. - .26 * (1. - glow) * smoothstep(.64, .66, texture2D(uGrit, uv * .19).r); // peeling paint
          base = mix(base, uDust, uDustAmt * (1. - glow) * smoothstep(2.6 + (mid.r - .5) * 2.4, 0., vW.y));
        #endif
      #endif
      float tone = clamp(nl, 0., 1.) * sh, lit = smoothstep(.15, .19, tone + (mid.r - .5) * .12);
      #ifdef RIM
        vec3 c = base * mix(mix(uShade, vec3(1.), .5), uLit * 1.12, lit);
      #else
        vec3 c = base * mix(uShade, uLit, lit);
      #endif
      #ifdef GROUND
        float ink = (1. - lit) * smoothstep(.62, .7, mid.b) * .5; // the ground fills the screen, so it gets the cheap version
      #else
        float ink = 0.; if (D < 190.) { ink = pen(uv, D, mix(.5, .1, lit) * (1. - smoothstep(.2, .62, tone)) + .02); if (lit < .5 && D < 45.) ink += pen(uv.yx + .37, D, .2) * .8; ink = max(ink, mid.g * .35 * (1. - smoothstep(20., 60., D))); }
      #endif
      c = mix(c, uInkC, clamp(ink, 0., 1.) * INK * (1. - glow) * (1. - smoothstep(60., 190., D)));
      #ifdef METAL
        c += uLit * .3 * step(.955, dot(N, normalize(directionalLights[0].direction + V))) * sh * step(w, .56);
      #endif
      #ifdef RIM
        c += uFog * .5 * smoothstep(.55, .72, 1. - dot(N, V)) * smoothstep(-.3, .3, N.y) * (1. - glow); // a rim of dusty light keeps riders off the background
      #endif
      c = mix(c, base, glow);
      float f = smoothstep(uFogR.x, uFogR.y, D + (dirt - .5) * 60.);
      f = floor(f * 7. + fine.r * .8) / 7.;
      c = mix(c, uFog, clamp(f, 0., 1.) * uFogAmt * (1. - max(vFx.y, 0.) * .6));
      gl_FragColor = vec4(c, vFx.x);
    }`;

  function toon(defines = {}, extra = {}) {
    const uniforms = T.UniformsUtils.merge([T.UniformsLib.lights, {}]);
    Object.assign(uniforms, shared);
    return new T.ShaderMaterial({ uniforms, vertexShader: VERT, fragmentShader: FRAG, lights: true, vertexColors: true, defines, ...extra });
  }

  // A flat picture (signs, the drive-in screen) that still takes ink lines.
  function picture(map, id = .5) {
    return new T.ShaderMaterial({
      uniforms: { map: { value: map }, id: { value: id }, uGrit: shared.uGrit, uFog: shared.uFog, uFogR: shared.uFogR, uFogAmt: shared.uFogAmt },
      vertexShader: 'varying vec2 vUv; varying float vD; void main(){ vUv = uv; vec4 m = modelViewMatrix * vec4(position,1.); vD = length(m.xyz); gl_Position = projectionMatrix * m; }',
      fragmentShader: 'uniform sampler2D map; uniform float id, uFogAmt; uniform vec3 uFog; uniform vec2 uFogR; uniform sampler2D uGrit; varying vec2 vUv; varying float vD; void main(){ vec4 c = texture2D(map, vUv); if (c.a < .5) discard; vec4 g = texture2D(uGrit, vUv * vec2(1.3, .9)), k = texture2D(uGrit, vUv * vec2(.9, .12)); c.rgb *= mix(.55, 1.05, smoothstep(.34, .6, g.r)) * mix(.7, 1., smoothstep(.62, .5, k.r)) * (1. - g.g * .5); gl_FragColor = vec4(mix(c.rgb, uFog, floor(smoothstep(uFogR.x, uFogR.y, vD) * 6.) / 6. * uFogAmt * .4), id); }',
      side: T.DoubleSide,
    });
  }

  const skyU = {
    uTop: { value: new T.Color() }, uMid: { value: new T.Color() }, uLow: { value: new T.Color() }, uCloud: { value: new T.Color() },
    uSunC: { value: new T.Color() }, uSun: { value: new T.Vector3(0, .3, 1) }, uTime: shared.uTime, uNight: { value: 0 }, uSunR: { value: .1 }, uGrit: shared.uGrit,
  };
  const sky = new T.Mesh(new T.SphereGeometry(900, 32, 20), new T.ShaderMaterial({
    uniforms: skyU, side: T.BackSide, depthWrite: false, depthTest: false,
    vertexShader: 'varying vec3 d; void main(){ d = position; gl_Position = projectionMatrix * vec4(mat3(modelViewMatrix) * position, 1.); }',
    fragmentShader: `
      varying vec3 d; uniform vec3 uTop, uMid, uLow, uCloud, uSunC, uSun; uniform float uTime, uNight, uSunR; uniform sampler2D uGrit;
      float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
      float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
      void main(){
        vec3 v = normalize(d); vec3 s = normalize(uSun);
        float e = v.y; float az = atan(v.x, v.z) / 6.2831853; vec4 g = textureLod(uGrit, vec2(az * 6., e * 1.7), 0.), g2 = textureLod(uGrit, vec2(az * 2., e * 2.2), 0.); // whole turns, so the pattern meets itself
        float b = clamp(floor(clamp(e * 1.75 + .05 + (g.r - .5) * .16 + (g2.r - .5) * .14, 0., 1.) * 11.) / 11., 0., 1.);
        vec3 c = b < .34 ? mix(uLow, uMid, b / .34) : mix(uMid, uTop, (b - .34) / .66);
        vec3 r = normalize(cross(vec3(0,1,0), s)), u = cross(s, r);
        vec2 q = vec2(dot(v, r), dot(v, u)); float front = step(0., dot(v, s)), l = length(q) + (g.r - .5) * .012;
        c = mix(c, uSunC, smoothstep(uSunR * 3.6, uSunR, l + (g2.r - .5) * .12) * front * .5);
        c = mix(c, uSunC, step(l, uSunR) * front);
        if (e > .01) { // torn cloud and drifting smoke
          vec2 cp = v.xz / (e + .16) * vec2(1.1, 1.9) + uTime * .008;
          float m = n(cp * .9) * .5 + n(cp * 2.3) * .26 + n(cp * 5.7) * .15 + n(cp * 13.) * .1;
          float up = n((cp + s.xz * .14) * .9) * .5 + n((cp + s.xz * .14) * 2.3) * .26 + n((cp + s.xz * .14) * 5.7) * .15 + n(cp * 13.) * .1;
          float cl = step(.53, m) * smoothstep(.0, .1, e), rim = step(.01, m - up);
          c = mix(c, mix(uCloud * .78, uCloud, rim) + uSunC * .12 * rim * front * smoothstep(.8, 0., l), cl * .92);
          if (uNight > .5) { vec2 gg = v.xz / (e + .4) * 46.; vec2 gi = floor(gg); float st = step(.985, h(gi)) * step(length(fract(gg) - .5), .09); c = mix(c, vec3(.75, .74, .68), st * (1. - cl) * .7); }
        }
        c *= .93 + g.a * .1;
        gl_FragColor = vec4(c, 0.);
      }`,
  }));
  sky.renderOrder = -10; sky.frustumCulled = false;

  // Smoke and dust: camera-facing puffs, torn at the edges, drawn at half size after the ink so that
  // no outline ever lands on them, and faded where they meet something solid.
  const smoke = new T.ShaderMaterial({
    transparent: true, depthTest: false, depthWrite: false, vertexColors: true,
    uniforms: { ...shared, tDepth: { value: null }, uRes: { value: new T.Vector2(1, 1) }, uSunV: { value: new T.Vector3(0, 1, 0) } },
    vertexShader: `attribute vec2 life; varying vec3 vCol; varying vec4 vP; varying vec3 vV; varying vec2 vS;
      void main(){ vec4 q = modelViewMatrix * vec4(instanceMatrix[3].xyz, 1.); float s = length(instanceMatrix[0].xyz) * 1.5; q.xy += position.xy * s; vV = q.xyz; vP = vec4(position.xy, life); vS = vec2(s, 0.); vCol = instanceColor; gl_Position = projectionMatrix * q; }`,
    fragmentShader: `uniform sampler2D uGrit, tDepth; uniform vec2 uRes, uFogR; uniform vec3 uFog, uSunV; uniform float uFogAmt; varying vec3 vCol; varying vec4 vP; varying vec3 vV; varying vec2 vS;
      void main(){
        float t = vP.w * 6.28, c1 = cos(t), s1 = sin(t); vec2 q = mat2(c1, s1, -s1, c1) * vP.xy, o = vec2(vP.w * 7.3, vP.w * 3.1);
        float n1 = texture2D(uGrit, q * .12 + o).r, n2 = texture2D(uGrit, q * .34 - o).r, body = 1. - length(vP.xy) + (n1 - .5) * 1.25 + (n2 - .5) * .75;
        float a = smoothstep(.1, .5, body - vP.z * .5) * smoothstep(1., .62, length(vP.xy)) * (1. - smoothstep(.45, 1., vP.z)), D = length(vV);
        float d = texture2D(tDepth, gl_FragCoord.xy / uRes).r, z = 1. / ((1400. - d * 1399.65) / (.35 * 1400.));
        a *= clamp((z + vV.z) / (vS.x * .8) + .12, 0., 1.) * smoothstep(3., 15., D); if (a < .01) discard;
        float lum = dot(vP.xy, normalize(uSunV.xy + vec2(0., .35))) * .5 + (n1 - .5) * 1.7 + (n2 - .5) * 1.1;
        vec3 c = vCol * (lum > .3 ? 1.16 : lum > -.08 ? .95 : .68);
        gl_FragColor = vec4(mix(c, uFog, clamp(smoothstep(uFogR.x, uFogR.y, D), 0., 1.) * uFogAmt), a * .6);
      }`,
  });

  const POST = `
    varying vec2 vUv; uniform sampler2D tCol, tDepth, tSmoke, uGrit; uniform vec2 px; uniform float near, far, uSpeed, uTime, uFlash, uGrey, uExp; uniform vec3 uInk, uFlashC;
    float iz(vec2 uv){ float d = texture2D(tDepth, uv).r; return (far - d * (far - near)) / (near * far); }
    float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
    void main(){
      vec2 asp = vec2(px.y / px.x, 1.), gu = vUv * asp;
      vec4 c = texture2D(tCol, vUv), g = texture2D(uGrit, gu * 1.6); float i = iz(vUv), z = 1. / i;
      float e = 0., inner = 0., soft = step(.9, c.a); vec2 w = px * mix(.45, 1.5, smoothstep(.3, .7, g.r)) * mix(1., .5, smoothstep(8., 40., z)); // the pen presses harder in places, and lighter far away
      for (int k = 0; k < 4; k++) {
        vec2 o = k == 0 ? vec2(1,0) : k == 1 ? vec2(0,1) : k == 2 ? vec2(.7,.7) : vec2(.7,-.7);
        vec4 a = texture2D(tCol, vUv + o * w), b = texture2D(tCol, vUv - o * w);
        float ia = iz(vUv + o * w), ib = iz(vUv - o * w);
        float nearest = min(z, min(1. / ia, 1. / ib));
        float fade = 1. - smoothstep(14., 40., nearest) * .4 - smoothstep(45., 260., nearest) * .57;
        float idj = smoothstep(.012, .03, max(abs(a.a - c.a), abs(b.a - c.a)));
        float dj = smoothstep(.05, .11, abs(ia + ib - 2. * i) / max(i, max(ia, ib)));
        soft = max(soft, step(.9, max(a.a, b.a)));
        e = max(e, dj * fade); inner = max(inner, idj * fade);
      }
      vec2 q = (vUv - .5) * asp; float r = length(q);
      vec3 col = c.rgb;
      if (uSpeed > .01) { vec2 dir = (vUv - .5) * uSpeed * .047 * smoothstep(.22, .8, r); if (r > .22) { for (int k = 1; k < 4; k++) col += texture2D(tCol, vUv - dir * float(k)).rgb; col *= .25; } }
      col = mix(col * uExp, uInk, e * (1. - soft) * (.8 + .2 * step(.4, g.r)));
      col = mix(col, mix(uInk, c.rgb * .4, .55), inner * (1. - e) * (1. - soft) * .85); // seams are drawn lighter than outlines
      vec4 sm = texture2D(tSmoke, vUv); col = col * (1. - sm.a) + sm.rgb * uExp;
      float l = dot(col, vec3(.3, .55, .15)); col = mix(vec3(l), col, .88); col = mix(col, vec3(l) * vec3(1.03, .97, .9), uGrey);
      col = mix(col, col * col * (3. - 2. * col), .22);
      float t = floor(uTime * 24.); col += (h(floor(vUv / px * .8) + t) - .5) * .05 * (1. - l * .5); // film grain
      col *= 1. - smoothstep(.42, 1.15, r + (g.r - .5) * .22) * .42;
      col = mix(col, uFlashC, uFlash * smoothstep(.2, .95, r + (g.r - .5) * .5));
      gl_FragColor = vec4(col, 1.);
    }`;

  class View {
    constructor(canvas) {
      const r = this.r = new T.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance' });
      r.outputColorSpace = T.LinearSRGBColorSpace;
      r.shadowMap.enabled = true; r.shadowMap.type = T.PCFShadowMap;
      shared.uGrit.value = grit(); this.scale = 1; this.maxDpr = 2;
      this.scene = new T.Scene(); this.scene.add(sky);
      this.cam = new T.PerspectiveCamera(70, 1, .35, 1400);
      const sun = this.sun = new T.DirectionalLight(0xffffff, 1);
      sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048);
      Object.assign(sun.shadow.camera, { left: -70, right: 70, top: 70, bottom: -70, near: 1, far: 320 });
      sun.shadow.bias = -.0006; sun.shadow.normalBias = .06;
      this.scene.add(sun, sun.target); this.sunDir = new T.Vector3(.4, .8, .3).normalize();
      const depth = new T.DepthTexture(4, 4); depth.type = T.UnsignedIntType;
      this.rt = new T.WebGLRenderTarget(4, 4, { samples: 4, depthTexture: depth, generateMipmaps: false, minFilter: T.LinearFilter, magFilter: T.LinearFilter });
      this.post = new T.ShaderMaterial({
        uniforms: { uExp: { value: 1.2 }, uGrit: shared.uGrit, tCol: { value: this.rt.texture }, tDepth: { value: depth }, px: { value: new T.Vector2() }, near: { value: .35 }, far: { value: 1400 }, uSpeed: { value: 0 }, uTime: shared.uTime, uFlash: { value: 0 }, uFlashC: { value: new T.Color(1, 1, 1) }, uGrey: { value: 0 }, uInk: { value: new T.Color(.1, .05, .15) } },
        vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }', fragmentShader: POST, depthTest: false, depthWrite: false,
      });
      this.quad = new T.Mesh(new T.PlaneGeometry(2, 2), this.post); this.quad.frustumCulled = false;
      this.smoke = new T.Scene(); this.rtS = new T.WebGLRenderTarget(4, 4, { depthBuffer: false, generateMipmaps: false }); this.post.uniforms.tSmoke = { value: this.rtS.texture }; smoke.uniforms.tDepth.value = depth;
      this.pScene = new T.Scene(); this.pScene.add(this.quad); this.pCam = new T.Camera();
      this.slow = 0; this.resize();
      addEventListener('resize', () => this.resize());
    }
    resize() {
      const w = Math.max(innerWidth, 2), hgt = Math.max(innerHeight, 2), dpr = Math.min(devicePixelRatio || 1, this.maxDpr) * this.scale;
      this.r.setPixelRatio(dpr); this.r.setSize(w, hgt, false);
      const W = Math.max(2, Math.floor(w * dpr)), H = Math.max(2, Math.floor(hgt * dpr));
      this.rt.setSize(W, H); this.rtS.setSize(W >> 1, H >> 1); smoke.uniforms.uRes.value.set(W >> 1, H >> 1);
      const line = BS.clamp(Math.min(W, H) / 640, .85, 2.2);
      this.post.uniforms.px.value.set(line / W, line / H);
      this.cam.aspect = w / hgt; this.cam.updateProjectionMatrix();
    }
    // Drop resolution on slow machines rather than dropping frames.
    pace(dt) {
      this.slow = BS.damp(this.slow, dt, 1.5, Math.min(dt, .1));
      this.wait = (this.wait || 0) + dt;
      if (this.wait < 2.5) return;
      if (this.slow > 1 / 42 && this.scale > .5) { this.scale = Math.max(.5, this.scale - .15); this.wait = 0; this.resize(); }
      else if (this.slow < 1 / 58 && this.scale < 1 && this.wait > 9) { this.scale = Math.min(1, this.scale + .1); this.wait = 0; this.resize(); }
    }
    look(p) { // palette of the current arena
      const c = (u, v) => u.value.set(v);
      c(shared.uLit, p.lit); c(shared.uShade, p.shade); c(shared.uFog, p.fog); c(shared.uInkC, p.ink); c(shared.uDust, p.dirt); shared.uDustAmt.value = p.dirtAmt ?? .5; this.exposure = p.exp ?? 1.2; shared.uFogR.value.set(...p.fogR); shared.uFogAmt.value = p.fogAmt ?? .8;
      c(shared.uG1, p.g1 || '#fff'); c(shared.uG2, p.g2 || '#fff');
      c(skyU.uTop, p.top); c(skyU.uMid, p.mid); c(skyU.uLow, p.low); c(skyU.uCloud, p.cloud); c(skyU.uSunC, p.sunC);
      skyU.uSun.value.set(...p.sunAt); skyU.uNight.value = p.night ? 1 : 0; skyU.uSunR.value = p.sunR ?? .1;
      this.sunDir.set(...p.light).normalize(); c(this.post.uniforms.uInk, p.ink);
    }
    render(focus) {
      const s = this.sun, step = 140 / 2048;
      s.target.position.set(Math.round(focus.x / step) * step, 0, Math.round(focus.z / step) * step);
      s.position.copy(s.target.position).addScaledVector(this.sunDir, 150);
      sky.position.copy(this.cam.position);
      const r = this.r;
      r.setRenderTarget(this.rt); r.render(this.scene, this.cam);
      this.calls = r.info.render.calls; this.tris = r.info.render.triangles;
      smoke.uniforms.uSunV.value.copy(this.sunDir).transformDirection(this.cam.matrixWorldInverse); r.setRenderTarget(this.rtS); r.setClearColor(0, 0); r.clear(); r.render(this.smoke, this.cam);
      r.setRenderTarget(null); r.render(this.pScene, this.pCam);
    }
  }

  BS.View = View; BS.grit = shared.uGrit; BS.shared = shared; BS.toon = toon; BS.smokeMat = smoke; BS.picture = picture;
})();
