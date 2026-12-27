'use strict';
// Shared namespace, maths and settings. Every other script hangs itself off BS.
window.BS = {};
(() => {
  const TAU = Math.PI * 2;
  BS.TAU = TAU;
  BS.clamp = (v, a, b) => v < a ? a : v > b ? b : v;
  BS.lerp = (a, b, t) => a + (b - a) * t;
  BS.damp = (a, b, k, dt) => a + (b - a) * (1 - Math.exp(-k * dt));
  BS.smooth = (a, b, v) => { const t = BS.clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
  BS.angDiff = (from, to) => { let d = (to - from) % TAU; if (d > Math.PI) d -= TAU; if (d < -Math.PI) d += TAU; return d; };
  BS.dampAng = (a, b, k, dt) => a + BS.angDiff(a, b) * (1 - Math.exp(-k * dt));
  BS.dist2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);

  // Seeded generator, so an arena looks the same every time it is built.
  BS.rng = seed => () => {
    seed = (seed + 0x6D2B79F5) | 0;
    let t = Math.imul(seed ^ seed >>> 15, 1 | seed);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
  BS.rand = (a = 1, b) => b === undefined ? Math.random() * a : a + Math.random() * (b - a);
  BS.pick = list => list[Math.random() * list.length | 0];
  BS.shuffle = list => { for (let i = list.length - 1; i > 0; i--) { const k = Math.random() * (i + 1) | 0; [list[i], list[k]] = [list[k], list[i]]; } return list; };

  const defaults = { arena: 'drivein', mode: 'elimination', skill: 0, rider: 0, music: .7, sfx: .8, shake: 1, sens: 1, zoom: 1, rides: 0 };
  BS.settings = { ...defaults };
  try { Object.assign(BS.settings, JSON.parse(localStorage.getItem('boomsaddle') || '{}')); } catch (e) { /* storage may be off */ }
  BS.save = () => { try { localStorage.setItem('boomsaddle', JSON.stringify(BS.settings)); } catch (e) { /* fine */ } };
})();
