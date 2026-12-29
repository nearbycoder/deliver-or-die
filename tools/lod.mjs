// Models for across the street and for the far end of it, made from the full ones. City models are built
// from many separate parts, so each part is judged by its shape first: rods, slats and bricks become plain
// boxes turned the way they lie, posts and tanks become few-sided prisms, leaves are thinned and the rest
// made larger. Everything else (faces, car bodies, cloth) is folded together edge by edge, cheapest first.
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], len = a => Math.hypot(a[0], a[1], a[2]), unit = a => { const l = len(a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; };
/** Main directions of a symmetric 3x3 matrix, by Jacobi rotation. */
function axes(m) {
  const v = [[1, 0, 0], [0, 1, 0], [0, 0, 1]];
  for (let n = 0; n < 24; n++) { let p = 0, q = 1; for (const [i, j] of [[0, 2], [1, 2]]) if (Math.abs(m[i][j]) > Math.abs(m[p][q])) [p, q] = [i, j]; if (Math.abs(m[p][q]) < 1e-14) break; const t = 0.5 * Math.atan2(2 * m[p][q], m[q][q] - m[p][p]), c = Math.cos(t), s = Math.sin(t); for (let k = 0; k < 3; k++) { const a = m[k][p], b = m[k][q]; m[k][p] = c * a - s * b; m[k][q] = s * a + c * b; } for (let k = 0; k < 3; k++) { const a = m[p][k], b = m[q][k]; m[p][k] = c * a - s * b; m[q][k] = s * a + c * b; } for (let k = 0; k < 3; k++) { const a = v[k][p], b = v[k][q]; v[k][p] = c * a - s * b; v[k][q] = s * a + c * b; } }
  return [0, 1, 2].map(k => [v[0][k], v[1][k], v[2][k]]);
}
/** Split a mesh into connected parts of one material. P, N, T, I as read from the GLB. */
function parts({ P, N, T, I }) {
  const spot = new Map(), at = new Uint32Array(P.length / 3), up = []; const find = x => { while (up[x] !== x) x = up[x] = up[up[x]]; return x; };
  for (let k = 0; k < at.length; k++) { const key = `${Math.round(P[k * 3] * 2e4)},${Math.round(P[k * 3 + 1] * 2e4)},${Math.round(P[k * 3 + 2] * 2e4)},${Math.floor(T[k * 2])}`; let id = spot.get(key); if (id === undefined) { id = up.length; up.push(id); spot.set(key, id); } at[k] = id; }
  for (let k = 0; k < I.length; k += 3) { const a = find(at[I[k]]); up[find(at[I[k + 1]])] = a; up[find(at[I[k + 2]])] = find(a); }
  const by = new Map(); for (let k = 0; k < I.length; k += 3) { const r = find(at[I[k]]); let l = by.get(r); if (!l) by.set(r, l = []); l.push(I[k], I[k + 1], I[k + 2]); }
  return [...by.values()].map(ix => { let area = 0, vol = 0; const c = [0, 0, 0], o = [0, 1, 2].map(a => P[ix[0] * 3 + a]); for (let k = 0; k < ix.length; k += 3) { const [a, b, d] = [0, 1, 2].map(j => { const i = ix[k + j] * 3; return [P[i], P[i + 1], P[i + 2]]; }), s = len(cross(sub(b, a), sub(d, a))) / 2; area += s; vol += dot(sub(a, o), cross(sub(b, o), sub(d, o))) / 6; for (let j = 0; j < 3; j++) c[j] += s * (a[j] + b[j] + d[j]) / 3; } const w = 1 / Math.max(area, 1e-12); return { ix, area, c: c.map(x => x * w), vol: Math.abs(vol) }; });
}

/** Fold edges, least visible change first (quadric error), until `want` triangles are left. */
function fold({ P, N, T }, ix, want, size) {
  const spot = new Map(), at = [], V = [], corner = [], tri = [], of = [];
  for (const i of ix) { const key = `${Math.round(P[i * 3] * 2e4)},${Math.round(P[i * 3 + 1] * 2e4)},${Math.round(P[i * 3 + 2] * 2e4)}`; let v = spot.get(key); if (v === undefined) { spot.set(key, v = V.length); V.push([P[i * 3], P[i * 3 + 1], P[i * 3 + 2]]); of.push(new Set()); } at.push(v); }
  const Q = V.map(() => new Float64Array(10)), slot = i => Math.floor(T[i * 2]);
  const plane = (q, n, p, w) => { const d = -dot(n, p), v = [n[0], n[1], n[2], d]; let k = 0; for (let a = 0; a < 4; a++) for (let b = a; b < 4; b++) q[k++] += w * v[a] * v[b]; };
  const err = (q, [x, y, z]) => q[0] * x * x + 2 * q[1] * x * y + 2 * q[2] * x * z + 2 * q[3] * x + q[4] * y * y + 2 * q[5] * y * z + 2 * q[6] * y + q[7] * z * z + 2 * q[8] * z + q[9];
  const edges = new Map(); let live = 0;
  for (let k = 0; k < ix.length; k += 3) { const t = [at[k], at[k + 1], at[k + 2]]; if (t[0] === t[1] || t[1] === t[2] || t[0] === t[2]) continue; const g = cross(sub(V[t[1]], V[t[0]]), sub(V[t[2]], V[t[0]])), l = len(g); if (l < 1e-13) continue; const n = unit(g), id = tri.length; tri.push(t); corner.push([ix[k], ix[k + 1], ix[k + 2]]); live++;
    for (let j = 0; j < 3; j++) { of[t[j]].add(id); plane(Q[t[j]], n, V[t[0]], l / 6); const a = t[j], b = t[(j + 1) % 3], key = a < b ? a + ',' + b : b + ',' + a, e = edges.get(key); if (e) { e.n++; e.mixed ||= e.slot !== slot(ix[k]); } else edges.set(key, { a, b, n: 1, nrm: n, slot: slot(ix[k]), mixed: false }); } }
  // Open edges and lines between two materials are held in place by a wall standing on them.
  for (const e of edges.values()) if (e.n === 1 || e.mixed) { const d = sub(V[e.b], V[e.a]), l = len(d), w = unit(cross(d, e.nrm)); plane(Q[e.a], w, V[e.a], l * l * 0.6); plane(Q[e.b], w, V[e.a], l * l * 0.6); }
  const heap = [], age = new Uint32Array(V.length), up = x => { let i = heap.push(x) - 1; while (i) { const p = (i - 1) >> 1; if (heap[p][0] <= x[0]) break; heap[i] = heap[p]; i = p; } heap[i] = x; };
  const pop = () => { const top = heap[0], x = heap.pop(); if (heap.length) { let i = 0; for (;;) { let c = i * 2 + 1; if (c >= heap.length) break; if (c + 1 < heap.length && heap[c + 1][0] < heap[c][0]) c++; if (heap[c][0] >= x[0]) break; heap[i] = heap[c]; i = c; } heap[i] = x; } return top; };
  const q = new Float64Array(10), offer = (a, b) => { for (let k = 0; k < 10; k++) q[k] = Q[a][k] + Q[b][k]; const l = len(sub(V[a], V[b])), x = Math.max(0, err(q, V[b])), y = Math.max(0, err(q, V[a])), s = l * l * size * size * 1e-7; up(x <= y ? [x + s, a, b, age[a], age[b]] : [y + s, b, a, age[b], age[a]]); };
  const tiny = size * size * 2e-5;
  for (const strict of [true, false]) {
    if (live <= want) break; heap.length = 0; const seen = new Set(); tri.forEach(t => { if (t) for (let j = 0; j < 3; j++) { const a = t[j], b = t[(j + 1) % 3], key = a < b ? a * 1e6 + b : b * 1e6 + a; if (!seen.has(key)) { seen.add(key); offer(a, b); } } });
    while (live > want && heap.length) {
      const [, a, b, x, y] = pop(); if (age[a] !== x || age[b] !== y) continue; let ok = true;
      if (strict) for (const id of of[a]) { const t = tri[id]; if (t.includes(b)) continue; const g = cross(sub(V[t[1]], V[t[0]]), sub(V[t[2]], V[t[0]])), m = t.map(v => V[v === a ? b : v]), h = cross(sub(m[1], m[0]), sub(m[2], m[0])); if (len(g) > tiny && dot(g, h) < 0.25 * len(g) * len(h)) { ok = false; break; } }
      if (!ok) continue; const there = []; for (const id of of[b]) { const c = corner[id][tri[id].indexOf(b)]; if (!there.includes(c)) there.push(c); }
      for (const id of of[a]) { const t = tri[id]; if (t.includes(b)) { for (const v of t) if (v !== a) of[v].delete(id); tri[id] = null; live--; continue; } const j = t.indexOf(a), c = corner[id][j]; let best = -2, pick = c; for (const o of there) if (slot(o) === slot(c)) { const d = N[o * 3] * N[c * 3] + N[o * 3 + 1] * N[c * 3 + 1] + N[o * 3 + 2] * N[c * 3 + 2]; if (d > best) { best = d; pick = o; } } corner[id][j] = best > 0.3 ? pick : c; t[j] = b; of[b].add(id); }
      of[a].clear(); age[a]++; age[b]++; for (let k = 0; k < 10; k++) Q[b][k] += Q[a][k]; const near = new Set(); for (const id of of[b]) for (const v of tri[id]) if (v !== b) near.add(v); for (const v of near) offer(b, v);
    }
  }
  return tri.flatMap((t, i) => t ? [t.map((v, j) => [V[v], corner[i][j]])] : []);
}
/** The plainest stand-in: one box round the whole model, in its main colour. */
export function crate({ P }) {
  const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], out = { P: [], N: [], T: [], I: [] }; P.forEach((x, k) => { lo[k % 3] = Math.min(lo[k % 3], x); hi[k % 3] = Math.max(hi[k % 3], x); });
  for (let a = 0; a < 3; a++) for (const s of [0, 1]) { const b = (a + 1) % 3, c = (a + 2) % 3, at = out.P.length / 3; for (const [x, y] of [[0, 0], [1, 0], [1, 1], [0, 1]]) { const p = [0, 0, 0], n = [0, 0, 0]; p[a] = s ? hi[a] : lo[a]; p[b] = x ? hi[b] : lo[b]; p[c] = y ? hi[c] : lo[c]; n[a] = s * 2 - 1; out.P.push(...p); out.N.push(...n); out.T.push(0.5, 1 - 235.5); } out.I.push(at, at + 1, at + 2, at, at + 2, at + 3); }
  return { P: Float32Array.from(out.P), N: Float32Array.from(out.N), T: Float32Array.from(out.T), I: Uint32Array.from(out.I) };
}
/** A tree a few pixels tall: a lumpy crown, or a stack of cones, as big as its leaves reach, on a plain trunk. */
export function crown({ P, T }, pointed) {
  const out = { P: [], N: [], T: [], I: [] }, leaf = [], wood = []; for (let k = 0; k < P.length / 3; k++) (Math.floor(T[k * 2]) <= 1 ? leaf : wood).push([P[k * 3], P[k * 3 + 1], P[k * 3 + 2]]);
  const at = (l, a, q) => { const x = l.map(p => p[a]).sort((m, n) => m - n); return x[Math.floor((x.length - 1) * q)]; }, lo = [0, 1, 2].map(a => at(leaf, a, 0.02)), hi = [0, 1, 2].map(a => at(leaf, a, 0.98)), c = lo.map((x, a) => (x + hi[a]) / 2), h = lo.map((x, a) => (hi[a] - x) / 2);
  const put = (p, n, ao, slot) => { out.P.push(...p); out.N.push(...n); out.T.push(slot + 0.5, 1 - (ao + 0.5)); return out.P.length / 3 - 1; }, tri = (a, b, d) => out.I.push(a, b, d), jag = k => { const x = Math.sin(k * 12.9898) * 43758.5453; return x - Math.floor(x); }, S = 7;
  if (pointed) for (let t = 0; t < 4; t++) { const y0 = lo[1] + h[1] * 2 * t * 0.23, y1 = Math.min(hi[1], y0 + h[1] * 2 * 0.42), r = h[0] * (1 - t * 0.235), top = put([c[0], t === 3 ? hi[1] : y1, c[2]], [0, 1, 0], 235, t & 1), ring = [...Array(S)].map((_, k) => { const a = (k + t * 0.5) / S * Math.PI * 2, w = r * (0.86 + 0.26 * jag(k + t * 9)); return put([c[0] + Math.cos(a) * w, y0, c[2] + Math.sin(a) * w], unit([Math.cos(a), 0.5, Math.sin(a)]), 150, t & 1); }); for (let k = 0; k < S; k++) tri(ring[k], ring[(k + 1) % S], top); }
  else { const rows = [[-0.62, 0.70, 120], [-0.05, 1.0, 185], [0.58, 0.76, 230]].map(([y, w, ao], q) => [...Array(S)].map((_, k) => { const a = (k + q * 0.5) / S * Math.PI * 2, j = w * (0.84 + 0.30 * jag(k + q * 11)); return [[c[0] + Math.cos(a) * h[0] * j, c[1] + h[1] * (y + 0.16 * (jag(k * 3 + q) - 0.5)), c[2] + Math.sin(a) * h[2] * j], unit([Math.cos(a), y * 1.2, Math.sin(a)]), ao]; }));
    const caps = [put([c[0], lo[1], c[2]], [0, -1, 0], 90, 0), put([c[0], hi[1], c[2]], [0, 1, 0], 245, 0)], R = rows.map(r => r.map(([p, n, ao]) => put(p, n, ao, 0))); for (let k = 0; k < S; k++) { const n = (k + 1) % S; tri(caps[0], R[0][k], R[0][n]); tri(caps[1], R[2][k], R[2][n]); for (let q = 0; q < 2; q++) { tri(R[q][k], R[q][n], R[q + 1][k]); tri(R[q][n], R[q + 1][n], R[q + 1][k]); } } }
  if (wood.length && at(wood, 1, 0) < lo[1]) { const slot = Math.floor(T[[...Array(T.length / 2).keys()].find(k => Math.floor(T[k * 2]) > 1) * 2]), base = at(wood, 1, 0), low = wood.filter(p => p[1] < base + (c[1] - base) * 0.35), m = [0, 2].map(a => (at(low, a, 0.1) + at(low, a, 0.9)) / 2), r = Math.max(0.04, (at(low, 0, 0.85) - at(low, 0, 0.15)) / 2); for (let k = 0; k < 4; k++) { const [a, b] = [k, k + 1].map(x => (x + 0.5) * Math.PI / 2), n = [Math.cos((a + b) / 2), 0, Math.sin((a + b) / 2)], q = [[a, base], [b, base], [b, c[1]], [a, c[1]]].map(([t, y]) => put([m[0] + Math.cos(t) * r * 1.2, y, m[1] + Math.sin(t) * r * 1.2], n, 190, slot)); out.I.push(q[0], q[1], q[2], q[0], q[2], q[3]); } }
  return { P: Float32Array.from(out.P), N: Float32Array.from(out.N), T: Float32Array.from(out.T), I: Uint32Array.from(out.I) };
}
export function lighten(src, budget) {
  const { P, N, T } = src, out = { P: [], N: [], T: [], I: [] }, all = parts(src), pos = i => [P[i * 3], P[i * 3 + 1], P[i * 3 + 2]], total = all.reduce((s, p) => s + p.area, 0), R = Math.sqrt(P.reduce((m, x) => Math.max(m, Math.abs(x)), 0) ** 2 * 2);
  const put = (p, n, u, w) => { out.P.push(...p); out.N.push(...n); out.T.push(u, w); return out.P.length / 3 - 1; };
  const keep = (ix, c, k = 1) => { const m = new Map(); for (const i of ix) { let j = m.get(i); if (j === undefined) { const p = pos(i); j = put(k === 1 ? p : p.map((x, a) => c[a] + (x - c[a]) * k), [N[i * 3], N[i * 3 + 1], N[i * 3 + 2]], T[i * 2], T[i * 2 + 1]); m.set(i, j); } out.I.push(j); } };
  const leaves = all.filter(p => p.ix.length <= 6), solid = all.filter(p => p.ix.length > 6), leafArea = leaves.reduce((s, p) => s + p.area, 0);
  // Give leaves their share of the budget by area and let the survivors cover for the ones left out.
  const room = Math.max(8, budget * leafArea / Math.max(total, 1e-9)), have = leaves.reduce((s, p) => s + p.ix.length / 3, 0); let left = budget - Math.min(have, room);
  if (have <= room) leaves.forEach(p => keep(p.ix)); else { const step = have / room; let t = step * 0.5; leaves.forEach((p, i) => { if (i + 1 > t) { keep(p.ix, p.c, Math.min(2.2, Math.sqrt(step) * 0.95)); t += step; } }); }
  const plain = [], body = [];
  for (const p of solid) {
    const pts = [...new Set(p.ix)].map(pos), m = [[0, 0, 0], [0, 0, 0], [0, 0, 0]]; for (const q of pts) { const d = sub(q, p.c); for (let a = 0; a < 3; a++) for (let b = 0; b < 3; b++) m[a][b] += d[a] * d[b]; }
    const n = p.ix.length / 3; if (n <= 12) { plain.push({ p, n, make: () => keep(p.ix) }); continue; }
    let shape = null;
    // A cube has no main direction of its own, so the model's axes are tried as well.
    for (const e of [[[1, 0, 0], [0, 1, 0], [0, 0, 1]], axes(m).map(unit)]) {
      if (dot(cross(e[0], e[1]), e[2]) < 0) e[2] = e[2].map(x => -x); const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (const q of pts) for (let a = 0; a < 3; a++) { const d = dot(sub(q, p.c), e[a]); lo[a] = Math.min(lo[a], d); hi[a] = Math.max(hi[a], d); }
      const size = hi.map((x, a) => x - lo[a]), box = size[0] * size[1] * size[2], mid = lo.map((x, a) => (x + hi[a]) / 2); if (p.vol > box * (Math.max(...size) > R * 0.3 ? 0.955 : 0.84)) { shape = { e, lo, hi, size, mid, sides: 0 }; break; }
      for (let ax = 0; ax < 3 && !shape; ax++) { const bx = (ax + 1) % 3, cx = (ax + 2) % 3; if (Math.abs(size[bx] - size[cx]) > 0.12 * size[bx]) continue; const off = pts.map(q => { const d = sub(q, p.c); return [dot(d, e[ax]), Math.hypot(dot(d, e[bx]) - mid[bx], dot(d, e[cx]) - mid[cx])]; }), rim = (x, y) => Math.max(0, ...off.filter(q => q[0] >= x - 1e-6 && q[0] <= y + 1e-6).map(q => q[1])), r0 = rim(lo[ax], lo[ax] + size[ax] * 0.12), r1 = rim(hi[ax] - size[ax] * 0.12, hi[ax]), full = Math.PI / 3 * size[ax] * (r0 * r0 + r0 * r1 + r1 * r1); const even = [0.1, 0.3, 0.5, 0.7, 0.9].every(t => { const y = lo[ax] + size[ax] * t, x = rim(y - size[ax] * 0.1, y + size[ax] * 0.1); return x === 0 || Math.abs(x - (r0 + (r1 - r0) * t)) < Math.max(r0, r1) * 0.09 + Math.abs(r1 - r0) * 0.1; }); if (even && full > 0 && Math.abs(p.vol / full - 0.97) < 0.09) shape = { e, lo, hi, size, mid, ax, bx, cx, ends: [r0, r1], sides: Math.max(r0, r1) > R * 0.12 ? 12 : Math.max(r0, r1) > R * 0.03 ? 8 : 5 }; }
      if (shape) break;
    }
    if (!shape) { body.push(p); continue; } const { e, lo, hi, size, mid, ax, bx, cx, ends, sides } = shape, shades = p.ix.map(i => Math.floor(1 - T[i * 2 + 1])).sort((x, y) => y - x), u = T[p.ix[p.ix.length >> 1] * 2], v = 1 - (shades[shades.length >> 2] + 0.5), spot = (x, y, z) => p.c.map((c, j) => c + e[0][j] * x + e[1][j] * y + e[2][j] * z), cost = sides ? sides * 2 + ends.filter(r => r > R * 0.004).length * (sides - 2) : 12;
    if (cost >= n) { plain.push({ p, n, make: () => keep(p.ix) }); continue; }
    if (!sides) { plain.push({ p, n: 12, make: () => { for (let a = 0; a < 3; a++) for (const s of [-1, 1]) { const b = (a + 1) % 3, c = (a + 2) % 3, q = [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([x, y]) => { const k = [0, 0, 0]; k[a] = mid[a] + s * size[a] / 2; k[b] = mid[b] + x * size[b] / 2; k[c] = mid[c] + y * size[c] / 2; return put(spot(...k), e[a].map(x => x * s), u, v); }); out.I.push(q[0], q[1], q[2], q[0], q[2], q[3]); } } }); continue; }
    plain.push({ p, n: cost, make: () => {
      const slope = (ends[0] - ends[1]) / Math.max(size[ax], 1e-9), ring = [0, 1].map(k => [...Array(sides)].map((_, j) => { const t = (j + 0.5) / sides * Math.PI * 2, x = [0, 0, 0]; x[ax] = k ? hi[ax] : lo[ax]; x[bx] = mid[bx] + Math.cos(t) * ends[k]; x[cx] = mid[cx] + Math.sin(t) * ends[k]; return [spot(...x), unit([0, 1, 2].map(a => e[bx][a] * Math.cos(t) + e[cx][a] * Math.sin(t) + e[ax][a] * slope))]; })), side = ring.map(r => r.map(([q, n]) => put(q, n, u, v)));
      for (let j = 0; j < sides; j++) { const k = (j + 1) % sides; out.I.push(side[0][j], side[0][k], side[1][k], side[0][j], side[1][k], side[1][j]); }
      ring.forEach((r, k) => { if (ends[k] <= R * 0.004) return; const cap = r.map(([q]) => put(q, e[ax].map(x => k ? x : -x), u, v)); for (let j = 1; j + 1 < sides; j++) out.I.push(cap[0], cap[j], cap[j + 1]); });
    } });
  }
  // Plain shapes and folded bodies share what is left by how much of the model each covers.
  const flat = plain.reduce((s, x) => s + x.p.area, 0), soft = body.reduce((s, p) => s + p.area, 0), wantFlat = plain.reduce((s, x) => s + x.n, 0), haveSoft = body.reduce((s, p) => s + p.ix.length / 3, 0); let give = Math.min(wantFlat, Math.max(left - haveSoft, left * flat / Math.max(flat + soft, 1e-9)));
  plain.sort((a, b) => b.p.area / Math.sqrt(b.n) - a.p.area / Math.sqrt(a.n)); let used = 0; for (const x of plain) if (used + x.n <= give + 6) { x.make(); used += x.n; } left -= used;
  if (body.length && left >= 4) { const ix = body.flatMap(p => p.ix), m = new Map(); for (const t of fold(src, ix, Math.floor(left), R)) for (const [q, i] of t) { const key = q.join() + '|' + i; let j = m.get(key); if (j === undefined) m.set(key, j = put(q, [N[i * 3], N[i * 3 + 1], N[i * 3 + 2]], T[i * 2], T[i * 2 + 1])); out.I.push(j); } }
  // Parts left out used to shade and cover others: bring each material back to the brightness it had.
  const mean = (P, T, I) => { const m = new Map(); for (let k = 0; k < I.length; k += 3) { const [a, b, c] = [0, 1, 2].map(j => { const i = I[k + j] * 3; return [P[i], P[i + 1], P[i + 2]]; }), s = len(cross(sub(b, a), sub(c, a))), g = m.get(Math.floor(T[I[k] * 2])) ?? [0, 0]; for (let j = 0; j < 3; j++) g[0] += s * Math.floor(1 - T[I[k + j] * 2 + 1]) / 3; g[1] += s; m.set(Math.floor(T[I[k] * 2]), g); } return m; };
  const was = mean(P, T, src.I), now = mean(out.P, out.T, out.I); for (let i = 0; i < out.T.length; i += 2) { const s = Math.floor(out.T[i]), a = was.get(s), b = now.get(s); if (!a || !b || !b[0]) continue; const w = 1 - out.T[i + 1], ao = Math.floor(w); out.T[i + 1] = 1 - (Math.min(255, Math.round(ao * Math.max(0.8, Math.min(1.8, a[0] / a[1] / (b[0] / b[1]))))) + (w - ao)); }
  return { P: Float32Array.from(out.P), N: Float32Array.from(out.N), T: Float32Array.from(out.T), I: Uint32Array.from(out.I) };
}
