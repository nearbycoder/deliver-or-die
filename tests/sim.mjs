// Headless driver for the Blood core: the same calls the page makes, without a page.
import fs from 'node:fs';
const root = new URL('..', import.meta.url).pathname;
export const B = { JUMP: 1, SPRINT: 2, CROUCH: 4, GRAB: 8, THROW: 16, USE: 32, GRAPPLE: 64, TRICK: 128, STOW: 256, HORN: 512, RESET: 1024, REPAIR: 2048, AIM: 4096 };
export async function boot({ seed = 7, scene = 0 } = {}) {
  const mod = await WebAssembly.compile(fs.readFileSync(root + 'assets/generated/core.wasm'));
  const need = WebAssembly.Module.imports(mod); if (need.length) throw new Error('unexpected imports ' + JSON.stringify(need));
  const x = (await WebAssembly.instantiate(mod, {})).exports; x.__wasm_call_ctors?.();
  const size = x.dd_size(), w = x.blood_alloc(size, 16) >>> 0; new Uint8Array(x.memory.buffer, w, size).fill(0);
  const guard = f => (...a) => { try { return f(...a); } catch (e) { const p = x.__blood_last_trap_ptr?.() >>> 0; let m = ''; if (p) { const u = new Uint8Array(x.memory.buffer); for (let i = p; u[i] && i < p + 400; i++) m += String.fromCharCode(u[i]); } throw new Error(`${e.message}: ${m}`); } };
  const X = Object.fromEntries(Object.entries(x).map(([k, v]) => [k, typeof v === 'function' ? guard(v) : v]));
  X.dd_init(w, seed, scene);
  const g = {
    x: X, w, size, t: 0, notes: [], sounds: [], held: 0, mx: 0, my: 0, yaw: 0, pitch: -0.2,
    f: (o, n) => new Float32Array(x.memory.buffer, w + o, n), u: (o, n) => new Uint32Array(x.memory.buffer, w + o, n), get tape() { return new Float64Array(x.memory.buffer, w + 2864, 3000); }, get hud() { return new Float32Array(x.memory.buffer, w + 32, 128); },
    step(n = 1, press = 0) {
      for (let i = 0; i < n; i++) {
        const f = g.f(0, 8), u = g.u(0, 8); f[0] = g.mx; f[1] = g.my; f[2] = g.yaw; f[3] = g.pitch; u[4] = g.held; u[5] = i ? 0 : press; f[6] = 1; u[7] = 0; X.dd_step(w); g.t += 1 / 60;
        const c = g.u(544, 4); for (let k = 0; k < c[2]; k++) { const nu = g.u(2096 + k * 16, 2), nf = g.f(2096 + k * 16 + 8, 2); g.notes.push({ t: +g.t.toFixed(2), kind: nu[0], id: nu[1], a: nf[0], b: nf[1] }); } for (let k = 0; k < c[1]; k++) g.sounds.push(g.u(560 + k * 24, 1)[0]); c[1] = c[2] = 0;
      }
      return g;
    },
    draw(a = 1, dt = 1 / 60) { X.dd_draw(w, a, dt); return g.u(544, 1)[0]; }, tell(k) { const n = X.dd_tell(w, k); return Array.from(g.tape.slice(0, n)); }, deed: (a, b = 0, c = 0) => X.dd_deed(w, a, b, c), poke: (k, a = 0, b = 0, c = 0) => X.dd_poke(w, k, a, b, c),
    get pos() { const h = g.draw() && g.hud; return [h[46], h[47], h[48]]; },
    stop: i => ({ x: g.poke(7, i, 0), y: g.poke(7, i, 1), z: g.poke(7, i, 2), kind: g.poke(7, i, 3), zone: g.poke(7, i, 4) }),
    jobs(k = 2) { const r = g.tell(k), o = []; for (let i = 0; i < r.length; i += 28) o.push({ live: r[i], scene: r[i + 1], twist: r[i + 2], pack: r[i + 3], count: r[i + 4], client: r[i + 5], from: r[i + 6], to: r[i + 7], drops: r[i + 8], picked: r[i + 12], done: r[i + 13], mode: r[i + 14], pay: r[i + 16], limit: r[i + 17], dist: r[i + 18], clock: r[i + 20], a: r.slice(i + 21, i + 24), b: r.slice(i + 24, i + 27) }); return o; },
    parcels() { const r = g.tell(11), o = []; for (let i = 0; i < r.length; i += 15) o.push({ i: r[i], pack: r[i + 1], state: r[i + 2], job: r[i + 3], drop: r[i + 4], cond: r[i + 5], temp: r[i + 6], fill: r[i + 7], wet: r[i + 8], kg: r[i + 9], p: r.slice(i + 10, i + 13), hit: r[i + 13], up: r[i + 14] }); return o; },
    results() { const r = g.tell(3), o = []; for (let i = 0; i < Math.min(24, r[0]); i++) { const q = r.slice(1 + i * 18, 19 + i * 18); o.push({ stars: q[4], line: q[5], kind: q[6], flags: q[7], pay: q[9], tip: q[10], style: q[11], cond: q[12], time: q[15], limit: q[16] }); } return o; },
  };
  return g;
}
