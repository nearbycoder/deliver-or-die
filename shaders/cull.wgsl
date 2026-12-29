// Frustum, size and distance culling plus level of detail, for the camera, both shadow maps and the mirrored world.
struct Cull { planes: array<vec4f, 24>, info: vec4u, lod: vec4f, mir: vec4f };
struct Args { count: u32, inst: atomic<u32>, first: u32, base: i32, zero: u32 };
@group(1) @binding(0) var<uniform> C: Cull;
@group(1) @binding(1) var<storage, read_write> args: array<Args>;
@group(1) @binding(2) var<storage, read> regions: array<u32>;
@group(1) @binding(3) var<storage, read_write> visible: array<u32>;
fn inside(v: u32, p: vec3f, r: f32) -> bool { for (var k = 0u; k < 6u; k++) { let q = C.planes[v * 6u + k]; if (dot(q.xyz, p) + q.w < -r) { return false; } } return true; }
fn add(view: u32, mesh: u32, lod: u32, id: u32) { let s = (view * C.info.y + mesh) * 4u + lod; let k = atomicAdd(&args[s].inst, 1u); let r = regions[s]; if (r + k < regions[s + 1u]) { visible[r + k] = id; } else { atomicSub(&args[s].inst, 1u); } }
@compute @workgroup_size(64) fn main(@builtin(global_invocation_id) g: vec3u) {
  let id = g.x; if (id >= C.info.x) { return; } if (id >= C.info.z && id < C.info.w) { return; }
  let i = insts[id]; let mk = i.kind & 0xffffu; if (mk >= C.info.y) { return; } let m = meshes[mk]; let mat = i.kind >> 16u; let c = vec3f(dot(i.r0.xyz, m.c.xyz) + i.r0.w, dot(i.r1.xyz, m.c.xyz) + i.r1.w, dot(i.r2.xyz, m.c.xyz) + i.r2.w);
  let sx = vec3f(i.r0.x, i.r1.x, i.r2.x) * m.h.x; let sy = vec3f(i.r0.y, i.r1.y, i.r2.y) * m.h.y; let sz = vec3f(i.r0.z, i.r1.z, i.r2.z) * m.h.z; let r = sqrt(dot(sx, sx) + dot(sy, sy) + dot(sz, sz)) + 0.12; let d = max(distance(c, F.eye.xyz) - r, 0.1); let px = r / d;
  // Full detail only while its triangles are big enough to see: past that they cost time and shimmer.
  let fine = sqrt(f32(m.lod0.y) * 0.3333) * C.mir.w; let coarse = sqrt(f32(m.lod1.y) * 0.3333) * C.mir.w * 0.8;
  // Something stretched thin is as detailed as its girth, not its length.
  let l2 = vec3f(dot(sx, sx), dot(sy, sy), dot(sz, sz)); let girth = pow(max(l2.x * l2.y, max(l2.y * l2.z, l2.x * l2.z)), 0.25) * 1.25 / d; let qx = min(px, girth);
  let faint = sqrt(f32(m.lod1.w) * 0.3333) * C.mir.w * 0.85;
  let lod = select(select(select(0u, 1u, qx < max(C.lod.y, fine) * select(1.0, 1.25, mat == 3u)), 2u, qx < max(C.lod.y * 0.16, coarse)), 3u, qx < min(faint, coarse));
  if (px > C.lod.x && inside(0u, c, r)) { add(select(0u, 1u, mat == 9u || mat == 14u), mk, lod, id); }
  if (mat != 9u && mat != 14u && C.mir.y > 0.5 && c.y + r > C.mir.x && d < C.mir.z && px > C.lod.x * 3.0 && inside(3u, c, r)) { add(4u, mk, max(lod, 1u + u32(d > 60.0)), id); }
  if (mat == 9u || mat == 14u || mat == 5u) { return; }
  if (d < C.lod.z && px > C.lod.x * 1.5 && inside(1u, c, r)) { add(2u, mk, select(max(lod, 1u), lod, d < 9.0), id); }
  if (d < C.lod.w && r > 0.45 && px > C.lod.x * 2.5 && inside(2u, c, r)) { add(3u, mk, max(select(1u, select(2u, 3u, d > 110.0), d > 45.0), lod), id); }
}
