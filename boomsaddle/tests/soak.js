// Runs whole matches with bots and no graphics: node tests/soak.js [matches] [arena or mode]
const fs = require('fs'), path = require('path'), vm = require('vm'), root = path.join(__dirname, '..');
const ctx2d = new Proxy({}, { get: (t, k) => k in t ? t[k] : k === 'measureText' ? () => ({ width: 10 }) : () => {}, set: (t, k, v) => (t[k] = v, true) });
global.window = global; global.self = global; global.localStorage = { getItem: () => null, setItem() {} };
global.document = { createElement: () => ({ getContext: () => ctx2d, width: 1, height: 1 }), createElementNS: () => ({ style: {} }) };
for (const f of ['vendor/three.min.js', 'js/core.js', 'js/render.js', 'js/kit.js', 'js/arenas.js', 'js/sim.js', 'js/ball.js']) vm.runInThisContext(fs.readFileSync(path.join(root, f), 'utf8'), { filename: f });
const N = +process.argv[2] || 3; let bad = 0;
for (const [id, mode] of [['drivein', 'elimination'], ['neon', 'elimination'], ['neon', 'race'], ['basin', 'elimination'], ['drivein', 'ball']].filter(q => !process.argv[3] || q.join('/').includes(process.argv[3]))) for (let m = 0; m < N; m++) {
  const arena = BS.arenas[id].build(mode), ev = {}, why = {}; const sim = new BS.Sim(arena, { mode, skill: m % 3, attract: true, emit: (k, d) => { ev[k] = (ev[k] || 0) + 1; if (k === 'out' || k === 'unseat') why[d.why] = (why[d.why] || 0) + (k === 'out' ? 0 : 1), k === 'out' && (why['out:' + d.why] = (why['out:' + d.why] || 0) + 1); } });
  sim.phase = 'play'; const T0 = Date.now(); let ticks = 0;
  while (sim.phase !== 'over' && sim.t < 420) { sim.step(1 / 60); ticks++; for (const q of [...sim.jockeys.filter(j => j.state !== 'out'), ...sim.rockets, ...sim.drums, ...(sim.ball ? [sim.ball] : [])]) { if (!isFinite(q.p.x + q.p.y + q.p.z + q.v.x + q.v.z)) { console.log('NaN', id, mode, q.state, sim.t); bad++; sim.phase = 'over'; break; } if (Math.abs(q.p.x) > arena.hx + 3 || Math.abs(q.p.z) > arena.hz + 3) { console.log('escaped', id, q.p); bad++; sim.phase = 'over'; break; } } }
  if (sim.t >= 420) { bad++; console.log('no result in time'); }
  console.log(`${id}/${mode} skill ${m % 3}: ${sim.t.toFixed(0)}s, ${((Date.now() - T0) / ticks).toFixed(2)}ms/tick, winner ${sim.winner?.name}${sim.ball ? ' ' + sim.score.join('-') + (sim.golden ? ' golden goal' : '') : ''}`, JSON.stringify(ev), JSON.stringify(why));
}
process.exit(bad ? 1 : 0);
