'use strict';
// Cel shading. One scene pass writes flat two-tone colour, plus an "ink id" in alpha.
// A second, full-screen pass draws ink wherever the id or the depth jumps, so every
// crease, silhouette and overlap gets a line without drawing the scene twice.
(() => {
  const T = THREE;
  T.ColorManagement.enabled = false;

  const shared = {
    uLit: { value: new T.Color(1, 1, 1) }, uShade: { value: new T.Color(.5, .45, .7) },
    uFog: { value: new T.Color() }, uFogR: { value: new T.Vector2(120, 420) },
    uDot: { value: 7 }, uTime: { value: 0 }, uCheer: { value: 0 },
    uG1: { value: new T.Color() }, uG2: { value: new T.Color() }, uFogAmt: { value: .8 },
  };

  const VERT = `
    attribute vec2 fx;
    varying vec3 vCol; varying vec2 vFx; varying vec3 vN; varying vec3 vV; varying vec3 vW;
    uniform float uTime, uCheer;
    #include <common>
    #include <skinning_pars_vertex>
    #include <shadowmap_pars_vertex>
    void main(){
      vCol = color; vFx = fx;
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
        transformed.y += abs(sin(uTime * (5. + sin(ph) * 1.5) + ph)) * (.12 + uCheer * 1.1);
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
    uniform vec3 uLit, uShade, uFog, uG1, uG2; uniform vec2 uFogR; uniform float uDot, uFogAmt;
    varying vec3 vCol; varying vec2 vFx; varying vec3 vN; varying vec3 vV; varying vec3 vW;
    #include <common>
    #include <packing>
    #include <lights_pars_begin>
    #include <shadowmap_pars_fragment>
    #include <shadowmask_pars_fragment>
    void main(){
      vec3 N = normalize(vN), V = normalize(vV);
      if (!gl_FrontFacing) N = -N;
      float nl = dot(N, directionalLights[0].direction);
      float sh = smoothstep(.35, .65, getShadowMask());
      vec2 p = mat2(.7071, -.7071, .7071, .7071) * gl_FragCoord.xy / uDot;
      float dots = length(fract(p) - .5) * 1.414;
      float zone = clamp(nl / .42, 0., 1.);
      float band = smoothstep(-.09, .09, dots - (1. - zone) * 1.05) * step(0., nl) * sh;
      vec3 base = vCol;
      #ifdef TERRAIN
        float lv = floor(vW.y / 1.15 + .35);
        base = mix(uG1, uG2, clamp(lv / 5., 0., 1.)) * vCol;
      #endif
      vec3 c = base * mix(uShade, uLit, band);
      #ifndef GROUND
        c += .10 * step(.9, nl) * sh;
        float rim = step(.74, 1. - max(dot(N, V), 0.)) * step(.12, nl) * sh;
        c = mix(c, vec3(1.), rim * .28);
      #endif
      c = mix(c, base, vFx.y);
      float f = smoothstep(uFogR.x, uFogR.y, length(vV));
      f = floor(f * 6. + dots * .6) / 6.;
      c = mix(c, uFog, clamp(f, 0., 1.) * uFogAmt * (1. - vFx.y * .6));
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
      uniforms: { map: { value: map }, id: { value: id }, uFog: shared.uFog, uFogR: shared.uFogR, uFogAmt: shared.uFogAmt },
      vertexShader: 'varying vec2 vUv; varying float vD; void main(){ vUv = uv; vec4 m = modelViewMatrix * vec4(position,1.); vD = length(m.xyz); gl_Position = projectionMatrix * m; }',
      fragmentShader: 'uniform sampler2D map; uniform float id, uFogAmt; uniform vec3 uFog; uniform vec2 uFogR; varying vec2 vUv; varying float vD; void main(){ vec4 c = texture2D(map, vUv); if (c.a < .5) discard; gl_FragColor = vec4(mix(c.rgb, uFog, floor(smoothstep(uFogR.x, uFogR.y, vD) * 6.) / 6. * uFogAmt * .4), id); }',
      side: T.DoubleSide,
    });
  }

  const skyU = {
    uTop: { value: new T.Color() }, uMid: { value: new T.Color() }, uLow: { value: new T.Color() }, uCloud: { value: new T.Color() },
    uSunC: { value: new T.Color() }, uSun: { value: new T.Vector3(0, .3, 1) }, uTime: shared.uTime, uNight: { value: 0 }, uRays: { value: 1 }, uSunR: { value: .1 },
  };
  const sky = new T.Mesh(new T.SphereGeometry(900, 32, 20), new T.ShaderMaterial({
    uniforms: skyU, side: T.BackSide, depthWrite: false, depthTest: false,
    vertexShader: 'varying vec3 d; void main(){ d = position; gl_Position = projectionMatrix * vec4(mat3(modelViewMatrix) * position, 1.); }',
    fragmentShader: `
      varying vec3 d; uniform vec3 uTop, uMid, uLow, uCloud, uSunC, uSun; uniform float uTime, uNight, uRays, uSunR;
      float h(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
      float n(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
      void main(){
        vec3 v = normalize(d); vec3 s = normalize(uSun);
        float e = v.y;
        float b = floor(clamp(e * 1.9 + .06, 0., 1.) * 9.) / 9.;
        vec3 c = b < .34 ? mix(uLow, uMid, b / .34) : mix(uMid, uTop, (b - .34) / .66);
        vec3 r = normalize(cross(vec3(0,1,0), s)), u = cross(s, r);
        vec2 q = vec2(dot(v, r), dot(v, u)); float front = step(0., dot(v, s));
        float a = atan(q.y, q.x), l = length(q);
        float ray = step(.5, fract(a * 14. / 6.28318 + uTime * .012)) * smoothstep(1., .15, l) * front * uRays;
        c = mix(c, uSunC, ray * .16);
        c = mix(c, uSunC, step(l, uSunR * 1.32) * front * .45);
        c = mix(c, mix(uSunC, vec3(1.), .55), step(l, uSunR) * front);
        if (e > .015) {
          vec2 cp = v.xz / (e + .22) * vec2(1.6, 1.6) + uTime * .006;
          float m = n(cp * 1.3) * .6 + n(cp * 3.1) * .28 + n(cp * 6.7) * .12;
          float up = n((cp + s.xz * .12) * 1.3) * .6 + n((cp + s.xz * .12) * 3.1) * .28 + n((cp + s.xz * .12) * 6.7) * .12;
          float cl = step(.60, m) * smoothstep(.02, .12, e);
          c = mix(c, mix(uCloud, uMid, step(m, up) * .35), cl * .95);
          if (uNight > .5) { vec2 g = v.xz / (e + .4) * 46.; vec2 gi = floor(g); float st = step(.965, h(gi)) * step(length(fract(g) - .5), .11 + .08 * sin(uTime * 2. + h(gi + 3.) * 20.)); c = mix(c, vec3(1., .95, .8), st * (1. - cl)); }
        }
        gl_FragColor = vec4(c, 0.);
      }`,
  }));
  sky.renderOrder = -10; sky.frustumCulled = false;

  const POST = `
    varying vec2 vUv; uniform sampler2D tCol, tDepth; uniform vec2 px; uniform float near, far, uSpeed, uTime, uFlash, uGrey; uniform vec3 uInk, uFlashC;
    float iz(vec2 uv){ float d = texture2D(tDepth, uv).r; return (far - d * (far - near)) / (near * far); }
    float h(float n){ return fract(sin(n) * 43758.5453); }
    void main(){
      vec4 c = texture2D(tCol, vUv); float i = iz(vUv), z = 1. / i;
      float e = 0.;
      for (int k = 0; k < 4; k++) {
        vec2 o = k == 0 ? vec2(1,0) : k == 1 ? vec2(0,1) : k == 2 ? vec2(.7,.7) : vec2(.7,-.7);
        vec4 a = texture2D(tCol, vUv + o * px), b = texture2D(tCol, vUv - o * px);
        float ia = iz(vUv + o * px), ib = iz(vUv - o * px);
        float nearest = min(z, min(1. / ia, 1. / ib));
        float fade = 1. - smoothstep(35., 250., nearest) * .97;
        float idj = smoothstep(.012, .03, max(abs(a.a - c.a), abs(b.a - c.a)));
        float dj = smoothstep(.05, .11, abs(ia + ib - 2. * i) / max(i, max(ia, ib)));
        e = max(e, max(idj, dj) * fade);
      }
      vec3 col = mix(c.rgb, uInk, e * .94);
      float g = dot(col, vec3(.3, .55, .15)); col = mix(col, vec3(g) * vec3(1.05, .98, .9), uGrey);
      vec2 q = vUv - .5; q.x *= px.y / px.x; float r = length(q);
      if (uSpeed > .01) {
        float a = atan(q.y, q.x) * 26., s = floor(a), t = floor(uTime * 18.);
        float w = h(s * 7.1 + t * 3.3), in_ = .50 + h(s + t) * .4;
        float ln = step(.62, w) * step(in_, r) * step(abs(fract(a) - .5), .36 * (r - in_) * 2.2);
        col = mix(col, vec3(1., .98, .92), ln * uSpeed * .75);
      }
      col *= 1. - smoothstep(.55, 1.25, r) * .32;
      col = mix(col, uFlashC, uFlash);
      gl_FragColor = vec4(col, 1.);
    }`;

  class View {
    constructor(canvas) {
      const r = this.r = new T.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance' });
      r.outputColorSpace = T.LinearSRGBColorSpace;
      r.shadowMap.enabled = true; r.shadowMap.type = T.PCFShadowMap;
      this.scale = 1; this.maxDpr = 2;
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
        uniforms: { tCol: { value: this.rt.texture }, tDepth: { value: depth }, px: { value: new T.Vector2() }, near: { value: .35 }, far: { value: 1400 }, uSpeed: { value: 0 }, uTime: shared.uTime, uFlash: { value: 0 }, uFlashC: { value: new T.Color(1, 1, 1) }, uGrey: { value: 0 }, uInk: { value: new T.Color(.1, .05, .15) } },
        vertexShader: 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }', fragmentShader: POST, depthTest: false, depthWrite: false,
      });
      this.quad = new T.Mesh(new T.PlaneGeometry(2, 2), this.post); this.quad.frustumCulled = false;
      this.pScene = new T.Scene(); this.pScene.add(this.quad); this.pCam = new T.Camera();
      this.slow = 0; this.resize();
      addEventListener('resize', () => this.resize());
    }
    resize() {
      const w = Math.max(innerWidth, 2), hgt = Math.max(innerHeight, 2), dpr = Math.min(devicePixelRatio || 1, this.maxDpr) * this.scale;
      this.r.setPixelRatio(dpr); this.r.setSize(w, hgt, false);
      const W = Math.max(2, Math.floor(w * dpr)), H = Math.max(2, Math.floor(hgt * dpr));
      this.rt.setSize(W, H);
      const line = BS.clamp(Math.min(W, H) / 640, .85, 2.2);
      this.post.uniforms.px.value.set(line / W, line / H);
      shared.uDot.value = BS.clamp(Math.min(W, H) / 150, 4, 11);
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
      c(shared.uLit, p.lit); c(shared.uShade, p.shade); c(shared.uFog, p.fog); shared.uFogR.value.set(...p.fogR); shared.uFogAmt.value = p.fogAmt ?? .8;
      c(shared.uG1, p.g1 || '#fff'); c(shared.uG2, p.g2 || '#fff');
      c(skyU.uTop, p.top); c(skyU.uMid, p.mid); c(skyU.uLow, p.low); c(skyU.uCloud, p.cloud); c(skyU.uSunC, p.sunC);
      skyU.uSun.value.set(...p.sunAt); skyU.uNight.value = p.night ? 1 : 0; skyU.uRays.value = p.rays ?? 1; skyU.uSunR.value = p.sunR ?? .1;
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
      r.setRenderTarget(null); r.render(this.pScene, this.pCam);
    }
  }

  BS.View = View; BS.shared = shared; BS.toon = toon; BS.picture = picture;
})();
