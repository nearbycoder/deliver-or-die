// Shared scene layout, noise and lighting. Prepended to every scene shader.
struct Frame {
  vp: mat4x4f, ivp: mat4x4f, sh0: mat4x4f, sh1: mat4x4f,
  eye: vec4f,      // xyz, time
  sun: vec4f,      // direction to the light, day 0..1
  sunCol: vec4f,   // rgb, night 0..1
  top: vec4f,      // zenith colour, exposure
  hor: vec4f,      // horizon colour, fog density
  bounce: vec4f,   // ground bounce, wetness
  sky: vec4f,      // rain, cloud, power, hour
  size: vec4f,     // width, height, quality, lightning
  wind: vec4f,     // xyz, speed blur
  casc: vec4f,     // cascade radii, texel sizes
  look: vec4f,     // camera forward, tan half fov
  fx: vec4f,       // studio backdrop, studio on
};
struct Mesh { c: vec4f, h: vec4f, lod0: vec4u, lod1: vec4u };
struct Inst { r0: vec4f, r1: vec4f, r2: vec4f, a: u32, b: u32, kind: u32, p0: f32, p1: f32, p2: f32, p3: f32, pad: u32 };
@group(0) @binding(0) var<uniform> F: Frame;
@group(0) @binding(1) var<storage, read> meshes: array<Mesh>;
@group(0) @binding(2) var<storage, read> insts: array<Inst>;
@group(0) @binding(3) var<storage, read> zones: array<u32>;
@group(0) @binding(4) var shadowTex: texture_depth_2d_array;
@group(0) @binding(5) var shadowSmp: sampler_comparison;
@group(0) @binding(6) var signTex: texture_2d_array<f32>;
@group(0) @binding(7) var noiseTex: texture_2d<f32>;
@group(0) @binding(8) var smp: sampler;

const PI = 3.14159265;
const PITCH = 96.0;
fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn hash1(n: f32) -> f32 { return fract(sin(n * 12.9898) * 43758.5453); }
fn hash2(p: vec2f) -> f32 { var q = fract(p * vec2f(123.34, 456.21)); q += dot(q, q + 45.32); return fract(q.x * q.y); }
fn hash3(p: vec3f) -> f32 { return hash2(p.xy + p.z * 17.13); }
fn noise(p: vec2f) -> vec4f { return textureSampleLevel(noiseTex, smp, p, 0.0); }
// World-space noise with the mip chosen from distance, so far streets do not shimmer.
fn nz(p: vec2f, f: f32) -> vec4f { return textureSampleLevel(noiseTex, smp, p * f, log2(max(1.0, gPix * f * 256.0))); }
var<private> gPix: f32 = 0.0;
fn setPix(p: vec3f) { gPix = distance(p, F.eye.xyz) * F.look.w * 2.0 / F.size.y * 1.5; }
fn lin(c: vec3f) -> vec3f { return pow(c, vec3f(2.2)); }
fn unpackCol(c: u32) -> vec3f { return lin(vec3f(f32(c & 255u), f32((c >> 8u) & 255u), f32((c >> 16u) & 255u)) / 255.0); }

fn skyColor(d: vec3f, soft: bool) -> vec3f {
  let up = max(d.y, 0.0); let s = max(dot(d, F.sun.xyz), 0.0);
  var c = mix(F.hor.rgb, F.top.rgb, pow(sat(up * 1.25), 0.52));
  c = mix(c, F.hor.rgb * 0.62 + F.bounce.rgb * 0.2, sat(-d.y * 4.0));
  c += F.sunCol.rgb * (pow(s, 7.0) * 0.10 + pow(s, 48.0) * 0.22) * (1.0 - F.sky.y * 0.75);
  if (!soft) {
    c += F.sunCol.rgb * smoothstep(0.99935, 0.99965, s) * 26.0 * (1.0 - F.sky.y);
    let n = F.sunCol.w;
    if (n > 0.05 && d.y > 0.0) { let g = d.xz / (d.y + 0.35) * 90.0; let id = floor(g); let h = hash2(id); let f = length(fract(g) - 0.5 - (vec2f(hash2(id + 7.0), hash2(id + 3.0)) - 0.5) * 0.6); c += vec3f(1.0, 0.96, 0.88) * step(0.93, h) * smoothstep(0.10, 0.0, f) * n * (1.0 - F.sky.y) * (0.6 + 0.4 * sin(F.eye.w * 3.0 + h * 80.0)) * 1.4; }
    if (d.y > 0.015) {
      let p = d.xz / (d.y + 0.12); let t = F.eye.w * 0.004; let q = p * 0.055 + vec2f(t, t * 0.4);
      let a = noise(q).r * 0.62 + noise(q * 2.7 + 0.3).r * 0.27 + noise(q * 7.1).g * 0.11; let cov = mix(0.555, 0.26, F.sky.y);
      let k = smoothstep(cov, cov + 0.20, a) * smoothstep(0.015, 0.16, d.y); let b = noise(q + F.sun.xz * 0.012).r * 0.62 + noise((q + F.sun.xz * 0.012) * 2.7 + 0.3).r * 0.27;
      let lit = sat(0.62 + (a * 0.92 - b) * 3.4); let cc = mix(F.top.rgb * 0.55 + F.hor.rgb * 0.45, F.sunCol.rgb * 0.34 + F.hor.rgb * 0.75, lit) * mix(1.0, 0.48, F.sky.x);
      c = mix(c, cc, k * 0.92);
    }
    c += vec3f(0.75, 0.8, 1.0) * F.size.w * 1.6 * sat(d.y + 0.3);
  }
  return c;
}
fn ambient(n: vec3f) -> vec3f { let u = n.y * 0.5 + 0.5; let a = mix(F.bounce.rgb, mix(F.hor.rgb, F.top.rgb, 0.45) * 1.05, u); return mix(a, vec3f(dot(a, vec3f(0.3, 0.55, 0.15))) * vec3f(1.05, 1.0, 0.95), 0.62) * 1.75 + F.size.w * 0.5; }
fn cascade(p: vec3f, n: vec3f, m: mat4x4f, layer: i32, texel: f32) -> f32 {
  let q = m * vec4f(p + n * texel * 1.6, 1.0); let uv = q.xy * vec2f(0.5, -0.5) + 0.5;
  if (any(uv < vec2f(0.002)) || any(uv > vec2f(0.998)) || q.z > 1.0) { return -1.0; }
  let s = 1.0 / f32(textureDimensions(shadowTex).x); var sum = 0.0;
  for (var y = -1; y <= 1; y++) { for (var x = -1; x <= 1; x++) { sum += textureSampleCompareLevel(shadowTex, shadowSmp, uv + vec2f(f32(x), f32(y)) * s * 1.15, layer, q.z - 0.0006); } }
  return sum / 9.0;
}
fn shadow(p: vec3f, n: vec3f) -> f32 {
  let d = distance(p, F.eye.xyz);
  if (d < F.casc.x * 1.7) { let a = cascade(p, n, F.sh0, 0, F.casc.z); if (a >= 0.0) { return a; } }
  let b = cascade(p, n, F.sh1, 1, F.casc.w); if (b < 0.0) { return 1.0; }
  return mix(b, 1.0, smoothstep(F.casc.y * 1.3, F.casc.y * 1.9, d));
}
// Street lamps stand at known places on every pavement, so their light can be computed instead of listed.
fn lamps(p: vec3f, n: vec3f) -> vec3f {
  let k = F.sunCol.w * F.sky.z; if (k < 0.02 || p.x < 0.0 || p.z < 0.0 || p.x > 1152.0 || p.z > 1056.0) { return vec3f(0.0); }
  var sum = vec3f(0.0); let cell = floor(p.xz / PITCH); let c = (cell + 0.5) * PITCH; let l = p.xz - c;
  for (var s = 0; s < 4; s++) {
    let a = f32(s) * 1.5707963; let d = vec2f(-sin(a), -cos(a)); let r = vec2f(cos(a), -sin(a));
    var o = vec2f(0.0); var t = dot(l, r); if (dot(l, d) < -20.0) { o = -d * PITCH; }
    let q = l - o; t = dot(q, r); let u = clamp(round((t + 30.0) / 24.0), 0.0, 2.0) * 24.0 - 30.0; let at = c + o + d * 41.0 + r * u; let z = zones[clamp(u32((c.x + o.x) / PITCH), 0u, 11u) + 12u * clamp(u32((c.y + o.y) / PITCH), 0u, 10u)];
    let v = vec3f(at.x, 4.9 + groundH(at), at.y) - p; let dd = dot(v, v); let w = 1.0 / (1.0 + dd * 0.20) * smoothstep(300.0, 60.0, dd);
    let col = select(vec3f(1.0, 0.66, 0.30), select(vec3f(1.0, 0.32, 0.75), vec3f(0.30, 0.75, 1.0), (s & 1) == 1), z == 4u);
    sum += col * w * (0.30 + 0.70 * max(dot(n, normalize(v)), 0.0));
  }
  return sum * k * 6.5;
}
// The Underline has no sky: its light comes from neon tubes along both walls.
fn deep(p: vec3f) -> f32 { return smoothstep(-0.6, -4.0, p.y) * step(p.z, 1066.0); }
fn neon(p: vec3f, n: vec3f) -> vec3f { let along = select(p.z, p.x, abs(p.z - 624.0) < 6.4); let k = along / 12.0; let c = 0.5 + 0.5 * cos(6.2832 * (vec3f(0.0, 0.35, 0.62) + floor(k) * 0.27)); let c2 = 0.5 + 0.5 * cos(6.2832 * (vec3f(0.0, 0.35, 0.62) + (floor(k) + 1.0) * 0.27)); let col = mix(c, c2, smoothstep(0.7, 1.0, fract(k))) * vec3f(1.0, 0.75, 1.0) + vec3f(0.22, 0.13, 0.06); return col * (0.55 + 0.45 * smoothstep(-7.2, -2.5, p.y)) * (0.62 + 0.30 * n.y) * 0.85 * F.sky.z; }
fn groundH(p: vec2f) -> f32 { let d = distance(p, vec2f(125.0, 115.0)); return 75.0 * (1.0 - smoothstep(20.0, 390.0, d)); }
fn fogged(c: vec3f, p: vec3f) -> vec3f {
  let v = p - F.eye.xyz; let d = length(v); let dir = v / max(d, 0.001); let h = exp(-max(min(p.y, F.eye.y), 0.0) * 0.012);
  let f = 1.0 - exp(-pow(d * F.hor.w * mix(0.55, 1.0, h), 1.25)); let s = pow(max(dot(dir, F.sun.xyz), 0.0), 8.0);
  return mix(c, mix(F.hor.rgb, F.top.rgb, sat(dir.y * 0.8 + 0.12)) + F.sunCol.rgb * s * 0.10, sat(f));
}
struct Surf { albedo: vec3f, rough: f32, metal: f32, glow: vec3f, ao: f32, sss: f32 };
fn shade(s: Surf, p: vec3f, n: vec3f, v: vec3f, sh: f32) -> vec3f {
  let L = F.sun.xyz; let H = normalize(L + v); let nl = dot(n, L); let nv = max(dot(n, v), 0.02); let nh = max(dot(n, H), 0.0);
  let wrap = sat((nl + 0.14) / 1.14); let dif = wrap * mix(sh, 1.0, s.sss * 0.25);
  let a = max(s.rough * s.rough, 0.004); let D = a * a / (PI * pow(nh * nh * (a * a - 1.0) + 1.0, 2.0)); let f0 = mix(vec3f(0.04), s.albedo, s.metal); let fr = f0 + (1.0 - f0) * pow(1.0 - max(dot(v, H), 0.0), 5.0);
  let k = (s.rough + 1.0) * (s.rough + 1.0) * 0.125; let g = 1.0 / ((max(nl, 0.0) * (1.0 - k) + k) * (nv * (1.0 - k) + k) * 4.0); let spec = fr * min(D * g, 40.0) * max(nl, 0.0) * sh;
  let base = s.albedo * (1.0 - s.metal); var c = base * F.sunCol.rgb * dif + spec * F.sunCol.rgb;
  c += base * ambient(n) * s.ao * mix(1.05, 0.42, deep(p));
  c += base * F.sunCol.rgb * s.sss * pow(max(dot(-v, L), 0.0), 3.0) * 0.55 * sh;
  let R = reflect(-v, n); let fe = f0 + (max(vec3f(1.0 - s.rough), f0) - f0) * pow(1.0 - nv, 5.0); c += mix(skyColor(R, true), ambient(n), s.rough) * fe * s.ao * mix(1.15, 0.5, s.rough);
  let dk = deep(p); if (dk > 0.0) { c += base * neon(p, n) * dk * s.ao; } c += base * lamps(p, n) * s.ao;
  let rim = pow(1.0 - nv, 3.5) * sat(n.y * 0.6 + 0.5); c += base * rim * F.top.rgb * 0.45 * s.ao;
  return c + s.glow;
}
