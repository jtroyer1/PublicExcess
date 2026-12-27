// Loads the game's own scripts into Node with just enough of a browser faked to build arenas and run matches.
const fs = require('fs'), path = require('path'), vm = require('vm'), root = path.join(__dirname, '..');
const ctx2d = new Proxy({}, { get: (t, k) => k in t ? t[k] : k === 'measureText' ? () => ({ width: 10 }) : () => {}, set: (t, k, v) => (t[k] = v, true) });
global.window = global; global.self = global; global.localStorage = { getItem: () => null, setItem() {} };
global.document = { createElement: () => ({ getContext: () => ctx2d, width: 1, height: 1 }), createElementNS: () => ({ style: {} }) };
const warn = console.warn; console.warn = () => {}; for (const f of ['vendor/three.min.js', 'js/core.js', 'js/render.js', 'js/kit.js', 'js/arenas.js', 'js/sim.js', 'js/ball.js']) vm.runInThisContext(fs.readFileSync(path.join(process.env.BOOM_ROOT || root, f), 'utf8'), { filename: f }); console.warn = warn;
module.exports = { MATCHES: [['drivein', 'elimination'], ['neon', 'elimination'], ['neon', 'race'], ['basin', 'elimination'], ['drivein', 'ball']] };
