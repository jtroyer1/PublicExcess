'use strict';
// Ties the simulation to the picture and the sound: models, camera, menus, running order.
(() => {
  const T = THREE, { clamp, damp, dampAng, rand, pick, dist2, angDiff } = BS, $ = id => document.getElementById(id), S = BS.settings;
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const G = BS.game = { view: new BS.View($('view')), input: new BS.Input($('view')), hud: new BS.Hud(), audio: null, sim: null, arena: null, screen: 'menu', paused: false, look: 0, shake: 0, slow: 0, flash: 0, t: 0 };
  const cam = G.view.cam, eye = { p: new T.Vector3(0, 30, 60), t: new T.Vector3(), yaw: 0, pitch: 0, fov: 70 }, v3 = new T.Vector3(), scene = G.view.scene, fx = G.fx = new BS.Fx(scene);
  const rockets = new Map(), riders = new Map(), drums = new Map(), ear = { x: 0, z: 0, yaw: 0 };
  scene.add(cam);

  // ---- Loading an arena -------------------------------------------------------
  function clearSim() { for (const m of [rockets, riders, drums]) { for (const o of m.values()) o.removeFromParent(); m.clear(); } fx.clear(); G.hud.pops = []; $('feed').textContent = ''; }
  function load(id, mode, attract) {
    clearSim(); const key = id + mode; if (G.key !== key) { if (G.arena) { scene.remove(G.arena.group); G.arena.dispose(); } G.arena = BS.arenas[id].build(mode); G.key = key; scene.add(G.arena.group); G.view.look(G.arena.look); }
    G.sim = new BS.Sim(G.arena, { mode, skill: S.skill, player: S.rider, attract, emit: on }); G.overT = 0; G.slow = 0; G.sawOut = false;
    if (G.sim.player) { const r = G.sim.player.rocket; eye.yaw = r.yaw; eye.pitch = 0; eye.p.set(r.p.x - Math.sin(r.yaw) * 16, r.p.y + 9, r.p.z - Math.cos(r.yaw) * 16); } screenText(['BOOMSADDLE']);
  }
  function screenText(lines) { const s = G.arena.screen; if (!s) return; const c = s.ctx, w = s.canvas.width, h = s.canvas.height; c.fillStyle = '#241033'; c.fillRect(0, 0, w, h); c.fillStyle = '#ff5a4a'; for (let i = 0; i < 18; i += 2) { c.beginPath(); c.moveTo(w / 2, h * .55); c.arc(w / 2, h * .55, w, i / 18 * 6.2832, (i + 1) / 18 * 6.2832); c.fill(); } c.textAlign = 'center'; c.textBaseline = 'middle'; c.lineJoin = 'round'; lines.forEach((l, i) => { let z = h / lines.length * .5; c.font = `${z}px Shrikhand, Georgia, serif`; const m = c.measureText(l).width; if (m > w * .88) { z *= w * .88 / m; c.font = `${z}px Shrikhand, Georgia, serif`; } const y = h * (i + .5) / lines.length; c.lineWidth = z * .22; c.strokeStyle = '#241033'; c.strokeText(l, w / 2, y); c.fillStyle = i ? '#fff1d6' : '#ffd23a'; c.fillText(l, w / 2, y); }); s.tex.needsUpdate = true; }

  // ---- What happens when something happens --------------------------------------
  const named = (j, cls) => { const b = document.createElement('b'); b.textContent = j.human ? 'You' : j.name; const c = new T.Color(j.st.a); b.style.color = j.human ? '#fff' : c.r * .3 + c.g * .59 + c.b * .11 < .42 ? j.st.b : j.st.a; if (cls) b.className = cls; return b; };
  const SMOKE = ['#fff1d6', '#f3dcc0', '#d9c3c9'], FIRE = ['#ffd23a', '#ff8a2a', '#ff5a1f', '#fff1a8'];
  function trauma(p, v) { const d = Math.hypot(p.x - eye.p.x, p.z - eye.p.z); G.shake = Math.min(1, G.shake + v / (1 + (d / 22) ** 2)); }
  function on(k, a) {
    const s = G.sim, me = s?.player, dust = G.arena.dust, snd = (n, p, o) => G.audio && G.screen !== 'menu' && G.audio.sfx(n, p, ear, o), near = p => Math.hypot(p.x - eye.p.x, p.z - eye.p.z) < 130;
    switch (k) {
      case 'fire': snd('fire', a.j.rocket?.p || a.j.p); break; case 'attach': snd('attach', a.p); if (near(a.p)) fx.burst('ember', a.p, 5, 7, .16, .3, FIRE); break;
      case 'snap': snd('snap', a.p); if (a.j.human || near(a.p)) G.hud.pop('SNAP!', a.p, '#ff9ec4', .8); break; case 'yank': snd('yank', a.p); G.hud.pop('HRRNGH!', a.p, '#38e0cc', .9); break; case 'hitch': snd('hitch', a.p); G.hud.pop(a.j.human ? 'HITCHED!' : 'WIRE!', a.p, '#ff5fa2'); break;
      case 'ram': snd('ram', a.p, a); fx.burst('ember', a.p, 9, 13, .24, .35, FIRE, { up: .7 }); fx.burst('chip', a.p, 4, 10, .3, .8, ['#aab4c4', '#ffd23a'], { g: 24, drag: .5, spin: 9 }); if (a.a === me || a.b === me) { if (me) trauma(a.p, .55); G.hud.pop(pick(['BONK!', 'CLANG!', 'KRAK!']), a.p, '#ffd23a'); } break;
      case 'wall': snd('wall', a.p, a); fx.burst('ember', a.p, 7, 11, .22, .32, FIRE); fx.burst('puff', a.p, 5, 6, .9, .6, dust); if (a.j && a.j === me) trauma(a.p, .3 + a.v * .014); break;
      case 'hurt': if (a.j === me) G.flash = Math.min(.35, a.d * .008); break;
      case 'unseat': snd('unseat', a.p); fx.burst('star', a.p, 7, 10, .5, .9, ['#ffd23a', '#fff1d6'], { g: 9, spin: 7 }); fx.burst('puff', a.p, 7, 7, 1, .7, dust); if (near(a.p)) G.hud.pop(G.hud.say(a.why), a.p, a.j === me ? '#ff4d3d' : a.by === me ? '#1fb8a6' : '#ff9440', a.j === me || a.by === me ? 1.25 : .85); if (a.j === me) { G.slow = .5; trauma(a.p, .9); eye.yaw = me.own ? me.own.yaw : eye.yaw; eye.pitch = 0; } else if (a.by === me) { G.slow = .22; G.audio?.cheer(.6); G.arena && (G.cheer = 1); } break;
      case 'out': snd('out', a.p); fx.burst('puff', a.p, 16, 11, 1.6, .9, SMOKE); fx.burst('star', a.p, 9, 14, .7, 1.1, ['#ffd23a', '#ff5fa2'], { g: 12, spin: 8 }); G.hud.pop(G.hud.say(a.why), a.p, a.j === me ? '#ff4d3d' : '#ff5a4a', a.by === me || a.j === me ? 1.5 : 1.05); G.audio?.cheer(a.by === me ? 1.1 : .7); G.cheer = 1; if (me && G.screen === 'play') { G.hud.feed(a.by && a.by !== a.j ? [named(a.by), ` ${{ 'RUN OVER': 'ran over', 'BLOWN UP': 'blew up', 'DRAGGED OUT': 'dragged off' }[a.why] || 'finished'} `, named(a.j)] : [named(a.j), ' went out alone']); } if (a.by === me && me) { G.slow = .35; trauma(a.p, .4); } if (a.j === me) { G.slow = .7; G.spec = a.by && a.by !== me ? a.by : null; trauma(a.p, 1); } screenText([`${a.left} LEFT`, `SO LONG, ${a.j.name.toUpperCase()}`]); break;
      case 'flat': snd('unseat', a.p); G.hud.pop('FLATTENED!', a.p, '#ff4d3d', 1); fx.burst('puff', a.p, 8, 8, 1, .7, dust); if (a.j === me) trauma(a.p, .8); break;
      case 'boom': snd('boom', a.p); trauma(a.p, 1.1); fx.burst('ember', a.p, 22, 17, 1.7, .55, FIRE, { drag: 4 }); fx.burst('puff', a.p, 20, 12, 2.4, 1.3, ['#5b4a5e', '#7d6a78', '#fff1d6'], { drag: 3, grow: .8 }); fx.burst('chip', a.p, 12, 20, .55, 1.6, ['#2a1a33', '#e8372c', '#aab4c4'], { g: 28, drag: .4, spin: 10 }); if (near(a.p)) G.hud.pop(pick(['BLAMMO!', 'KA-BOOM!', 'FWOOM!']), a.p, '#ff5a1f', 1.3); break;
      case 'clothes': snd('yank', a.p); if (near(a.p)) G.hud.pop('TWANG!', a.p, '#ff5fa2', 1); break; case 'thump': snd('thump', a.p); fx.burst('puff', a.p, 4, 4, .7, .5, dust); break; case 'roll': snd('roll', a.j.p); fx.burst('puff', a.j.p, 4, 4, .6, .45, dust); break; case 'dodge': if (a.j === me) { snd('dodge'); G.hud.pop('OLÉ!', a.p, '#7dff9b', 1.4); G.audio?.cheer(.8); } break;
      case 'mount': snd('mount', a.j.p); if (a.j === me) { eye.yaw = me.rocket.yaw; me.was.L = me.was.R = true; G.hud.pop('BACK IN!', me.p, '#7dff9b', 1.1); } break; case 'hijack': if (a.j === me) G.audio?.cheer(1); break; case 'dry': if (a.j === me) snd('dry'); break; case 'strain': snd('strain'); break;
      case 'drop': if (near(a.r.p) && me) G.hud.pop('FRESH ROCKET', { x: a.r.p.x, y: 6, z: a.r.p.z }, '#7dff9b', .8); break; case 'land': snd('land', a.p); fx.burst('puff', a.p, 12, 10, 1.4, .8, dust); trauma(a.p, .35); break; case 'thud': fx.burst('puff', a.p, 4, 5, .8, .5, dust); break;
      case 'count': if (me) { G.hud.banner(String(a.n), s.mode === 'race' ? `${s.laps} laps. First home wins.` : 'Last one in wins.', 950); snd('count'); } break; case 'go': if (me) { G.hud.banner('Light it!', '', 900); snd('go'); } break;
      case 'overtime': if (me) { G.hud.banner('Sudden death', 'Lose your seat and you are out.', 2600); snd('overtime'); if (G.audio) G.audio.rate = 1.06; } screenText(['SUDDEN', 'DEATH']); break;
      case 'lap': if (a.j === me && me.lap < s.laps) { G.hud.banner(me.lap === s.laps - 1 ? 'Last lap' : `Lap ${me.lap + 1}`, `${a.time.toFixed(1)} seconds`, 1500); snd('lap'); } break;
      case 'over': if (me) { G.overT = .01; G.slow = .8; const won = a.j === me; G.audio?.sfx(won ? 'win' : 'lose'); G.audio?.cheer(1.6); G.cheer = 1.6; screenText(['WINNER', a.j.name.toUpperCase()]); } break;
    }
  }

  // ---- Models follow the simulation ----------------------------------------------
  function sync(dt) {
    const s = G.sim, t = G.t; const seen = new Set();
    for (const r of s.rockets) {
      seen.add(r.id); let m = rockets.get(r.id); if (!m) { m = BS.makeRocket(r.st); m.rotation.order = 'YXZ'; scene.add(m); rockets.set(r.id, m); } const bob = r.rider ? Math.sin(t * 9 + r.id) * .03 : Math.sin(t * 2 + r.id) * .07;
      m.position.set(r.p.x, r.p.y + bob, r.p.z); m.rotation.set(r.drop ? 1.2 : r.pitch, r.yaw, r.roll + (r.wild > 0 && !r.rider ? Math.sin(t * 16) * .35 : 0)); const th = r.drop ? .7 : r.rider || r.wild > 0 ? r.thr : 0, fl = th * (r.boosting ? 1.25 : .8) * (.85 + Math.random() * .3); m.flame.visible = th > .05; m.flame.scale.set(.75 + fl * .45, .75 + fl * .45, fl);
      if (th > .05) { // exhaust: evenly spaced along the path, thinner behind you so it never blocks the view
        const d = Math.hypot(r.p.x - eye.p.x, r.p.z - eye.p.z), mine = s.player && r.rider === s.player, sp = Math.hypot(r.v.x, r.v.z), gap = d > 70 ? 2.6 : .95; r.puff = (r.puff || 0) + dt * Math.max(sp, 8) / gap; const bx = -Math.sin(r.yaw), bz = -Math.cos(r.yaw); let i = 0;
        while (r.puff > 1) { r.puff--; i++; if (d > 150) continue; const u = 3 + i * gap - gap * .5, x = r.p.x + bx * u, z = r.p.z + bz * u; if (r.boosting) fx.spawn('ember', x, r.p.y, z, r.v.x * .3 + rand(-2, 2), rand(-1, 2), r.v.z * .3 + rand(-2, 2), rand(.25, .5), .22, pick(FIRE)); fx.spawn('puff', x, r.p.y - .1, z, r.v.x * .12 + rand(-1, 1), rand(.3, 1.6), r.v.z * .12 + rand(-1, 1), mine ? rand(.2, .34) : rand(.4, .7), mine ? .26 : rand(.4, .7), pick(SMOKE)); }
      }
      if (r.swing > 0 && Math.random() < dt * 30) fx.spawn('puff', r.p.x, r.p.y - .8, r.p.z, rand(-3, 3), rand(1, 2), rand(-3, 3), .5, .5, pick(G.arena.dust));
      if (s.player && r.rider !== s.player && (r.rider || r.wild > 0)) { const mp = s.player.rocket ? s.player.rocket.p : s.player.p, d = dist2(mp, r.p), mv = s.player.v; r.whT = (r.whT || 0) - dt; if (d < 9 && r.whT <= 0 && Math.hypot(r.v.x - mv.x, r.v.z - mv.z) > 24) { r.whT = 1; G.audio?.sfx('whoosh', r.p, ear); } }
    }
    for (const [id, m] of rockets) if (!seen.has(id)) { for (const j of riders.values()) if (j.parent === m) scene.add(j); m.removeFromParent(); rockets.delete(id); }
    for (const j of s.jockeys) {
      let g = riders.get(j.id); if (!g) { g = BS.makeRider(j.st); g.rotation.order = 'YXZ'; scene.add(g); riders.set(j.id, g); g.lean = 0; }
      const air = j.state === 'tumble' || j.state === 'out' || j.roll > 0; g.mesh.position.y = air ? -.86 : 0;
      if (j.rocket) { const m = rockets.get(j.rocket.id); if (g.parent !== m) m.add(g); const r = j.rocket; g.lean = damp(g.lean, clamp(-r.yr * .7 - (r.swing > 0 ? r.lean || 0 : 0), -1, 1), 8, dt); g.position.set(0, -.14, -.38); g.rotation.set(0, 0, 0); BS.pose(g, s.phase === 'over' && s.winner === j ? 'cheer' : 'ride', t + j.id, { lean: g.lean, crouch: r.boosting ? 1 : clamp(r.thr - .6, 0, 1), hookL: j.cab.L, hookR: j.cab.R }, dt); }
      else {
        if (g.parent !== scene) scene.add(g); if (j.state === 'out') { g.visible = j.outT < 1.55; if (!g.visible && !j.gone) { j.gone = true; if (Math.hypot(j.p.x - eye.p.x, j.p.z - eye.p.z) < 200) { fx.spawn('star', j.p.x, j.p.y, j.p.z, 0, 0, 0, 4, .55, '#fff7c0', { spin: 6 }); fx.burst('star', j.p, 6, 9, .7, .5, ['#ffd23a']); } } }
        if (air) { g.position.set(j.p.x, j.p.y + (j.roll > 0 ? .7 : .5), j.p.z); if (j.roll > 0) g.rotation.set((1 - j.roll / .46) * BS.TAU, j.yaw, 0); else { const q = j.state === 'tumble' && j.tum > 1 ? Math.round((j.ang.x - Math.PI / 2) / Math.PI) * Math.PI + Math.PI / 2 : null; if (q !== null) j.ang.x = damp(j.ang.x, q, 6, dt); g.rotation.set(j.ang.x, j.ang.y, j.ang.z); } BS.pose(g, j.tum > 1 && j.state === 'tumble' && Math.hypot(j.v.x, j.v.z) < 9 ? 'down' : 'flail', t + j.id, {}, dt); }
        else { g.position.set(j.p.x, j.p.y, j.p.z); g.rotation.set(0, j.yaw, 0); const sp = Math.hypot(j.v.x, j.v.z), ski = j.cab.F && j.cab.F.state === 'on' && j.cab.F.taut && sp > 12; if (ski) { g.rotation.y = Math.atan2(j.v.x, j.v.z); if (Math.random() < dt * 40) fx.spawn('puff', j.p.x, j.p.y + .2, j.p.z, rand(-2, 2), rand(1, 3), rand(-2, 2), .6, .5, pick(G.arena.dust)); } BS.pose(g, ski ? 'ski' : s.phase === 'over' && s.winner === j ? 'cheer' : 'run', t + j.id, { speed: clamp(sp / 9, 0, 1), aim: j.cab.F || (j.human && G.footT) }, dt); if (j.safe > 0 && j.state === 'foot') g.visible = (t * 14 | 0) % 2 === 0; else g.visible = true; }
      } if (j.rocket) g.visible = true;
    }
    const dseen = new Set(); for (const d of s.drums) { dseen.add(d.id); let m = drums.get(d.id); if (!m) { m = new T.Mesh(BS.drumGeo(), BS.mats.solid); m.castShadow = true; m.rotation.order = 'YXZ'; scene.add(m); drums.set(d.id, m); } m.position.set(d.p.x, d.p.y, d.p.z); const sp = Math.hypot(d.v.x, d.v.z); if (sp > .5) m.rotation.y = dampAng(m.rotation.y, Math.atan2(d.v.x, d.v.z), 6, dt); m.rotation.x = d.a * 1.5; m.rotation.z = damp(m.rotation.z, sp > 1.5 ? Math.PI / 2 : 0, 5, dt); } for (const [id, m] of drums) if (!dseen.has(id)) { m.removeFromParent(); drums.delete(id); }
    for (const w of G.arena.spin) w.rotation.z += dt * 1.1; fx.ropes(s.cables, t); fx.step(dt, (x, z) => G.arena.ground(x, z));
  }

  // ---- Camera -----------------------------------------------------------------------
  function camera(dt) {
    const s = G.sim, a = G.arena, want = v3, k = S.shake * (calm ? .25 : 1); let fov = 70, tx, ty, tz, stiff = 9;
    const portrait = innerWidth < innerHeight;
    if (G.screen === 'menu') { const t = G.t * .05 + 1, R = Math.min(a.hx, a.hz) * .62; want.set(Math.sin(t) * R, 17 + a.ground(Math.sin(t) * R, Math.cos(t) * R), Math.cos(t) * R); if (a.nodes) want.set(Math.sin(G.t * .07) * 60, 14, 92); tx = 0; ty = a.nodes ? 6 : 3; tz = a.nodes ? 0 : 0; if (a.nodes) { tx = want.x + 60; tz = 60; } stiff = 2; fov = 62; }
    else {
      let j = s.player; if (j.state === 'out' && j.outT > 1.7) { if (!G.spec || G.spec.state === 'out') G.spec = pick(s.alive); j = G.spec; } if (s.phase === 'over' && G.overT > 1.2 && s.winner) j = s.winner; const r = j.rocket, p = r ? r.p : j.p, mine = j === s.player;
      if (s.phase === 'over' && G.overT > 1.2) { const o = G.t * .5; want.set(p.x + Math.sin(o) * 9, p.y + 3.6, p.z + Math.cos(o) * 9); tx = p.x; ty = p.y + 1.4; tz = p.z; stiff = 4; eye.yaw = Math.atan2(tx - want.x, tz - want.z); }
      else if (r) { const sp = Math.hypot(r.v.x, r.v.z), va = sp > 5 ? Math.atan2(r.v.x, r.v.z) : r.yaw; eye.yaw = dampAng(eye.yaw, r.yaw + angDiff(r.yaw, va) * .5, r.swing > 0 ? 5.2 : 6.5, dt); eye.pitch = damp(eye.pitch, 0, 5, dt); const D = (portrait ? 10.5 : 8.6) + sp * .035, H = portrait ? 5 : 3.9; want.set(p.x - Math.sin(eye.yaw) * D, p.y + H, p.z - Math.cos(eye.yaw) * D); tx = p.x + Math.sin(eye.yaw) * 7; ty = p.y + .9 - r.pitch * 2; tz = p.z + Math.cos(eye.yaw) * 7; fov = 60 + sp * .32 + (r.boosting ? 9 : 0); stiff = 15; }
      else if (j.state === 'out') { want.copy(eye.p); tx = j.p.x; ty = j.p.y; tz = j.p.z; stiff = 1; fov = 60; }
      else { if (!mine) eye.yaw = dampAng(eye.yaw, j.yaw, 3, dt); const cp = Math.cos(eye.pitch), D = 5.4, sx = -Math.cos(eye.yaw), sz = Math.sin(eye.yaw), o = .9; want.set(p.x - Math.sin(eye.yaw) * D * cp + sx * o, p.y + 2.5 - Math.sin(eye.pitch) * D * .9, p.z - Math.cos(eye.yaw) * D * cp + sz * o); tx = want.x + Math.sin(eye.yaw) * 20 * cp; ty = p.y + 1.9 + Math.sin(eye.pitch) * 20; tz = want.z + Math.cos(eye.yaw) * 20 * cp; fov = 72; stiff = 20; }
      const dx = want.x - p.x, dz = want.z - p.z, d = Math.hypot(dx, dz) || 1; if (j.state !== 'out') { const c = a.cast(p.x, p.z, dx / d, dz / d, d, .05, p.y + 1); if (c < d - .3) { const u = Math.max(.25, (c - .3) / d); want.x = p.x + dx * u; want.z = p.z + dz * u; want.y += (1 - u) * 2.2; } }
    }
    want.y = Math.max(want.y, a.ground(want.x, want.z) + 1); if (eye.p.distanceTo(want) > 60) eye.p.copy(want); eye.p.x = damp(eye.p.x, want.x, stiff, dt); eye.p.y = damp(eye.p.y, want.y, stiff * .7, dt); eye.p.z = damp(eye.p.z, want.z, stiff, dt); eye.t.set(damp(eye.t.x, tx, stiff * 1.4, dt), damp(eye.t.y, ty, stiff * 1.2, dt), damp(eye.t.z, tz, stiff * 1.4, dt)); if (eye.t.distanceTo(v3.set(tx, ty, tz)) > 40) eye.t.set(tx, ty, tz);
    G.shake = Math.max(0, G.shake - dt * 1.7); const q = G.shake * G.shake * k; cam.position.copy(eye.p); cam.position.x += Math.sin(G.t * 71) * q * .7; cam.position.y += Math.sin(G.t * 83 + 1) * q * .55; cam.up.set(0, 1, 0); cam.lookAt(eye.t); const pr = G.sim.player?.rocket; cam.rotateZ(Math.sin(G.t * 67) * q * .05 + (pr && G.screen === 'play' && !calm ? -pr.roll * .09 : 0));
    eye.fov = damp(eye.fov, clamp(fov, 50, 104), 6, dt); cam.fov = eye.fov * (portrait ? 1.12 : 1); cam.updateProjectionMatrix(); cam.updateMatrixWorld(); G.look = Math.atan2(eye.t.x - eye.p.x, eye.t.z - eye.p.z); ear.x = eye.p.x; ear.z = eye.p.z; ear.yaw = G.look;
  }

  // ---- The picked rider, up close on the title screen ---------------------------------
  let hero = null; function setHero() { if (hero) hero.removeFromParent(); const st = BS.cast[S.rider]; hero = BS.makeRocket(st); hero.j = BS.makeRider(st); hero.j.position.set(0, -.14, -.38); hero.add(hero.j); cam.add(hero); }
  function heroFrame(dt) { hero.visible = G.screen === 'menu' && !document.body.classList.contains('sheet'); if (!hero.visible) return; const w = innerWidth, h = innerHeight, wide = w > h, t = G.t; hero.position.set(wide ? 1.65 + (w / h - 1.6) * .9 : .1, (wide ? -.75 : 2.75) + Math.sin(t * 1.7) * .1, wide ? -5.8 : -8.6); hero.rotation.set(-.12 + Math.sin(t * 1.3) * .05, -.95 + Math.sin(t * .6) * .22, .1 + Math.sin(t * 1.1) * .08); hero.flame.scale.set(1, 1, .8 + Math.random() * .3); BS.pose(hero.j, 'ride', t, { lean: Math.sin(t * .8) * .3, crouch: 0 }, dt); }

  // ---- Running order ------------------------------------------------------------------
  function sound() { if (!G.audio) { const C = window.AudioContext || window.webkitAudioContext; if (!C) return; G.audio = new BS.Audio(new C()); vol(); } G.audio.c.resume?.(); }
  function vol() { if (!G.audio) return; G.audio.mus.gain.value = S.music; G.audio.fx.gain.value = S.sfx; }
  function show(id) { for (const e of document.querySelectorAll('.panel')) e.hidden = e.id !== id; document.body.classList.toggle('sheet', id === 'how' || id === 'opts'); }
  function menu() { G.screen = 'menu'; G.paused = false; G.input.playing = false; G.input.unlock(); document.body.className = 'menu'; G.hud.st = null; load(S.arena, 'elimination', true); show('menu'); paint(); if (G.audio) { G.audio.rate = 1; G.audio.song(0); G.audio.engine(false, 0, 0, 0); } }
  function start() { sound(); const A = BS.arenas[S.arena]; if (!A.modes.includes(S.mode)) S.mode = A.modes[0]; BS.save(); G.screen = 'play'; G.paused = false; G.spec = null; document.body.className = 'play' + (G.input.kind === 'touch' ? ' touch' : '') + (S.mode === 'race' ? ' race' : ''); G.hud.st = null; show(null); G.input.playing = true; G.input.flush(); load(S.arena, S.mode, false); G.input.lock(); if (G.audio) { G.audio.rate = 1; G.audio.song(G.arena.song); } G.hud.banner(G.arena.name, S.mode === 'race' ? 'Street race' : `${G.sim.jockeys.length} riders. One stays.`, 1500); }
  function pause(v) { if (G.screen !== 'play' || G.paused === v) return; G.paused = v; G.input.playing = !v; if (v) { G.input.unlock(); show('pause'); G.audio?.engine(false, 0, 0, 0); G.audio?.c.suspend(); } else { show(null); G.audio?.c.resume(); G.input.flush(); G.input.lock(); } }
  function results() {
    G.screen = 'results'; document.body.classList.add('done'); G.input.playing = false; G.input.unlock(); const s = G.sim, me = s.player, race = s.mode === 'race', order = s.standing(), place = order.indexOf(me) + 1; $('resT').textContent = place === 1 ? (race ? 'First home' : 'Last one in') : `${BS.th(place)} of ${order.length}`; $('resS').textContent = place === 1 ? (race ? 'Nobody saw anything but your exhaust.' : 'Everyone else is still coming down.') : `${s.winner.name} takes it.`;
    const tb = $('resB'); tb.textContent = ''; const rows = order.slice(0, 6); if (!rows.includes(me)) rows[5] = me; for (const j of rows) { const tr = document.createElement('tr'); if (j === me) tr.className = 'me'; for (const v of [order.indexOf(j) + 1, j === me ? `${j.name} (you)` : j.name, race ? (j.time ? j.time.toFixed(1) + ' s' : 'still out there') : j.kos, j.yanks]) { const td = document.createElement('td'); td.textContent = v; tr.append(td); } tb.append(tr); } $('resK').textContent = race ? 'Time' : 'Knockouts'; show('results'); $('again').focus();
  }
  function paint() {
    const A = BS.arenas[S.arena]; for (const b of document.querySelectorAll('[data-arena]')) b.setAttribute('aria-pressed', b.dataset.arena === S.arena); if (!A.modes.includes(S.mode)) S.mode = A.modes[0]; for (const b of document.querySelectorAll('[data-mode]')) { b.setAttribute('aria-pressed', b.dataset.mode === S.mode); b.disabled = !A.modes.includes(b.dataset.mode); } for (const b of document.querySelectorAll('[data-skill]')) b.setAttribute('aria-pressed', +b.dataset.skill === S.skill); $('who').textContent = BS.cast[S.rider].name; for (const i of ['music', 'sfx', 'shake', 'sens']) $(i).value = S[i]; BS.save();
  }
  const ui = () => { sound(); G.audio?.sfx('ui'); if (G.audio && !G.audio.on) G.audio.song(0); };
  for (const b of document.querySelectorAll('[data-arena]')) b.onclick = () => { ui(); if (S.arena !== b.dataset.arena) { S.arena = b.dataset.arena; S.mode = BS.arenas[S.arena].modes[0]; load(S.arena, 'elimination', true); } paint(); };
  for (const b of document.querySelectorAll('[data-mode]')) b.onclick = () => { ui(); S.mode = b.dataset.mode; paint(); }; for (const b of document.querySelectorAll('[data-skill]')) b.onclick = () => { ui(); S.skill = +b.dataset.skill; paint(); };
  const rider = d => { ui(); S.rider = (S.rider + d + 8) % 8; setHero(); paint(); }; $('prev').onclick = () => rider(-1); $('next').onclick = () => rider(1);
  $('ride').onclick = start; $('again').onclick = start; $('resume').onclick = () => pause(false); $('restart').onclick = start; for (const b of document.querySelectorAll('.quit')) b.onclick = menu; for (const b of document.querySelectorAll('[data-open]')) b.onclick = () => { ui(); G.back = G.screen === 'play' ? 'pause' : 'menu'; show(b.dataset.open); }; for (const b of document.querySelectorAll('.back')) b.onclick = () => { ui(); show(G.back); };
  for (const i of ['music', 'sfx', 'shake', 'sens']) $(i).oninput = e => { S[i] = +e.target.value; vol(); BS.save(); }; $('watch').onclick = () => { $('gone').hidden = true; }; $('redo').onclick = start; $('halt').onclick = () => pause(true);
  $('ride').addEventListener('touchstart', () => { G.input.kind = 'touch'; }, { passive: true }); $('again').addEventListener('touchstart', () => { G.input.kind = 'touch'; }, { passive: true });
  G.input.onkey = c => { if (c === 'Escape' || c === 'KeyP') { if (G.screen === 'play') { if (!$('pause').hidden || !G.paused) pause(!G.paused); else show('pause'); } else if (G.screen === 'menu' && $('menu').hidden) show('menu'); } if (c === 'KeyR' && G.screen === 'play' && G.sim.player.state === 'out') start(); if (c === 'KeyF' && G.screen === 'play') { const d = document.documentElement; (document.fullscreenElement ? document.exitFullscreen() : d.requestFullscreen?.())?.catch?.(() => {}); } };
  G.input.onpad = () => { if (G.screen === 'menu') start(); else if (G.screen === 'results') start(); }; G.input.onunlock = () => { if (G.screen === 'play' && G.sim.player.state !== 'out') pause(true); }; document.addEventListener('visibilitychange', () => { if (document.hidden) { if (G.screen === 'play') pause(true); else G.audio?.c.suspend(); } else if (!G.paused) G.audio?.c.resume(); });

  function frame(dt) {
    G.input.poll(); if (G.paused) { G.view.render(cam.position); return; }
    G.slow = Math.max(0, G.slow - dt); const sd = dt * (G.slow > 0 && G.screen === 'play' ? .34 : 1); G.t += dt; BS.shared.uTime.value = G.t; G.cheer = Math.max(0, (G.cheer || 0) - dt * .6); BS.shared.uCheer.value = Math.min(1, G.cheer); const s = G.sim, me = s.player;
    if (me && G.screen === 'play') { if (me.state === 'foot' && G.footT) me.ctl.tgt = G.footT; else me.ctl.tgt = null; G.input.drive(me, eye, dt, S.sens); } else { if (me) { me.ctl = { steer: 0, thr: -.2, mx: 0, mz: 0 }; } G.input.flush(); }
    const n = sd > 1 / 45 ? Math.min(4, Math.ceil(sd * 60)) : 1; for (let i = 0; i < n; i++) s.step(Math.min(sd / n, 1 / 40)); if (G.screen === 'menu' && s.phase === 'over' && s.t > 5) load(S.arena, 'elimination', true);
    camera(dt); sync(sd); heroFrame(dt); if (G.overT > 0) { G.overT += dt; if (G.overT > 3.4 && G.screen === 'play') results(); }
    const U = G.view.post.uniforms, r = me?.rocket, sp = r ? Math.hypot(r.v.x, r.v.z) : 0; U.uSpeed.value = damp(U.uSpeed.value, calm ? 0 : r && G.screen === 'play' ? clamp((sp - 38) / 14, 0, 1) : 0, 7, dt); G.flash = Math.max(0, G.flash - dt * 1.6); U.uFlash.value = G.flash; U.uFlashC.value.set('#ff3b30'); U.uGrey.value = damp(U.uGrey.value, me && me.state === 'out' && s.phase !== 'over' ? .28 : 0, 4, dt);
    if (G.screen === 'play') G.hud.draw(s, cam, dt, G); else G.hud.clear(); const out = G.screen === 'play' && me?.state === 'out' && me.outT > 1.7 && s.phase !== 'over'; if (out && !G.sawOut) { G.sawOut = true; $('goneT').textContent = `Out. ${BS.th(me.place)} of ${s.jockeys.length}`; $('gone').hidden = false; G.input.unlock(); } if (!out) $('gone').hidden = true; else if (!G.sawOut) $('gone').hidden = false;
    if (G.audio) { G.audio.tick(); const m = G.screen === 'menu' ? 'menu' : !me ? 'ride' : me.state === 'out' ? 'out' : me.rocket ? 'ride' : 'foot'; G.audio.mood(s.phase === 'over' ? 'ride' : m, dt); const c = r && (me.cab.L || me.cab.R); G.audio.engine(G.screen !== 'menu' && !!r && s.phase !== 'over', clamp(sp / 45, 0, 1.2), r?.boosting ? 1 : 0, c && c.taut ? 1 : 0); }
    G.view.render(me && G.screen !== 'menu' ? (r ? r.p : me.p) : { x: eye.t.x, z: eye.t.z }); G.view.pace(dt);
  }
  G.frame = frame; G.start = start; G.menu = menu; G.eye = eye; G.load = load;
  let last = 0; function loop(now) { requestAnimationFrame(loop); if (G.manual) return; const dt = Math.min((now - last) / 1000, .1); last = now; if (dt > 0) frame(dt); }
  Promise.race([document.fonts?.load('40px Shrikhand') || 0, new Promise(r => setTimeout(r, 1500))]).catch(() => {}).then(() => { setHero(); menu(); document.documentElement.classList.add('ready'); requestAnimationFrame(loop); });
})();
