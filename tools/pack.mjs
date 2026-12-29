// Turn the Bloodshot GLB into one quantized, gzipped geometry blob, a manifest and
// Blood mesh-id constants. Nodes arrive in catalogue order: full, light, full, light... The lighter versions for the distance are made here.
import fs from 'node:fs';
import zlib from 'node:zlib';
import { crate, crown, lighten } from './lod.mjs';
const root = new URL('..', import.meta.url).pathname;
const glb = fs.readFileSync(root + 'assets/generated/courierkit.glb');
if (glb.toString('ascii', 0, 4) !== 'glTF') throw new Error('not a GLB');
const jl = glb.readUInt32LE(12), doc = JSON.parse(glb.toString('utf8', 20, 20 + jl)), bin = glb.subarray(28 + jl);
const names = [...fs.readFileSync(root + 'bloodshot/courierkit/main.blood', 'utf8').matchAll(/=> (?:one|two)\("([^"]+)"/g)].map(m => m[1]);
const nodes = doc.nodes.filter(n => n.mesh !== undefined);
const per = nodes.length / names.length;
if (per !== 2) throw new Error(`expected ${names.length * 2} nodes, found ${nodes.length}`);
const read = i => {
  const a = doc.accessors[i], v = doc.bufferViews[a.bufferView], n = { SCALAR: 1, VEC2: 2, VEC3: 3 }[a.type];
  const T = a.componentType === 5126 ? Float32Array : a.componentType === 5125 ? Uint32Array : Uint16Array;
  const o = bin.byteOffset + (v.byteOffset || 0) + (a.byteOffset || 0), size = T.BYTES_PER_ELEMENT, step = v.byteStride || n * size;
  const out = new T(a.count * n), dv = new DataView(bin.buffer);
  for (let i = 0; i < a.count; i++) for (let k = 0; k < n; k++) out[i * n + k] = size === 2 ? dv.getUint16(o + i * step + k * 2, true) : T === Float32Array ? dv.getFloat32(o + i * step + k * 4, true) : dv.getUint32(o + i * step + k * 4, true);
  return out;
};
const verts = [], idx = [], manifest = []; let vcount = 0;
const clamp = (x, a, b) => Math.max(a, Math.min(b, x));
names.forEach((name, i) => {
  const lods = [], src = [0, 1].map(l => { const p = doc.meshes[nodes[i * per + l].mesh].primitives[0]; return { P: read(p.attributes.POSITION), N: read(p.attributes.NORMAL), T: read(p.attributes.TEXCOORD_0), I: read(p.indices) }; });
  const full = src[0].I.length / 3, most = Math.max(90, Math.min(1500, Math.round(full / 6)));
  const rare = /^(taxi_sign|torso|dress|suit|pelvis|thigh|shin|shoe|upper_arm|forearm|hand|head|hair|sedan|hatch|van|bus|truck|boat|jeep|moped|motorbike|bicycle|cargo_bike|golf_cart|tractor|forklift|ship|stage|circus|ferris)/.test(name) || (name.startsWith('p_') && name !== 'p_cactus');
  // Things that appear once or twice keep more across the street than what repeats on every wall.
  if (!/^u_/.test(name) && full > 60) { src[1] = rare && full < 1300 ? src[0] : lighten(src[0], rare ? Math.min(3000, Math.round(full / 3)) : most); src.push(lighten(src[0], rare ? Math.max(90, Math.min(520, Math.round(full / 18))) : /^(palm|crane_jib|balcony|water_tower|container)/.test(name) ? 900 : Math.max(60, Math.min(320, Math.round(full / 22))))); src.push(/^(palm|water_tower|crane|ferris|scaffold|bus_stop|circus|statue|cafe|p_crate|p_shed)/.test(name) ? src[2] : name === 'container' ? crate(src[0]) : /^(tree|pine|bush)/.test(name) ? crown(src[0], name === 'pine') : lighten(src[0], rare ? 90 : /^(shopfront|garage)/.test(name) ? 100 : 44)); } else src.push(src[1], src[1]);
  const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
  for (const { P } of src) for (let k = 0; k < P.length; k++) { lo[k % 3] = Math.min(lo[k % 3], P[k]); hi[k % 3] = Math.max(hi[k % 3], P[k]); }
  const c = lo.map((x, k) => (x + hi[k]) / 2), h = lo.map((x, k) => Math.max(1e-4, (hi[k] - x) / 2));
  for (const { P, N, T, I } of src) {
    const map = new Map(), remap = new Uint32Array(P.length / 3), base = vcount, first = idx.length; let n = 0;
    for (let k = 0; k < P.length / 3; k++) {
      const q = [0, 1, 2].map(a => Math.round(clamp((P[k * 3 + a] - c[a]) / h[a], -1, 1) * 8191) * 4);
      const l = Math.hypot(N[k * 3], N[k * 3 + 1], N[k * 3 + 2]) || 1;
      const m = [0, 1, 2].map(a => Math.round(N[k * 3 + a] / l * 127));
      const u = T[k * 2], w = 1 - T[k * 2 + 1], slot = clamp(Math.floor(u), 0, 255), thin = Math.round(clamp((u - slot - 0.05) / 0.9, 0, 1) * 255), ao = clamp(Math.floor(w), 0, 255), tone = Math.round(clamp((w - ao - 0.05) / 0.9, 0, 1) * 255);
      if (q.some(Number.isNaN) || m.some(Number.isNaN)) throw new Error('NaN in ' + name);
      const key = [...q, ...m, slot, ao, tone, thin].join();
      let id = map.get(key);
      if (id === undefined) { id = n++; map.set(key, id); const b = Buffer.alloc(16); q.forEach((x, a) => b.writeInt16LE(x, a * 2)); m.forEach((x, a) => b.writeInt8(x, 8 + a)); b.writeUInt8(slot, 12); b.writeUInt8(ao, 13); b.writeUInt8(tone, 14); b.writeUInt8(thin, 15); verts.push(b); vcount++; }
      remap[k] = id;
    }
    if (n > 65535) throw new Error(name + ' exceeds 16-bit indices');
    for (let k = 0; k < I.length; k += 3) {
      const t = [I[k], I[k + 1], I[k + 2]], p = t.map(j => [P[j * 3], P[j * 3 + 1], P[j * 3 + 2]]);
      const e = p[1].map((x, a) => x - p[0][a]), f = p[2].map((x, a) => x - p[0][a]);
      const g = [e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0]];
      if (Math.hypot(...g) < 1e-12) continue;
      const nn = [0, 1, 2].map(a => t.reduce((s, j) => s + N[j * 3 + a], 0)), d = g[0] * nn[0] + g[1] * nn[1] + g[2] * nn[2];
      const r = t.map(j => remap[j]); idx.push(r[0], ...(d < 0 ? [r[2], r[1]] : [r[1], r[2]]));
    }
    lods.push([first, idx.length - first, base]);
  }
  manifest.push({ name, c: c.map(x => +x.toFixed(5)), h: h.map(x => +x.toFixed(5)), r: +Math.hypot(...h).toFixed(4), lods });
});
if (idx.length % 2) idx.push(0);
// Number each mesh's vertices in the order its triangles ask for them, then store every field as its own
// stream of small differences. The browser undoes this in web/src/kit.ts; gzip does far better on it.
const total = vcount * 13 + idx.length * 2, flat = Buffer.alloc(total);
for (const m of manifest) for (const [first, count, base] of m.lods) {
  const seen = new Map(); let top = 0;
  for (let k = first; k < first + count; k++) { let id = seen.get(idx[k]); if (id === undefined) { id = top++; seen.set(idx[k], id); } idx[k] = id; }
  const moved = []; for (const [from, to] of seen) moved[to] = verts[base + from]; for (let k = 0; k < top; k++) verts[base + k] = moved[k];
}
const zig = x => { const d = (x << 16) >> 16; return ((d << 1) ^ (d >> 15)) & 65535; };
let o = 0;
for (let a = 0; a < 3; a++, o += vcount * 2) { let p = 0; for (let k = 0; k < vcount; k++) { const x = verts[k].readInt16LE(a * 2) >> 2, d = zig(x - p); p = x; flat[o + k] = d & 255; flat[o + vcount + k] = d >> 8; } }
for (const at of [8, 9, 10, 12, 13, 14, 15]) { let p = 0; for (let k = 0; k < vcount; k++) { const x = verts[k][at]; flat[o + k] = (x - p) & 255; p = x; } o += vcount; }
o = vcount * 13; { let top = 0, next = new Set(manifest.flatMap(m => m.lods.map(l => l[0]))); for (let k = 0; k < idx.length; k++) { if (next.has(k)) top = 0; const d = top - idx[k]; if (idx[k] === top) top++; flat[o + k] = d & 255; flat[o + idx.length + k] = d >> 8; } }
const out = zlib.gzipSync(flat, { level: 9 });
fs.writeFileSync(root + 'assets/generated/kit.bin', out);
fs.writeFileSync(root + 'assets/generated/kit.json', JSON.stringify({ vertices: vcount, indices: idx.length, stride: 16, meshes: manifest }));
fs.mkdirSync(root + 'core/kit', { recursive: true });
const up = n => 'M_' + n.toUpperCase(), f = x => (Number.isInteger(x) ? x + '.0' : String(x));
fs.writeFileSync(root + 'core/kit/ids.blood', `/// Generated by tools/pack.mjs from the Bloodshot catalogue. Do not edit.
namespace dod

${names.map((n, i) => `pub const ${up(n)}: u32 = ${i}`).join('\n')}
pub const MESHES: u64 = ${names.length}
/// Half extents of every mesh, x y z, straight from the model.
pub const MESH_HALF: [f32; ${names.length * 3}] = [${manifest.flatMap(m => m.h).map(f).join(', ')}]
/// Bounds centre of every mesh, x y z.
pub const MESH_MID: [f32; ${names.length * 3}] = [${manifest.flatMap(m => m.c).map(f).join(', ')}]
`);
const tri = l => manifest.reduce((s, m) => s + m.lods[l][1] / 3, 0);
console.log(`${names.length} meshes, ${vcount} vertices, ${[0, 1, 2, 3].map(tri).join(' + ')} triangles, ${(out.length / 1024).toFixed(0)} KiB gzipped`);
