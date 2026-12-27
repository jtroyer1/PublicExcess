'use strict';
// Keyboard + mouse, gamepad and touch, folded into one set of intentions.
(() => {
  const K = { up: ['KeyW', 'ArrowUp'], down: ['KeyS', 'ArrowDown'], left: ['KeyA', 'ArrowLeft'], right: ['KeyD', 'ArrowRight'], L: ['KeyQ', 'KeyZ'], R: ['KeyE', 'KeyX'], boost: ['ShiftLeft', 'ShiftRight'], act: ['Space'] };
  class Input {
    constructor(canvas) {
      this.canvas = canvas; this.keys = new Set(); this.mouse = [false, false, false]; this.dx = 0; this.dy = 0; this.edge = new Set(); this.locked = false; this.mx = 0; this.my = 0; this.playing = false; this.kind = 'keys'; this.pad = { b: [] }; this.stick = { x: 0, y: 0 }; this.tb = {}; this.line = { L: 0, R: 0 }; this.btn = { L: document.querySelector('#pads .l'), R: document.querySelector('#pads .r') };
      const typing = e => /INPUT|SELECT|TEXTAREA/.test(e.target.tagName);
      addEventListener('keydown', e => { if (typing(e) && e.code !== 'Escape') return; if (this.playing && (e.code === 'Space' || e.code.startsWith('Arrow') || e.code === 'Tab')) e.preventDefault(); if (e.repeat) return; this.kind = 'keys'; this.keys.add(e.code); for (const k in K) if (K[k].includes(e.code)) this.edge.add(k); this.onkey?.(e.code, e); });
      addEventListener('keyup', e => this.keys.delete(e.code)); addEventListener('blur', () => { this.keys.clear(); this.mouse.fill(false); this.onblur?.(); });
      canvas.addEventListener('mousedown', e => { if (!this.playing) return; this.kind = 'keys'; this.mouse[e.button] = true; this.edge.add('m' + e.button); if (!this.locked) this.lock(); }); addEventListener('mouseup', e => { this.mouse[e.button] = false; });
      addEventListener('mousemove', e => { if (this.locked) { this.dx += e.movementX; this.dy += e.movementY; } this.mx = e.clientX / innerWidth * 2 - 1; this.my = e.clientY / innerHeight * 2 - 1; });
      canvas.addEventListener('wheel', e => { if (this.playing) { e.preventDefault(); this.onwheel?.(Math.sign(e.deltaY)); } }, { passive: false });
      addEventListener('contextmenu', e => { if (this.playing) e.preventDefault(); });
      document.addEventListener('pointerlockchange', () => { const was = this.locked; this.locked = document.pointerLockElement === canvas; if (was && !this.locked) this.onunlock?.(); });
      this.touch(canvas);
    }
    lock() { if (this.kind === 'touch' || !this.canvas.requestPointerLock) return; try { const p = this.canvas.requestPointerLock(); p?.catch?.(() => {}); } catch (e) { /* the frame may not allow it; edge-turning covers for it */ } }
    unlock() { if (document.pointerLockElement) document.exitPointerLock(); }
    touch(cv) {
      const el = document.getElementById('stick'), nub = el.firstElementChild; let sid = null, lid = null, ox = 0, oy = 0, lx = 0, ly = 0;
      cv.addEventListener('touchstart', e => { if (!this.playing) return; e.preventDefault(); this.kind = 'touch'; document.body.classList.add('touch'); for (const t of e.changedTouches) { if (t.clientX < innerWidth * .45 && sid === null) { sid = t.identifier; ox = t.clientX; oy = t.clientY; el.style.cssText = `left:${ox}px;top:${oy}px;opacity:1`; } else if (lid === null) { lid = t.identifier; lx = t.clientX; ly = t.clientY; } } }, { passive: false });
      cv.addEventListener('touchmove', e => { e.preventDefault(); for (const t of e.changedTouches) { if (t.identifier === sid) { const x = t.clientX - ox, y = t.clientY - oy, d = Math.hypot(x, y) || 1, m = Math.min(d, 52); this.stick.x = x / d * m / 52; this.stick.y = y / d * m / 52; nub.style.transform = `translate(${x / d * m}px,${y / d * m}px)`; } else if (t.identifier === lid) { this.dx += (t.clientX - lx) * 2.2; this.dy += (t.clientY - ly) * 1.6; lx = t.clientX; ly = t.clientY; } } }, { passive: false });
      const end = e => { for (const t of e.changedTouches) { if (t.identifier === sid) { sid = null; this.stick.x = this.stick.y = 0; nub.style.transform = ''; el.style.opacity = 0; } if (t.identifier === lid) lid = null; } }; cv.addEventListener('touchend', end); cv.addEventListener('touchcancel', end);
      for (const b of document.querySelectorAll('#pads button')) { const k = b.dataset.k; b.addEventListener('touchstart', e => { e.preventDefault(); this.kind = 'touch'; this.tb[k] = true; this.edge.add(k); b.classList.add('on'); }, { passive: false }); for (const n of ['touchend', 'touchcancel']) b.addEventListener(n, e => { e.preventDefault(); this.tb[k] = false; b.classList.remove('on'); }); }
    }
    down(k) { return K[k].some(c => this.keys.has(c)) || !!this.tb[k]; }
    poll() {
      const g = [...(navigator.getGamepads?.() || [])].find(q => q && q.connected), was = this.pad.b; const dz = v => Math.abs(v) < .16 ? 0 : (v - Math.sign(v) * .16) / .84;
      if (!g) { this.pad = { b: [] }; return; } const b = g.buttons.map(q => q.pressed || q.value > .35), a = g.axes; this.pad = { b, lx: dz(a[0] || 0), ly: dz(a[1] || 0), rx: dz(a[2] || 0), ry: dz(a[3] || 0), lt: g.buttons[6]?.value || 0, rt: g.buttons[7]?.value || 0 };
      const hit = i => b[i] && !was[i]; if (b.some(Boolean) || Math.abs(this.pad.lx) > .3) this.kind = 'pad'; if (hit(0)) this.edge.add('act'); if (hit(4)) this.edge.add('L'); if (hit(5)) this.edge.add('R'); if (hit(7)) this.edge.add('trig'); if (hit(9)) this.onkey?.('Escape'); if (hit(0) || hit(9)) this.onpad?.(hit(9) ? 'start' : 'a');
    }
    // Writes this frame's wishes into the rider's controls.
    drive(j, cam, dt, sens) {
      const c = j.ctl, P = this.pad, e = this.edge, x = (this.down('right') ? 1 : 0) - (this.down('left') ? 1 : 0) + (P.lx || 0) + this.stick.x, y = (this.down('up') ? 1 : 0) - (this.down('down') ? 1 : 0) - this.stick.y, cl = BS.clamp;
      const act = e.has('act'), foot = j.state === 'foot' || j.state === 'tumble';
      if (foot) {
        const edgeTurn = !this.locked && this.kind === 'keys'; cam.yaw -= this.dx * .0024 * sens + (P.rx || 0) * 2.9 * dt * sens + (edgeTurn ? Math.sign(this.mx) * Math.max(0, Math.abs(this.mx) - .25) * 3.4 * dt : 0); cam.pitch = cl(cam.pitch - this.dy * .0018 * sens - (P.ry || 0) * 1.6 * dt, -.45, .32);
        const fw = cl(y - (P.ly || 0), -1, 1), rt = cl(x, -1, 1), m = Math.max(1, Math.hypot(fw, rt)); c.mx = (Math.sin(cam.yaw) * fw - Math.cos(cam.yaw) * rt) / m; c.mz = (Math.cos(cam.yaw) * fw + Math.sin(cam.yaw) * rt) / m; if (this.kind === 'touch' && Math.abs(rt) > .2) cam.yaw -= rt * dt * 1.3;
        j.aim = cam.yaw; j.aimP = cam.pitch; if (j.state === 'foot' && (e.has('m0') || e.has('L') || e.has('R') || e.has('m2') || e.has('trig'))) c.fire = true; c.L = c.R = c.boost = false; j.was.L = j.was.R = true; this.line.L = this.line.R = 0;
      } else { c.steer = cl(x, -1, 1); c.thr = cl(y + (P.rt || 0) - (P.lt || 0), -1, 1); if (this.kind === 'touch') c.thr = cl(-this.stick.y * 1.4, -1, 1); c.boost = this.down('boost') || !!P.b[2] || !!P.b[1]; for (const [s, m] of [['L', 'm0'], ['R', 'm2']]) { c[s] = this.wire(j, s, e.has(s) || e.has(m), dt); } c.fire = false; }
      if (act) c.act = true; this.flush();
    }
    // A tap fires a line and it stays on by itself; tap again to let go. line: 0 idle, up to .4 waiting to fire, 1 out.
    wire(j, s, tap, dt) {
      const W = this.line, q = j.cab[s], out = !!q && q.state !== 'back'; if (tap) W[s] = W[s] > 0 ? 0 : .4; else if (out && W[s] > 0) W[s] = 1; else if (!out) W[s] = W[s] === 1 ? 0 : Math.max(0, W[s] - dt);
      this.btn[s]?.classList.toggle('lit', W[s] > 0); return W[s] === 1 || (W[s] > 0 && !q && j.cd[s] <= 0);
    }
    flush() { this.dx = this.dy = 0; this.edge.clear(); }
  }
  BS.Input = Input;
})();
