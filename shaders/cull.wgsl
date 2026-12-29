// Frustum, size and distance culling plus level of detail, for the camera and both shadow maps.
struct Cull { planes: array<vec4f, 18>, info: vec4u, lod: vec4f };
struct Args { count: u32, inst: atomic<u32>, first: u32, base: i32, zero: u32 };
@group(1) @binding(0) var<uniform> C: Cull;
@group(1) @binding(1) var<storage, read_write> args: array<Args>;
@group(1) @binding(2) var<storage, read> regions: array<u32>;
@group(1) @binding(3) var<storage, read_write> visible: array<u32>;
fn inside(v: u32, p: vec3f, r: f32) -> bool { for (var k = 0u; k < 6u; k++) { let q = C.planes[v * 6u + k]; if (dot(q.xyz, p) + q.w < -r) { return false; } } return true; }
fn add(view: u32, mesh: u32, lod: u32, id: u32) { let s = (view * C.info.y + mesh) * 2u + lod; let k = atomicAdd(&args[s].inst, 1u); let r = regions[s]; if (r + k < regions[s + 1u]) { visible[r + k] = id; } else { atomicSub(&args[s].inst, 1u); } }
@compute @workgroup_size(64) fn main(@builtin(global_invocation_id) g: vec3u) {
  let id = g.x; if (id >= C.info.x) { return; } if (id >= C.info.z && id < C.info.w) { return; }
  let i = insts[id]; let mk = i.kind & 0xffffu; if (mk >= C.info.y) { return; } let m = meshes[mk]; let mat = i.kind >> 16u; let c = vec3f(dot(i.r0.xyz, m.c.xyz) + i.r0.w, dot(i.r1.xyz, m.c.xyz) + i.r1.w, dot(i.r2.xyz, m.c.xyz) + i.r2.w);
  let sx = vec3f(i.r0.x, i.r1.x, i.r2.x) * m.h.x; let sy = vec3f(i.r0.y, i.r1.y, i.r2.y) * m.h.y; let sz = vec3f(i.r0.z, i.r1.z, i.r2.z) * m.h.z; let r = sqrt(dot(sx, sx) + dot(sy, sy) + dot(sz, sz)) + 0.12; let d = max(distance(c, F.eye.xyz) - r, 0.1); let px = r / d;
  let lod = select(0u, 1u, px < C.lod.y * select(1.0, 1.8, mat == 3u));
  if (px > C.lod.x && inside(0u, c, r)) { add(select(0u, 1u, mat == 9u || mat == 14u), mk, lod, id); }
  if (mat == 9u || mat == 14u || mat == 5u) { return; }
  if (d < C.lod.z && px > C.lod.x * 1.5 && inside(1u, c, r)) { add(2u, mk, lod, id); }
  if (d < C.lod.w && r > 0.45 && px > C.lod.x * 2.5 && inside(2u, c, r)) { add(3u, mk, 1u, id); }
}
