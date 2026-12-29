// A courier with a map and no fear: plans over a walkability grid and drives the real controls.
import { B } from './sim.mjs';
const C = 1.6;
export function route(g, a, b, pad = 60) {
  const x0 = Math.min(a[0], b[0]) - pad, z0 = Math.min(a[2], b[2]) - pad, W = Math.ceil((Math.abs(a[0] - b[0]) + 2 * pad) / C), H = Math.ceil((Math.abs(a[2] - b[2]) + 2 * pad) / C);
  if (!(W > 0 && H > 0 && W * H < 160000)) return null;
  const free = new Int8Array(W * H).fill(-1), gy = new Float32Array(W * H);
const ok = (i, y0) => { if (free[i] < 0) { const x = x0 + (i % W) * C, z = z0 + ((i / W) | 0) * C, y = g.poke(12, x, y0, z); gy[i] = y; free[i] = y > -7.6 && g.poke(11, x, y + .55, z) < .01 && g.poke(11, x, y + 1.25, z) < .01 ? 1 : 0; } return free[i]; };
  const id = p => Math.round((p[0] - x0) / C) + Math.round((p[2] - z0) / C) * W, S = id(a), T = id(b), dist = new Float32Array(W * H).fill(1e9), from = new Int32Array(W * H).fill(-1), heap = [[0, S]]; dist[S] = 0; ok(S, a[1]); gy[S] = a[1]; free[S] = 1;
  const push = e => { heap.push(e); let i = heap.length - 1; while (i) { const p = (i - 1) >> 1; if (heap[p][0] <= heap[i][0]) break; [heap[p], heap[i]] = [heap[i], heap[p]]; i = p; } }, pop = () => { const r = heap[0], l = heap.pop(); if (heap.length) { heap[0] = l; let i = 0; for (;;) { let c = 2 * i + 1; if (c >= heap.length) break; if (c + 1 < heap.length && heap[c + 1][0] < heap[c][0]) c++; if (heap[c][0] >= heap[i][0]) break; [heap[c], heap[i]] = [heap[i], heap[c]]; i = c; } } return r; };
  let pops = 0; while (heap.length && pops++ < 30000) { const [, i] = pop(); if (i === T) break; const cx = i % W, cz = (i / W) | 0; for (let dx = -1; dx < 2; dx++) for (let dz = -1; dz < 2; dz++) { if (!dx && !dz) continue; const x = cx + dx, z = cz + dz; if (x < 0 || z < 0 || x >= W || z >= H) continue; const j = x + z * W; if (!(j === T || ok(j, gy[i])) || j !== T && Math.abs(gy[j] - gy[i]) > 1.6 || (dx && dz && (!ok(cx + dx + cz * W, gy[i]) || !ok(cx + (cz + dz) * W, gy[i])))) continue; if (j === T) gy[j] = gy[i]; const d = dist[i] + Math.hypot(dx, dz) * C; if (d < dist[j]) { dist[j] = d; from[j] = i; push([d + Math.hypot(x - T % W, z - ((T / W) | 0)) * C, j]); } } }
  if (from[T] < 0) return null; const out = []; for (let i = T; i >= 0; i = from[i]) out.push([x0 + (i % W) * C, gy[i], z0 + ((i / W) | 0) * C]); return out.reverse();
}
/** Walk to a point, replanning when blocked. Returns seconds taken, or -1 when stuck. */
export function walk(g, to, { near = 1, sprint = true, max = 100, each } = {}) {
  const t0 = g.t; let path = null, k = 0, last = g.pos, still = 0, plans = 0;
  while (g.t - t0 < max) {
    if (!path) { if (++plans > 3) break; path = route(g, g.pos, to); if (!path) { g.mx = g.my = 0; g.held = 0; return -2; } k = 0; still = 0; }
    const p = g.pos; if (Math.hypot(p[0] - to[0], p[2] - to[2]) < near) { g.mx = g.my = 0; g.held = 0; return g.t - t0; }
    while (k < path.length - 1 && Math.hypot(path[k][0] - p[0], path[k][2] - p[2]) < 1.3) k++;
    if (Math.hypot(path[k][0] - p[0], path[k][2] - p[2]) > 7 && path.length > 1) { path = null; continue; }
    const d = [path[k][0] - p[0], path[k][2] - p[2]]; g.yaw = Math.atan2(-d[0], -d[1]); g.my = 1; g.held = sprint && Math.hypot(p[0] - to[0], p[2] - to[2]) > 4 ? B.SPRINT : 0; g.step(6, still === 6 ? B.JUMP : 0); each?.();
    const q = g.pos; still = Math.hypot(q[0] - last[0], q[2] - last[2]) < .12 ? still + 1 : 0; last = q; if (still > 14) { g.my = -1; g.step(20); path = null; }
  }
  g.mx = g.my = 0; g.held = 0; return -1;
}
/** Take offer `i` from pickup to signature on foot. */
export function deliver(g, i = 0, log = () => {}) {
  if (!g.deed(10, i)) return 'offer refused'; const j = g.jobs()[0]; log('job', JSON.stringify(j)); const n0 = g.tell(3)[0];
  for (let trip = 0; trip < j.count * 2 && g.tell(3)[0] === n0; trip++) {
    const mine = g.parcels().filter(p => p.job === 0 && p.state !== 5); if (!mine.length) break; const p = mine[0]; const tw = walk(g, p.p, { near: 1.3 }); log('to parcel', tw.toFixed?.(1)); if (tw < 0) return (tw === -2 ? 'no walking route to pickup ' : 'stuck before pickup ') + g.pos + ' -> ' + p.p;
    g.step(20); for (let k = 0; k < 3 && g.hud[26] < 1; k++) { g.step(30, B.GRAB); g.draw(); } if (g.hud[26] < 1) return 'could not pick up ' + JSON.stringify(p);
    const s = g.stop(g.jobs()[0].to); const td = walk(g, [s.x, s.y, s.z], { near: 1.2 }); log('to door', td.toFixed?.(1), 'cond', g.parcels().map(q => q.cond.toFixed(2)).join()); if (td < 0) return td === -2 ? 'no walking route' : 'stuck on the way ' + g.pos; g.step(15, 0); g.draw(); g.step(5, B.USE); g.step(90);
  }
  return g.tell(3)[0] > n0 ? 'ok' : 'not finished';
}
