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
  pvp: mat4x4f,    // last frame's view, for reflections of what was on screen
  peye: vec4f,     // last frame's eye, 1 when that picture may be used
  hero: vec4f,     // the courier, and how far grass grows around the camera
  mir: vec4f,      // height of the mirror plane, 1 while drawing the mirrored world, 1 when its picture may be used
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
@group(0) @binding(9) var topTex: texture_2d<f32>;   // roof heights above the ground, seen from above
@group(0) @binding(10) var cloudTex: texture_2d<f32>;
@group(0) @binding(11) var prevTex: texture_2d<f32>; // last frame at half size, distance in alpha
@group(0) @binding(12) var edge: sampler;
@group(0) @binding(13) var mirrorTex: texture_2d<f32>; // the world upside down, as flat water sees it
// The mirrored world is drawn small and seen through ripples, so it takes every shortcut.
override LITE: bool = false;

const PI = 3.14159265;
const PITCH = 96.0;
fn sat(x: f32) -> f32 { return clamp(x, 0.0, 1.0); }
fn lum(c: vec3f) -> f32 { return dot(c, vec3f(0.3, 0.55, 0.15)); }
fn hash1(n: f32) -> f32 { return fract(sin(n * 12.9898) * 43758.5453); }
fn hash2(p: vec2f) -> f32 { var q = fract(p * vec2f(123.34, 456.21)); q += dot(q, q + 45.32); return fract(q.x * q.y); }
fn hash3(p: vec3f) -> f32 { return hash2(p.xy + p.z * 17.13); }
fn noise(p: vec2f) -> vec4f { return textureSampleLevel(noiseTex, smp, p, 0.0); }
// World-space noise with the mip chosen from distance, so far streets do not shimmer.
fn nz(p: vec2f, f: f32) -> vec4f { return textureSampleLevel(noiseTex, smp, p * f, log2(max(1.0, gPix * f * 256.0))); }
var<private> gPix: f32 = 0.0; var<private> gDith: f32 = 0.35;
fn ign(p: vec2f) -> f32 { return fract(52.9829189 * fract(dot(floor(p), vec2f(0.06711056, 0.00583715)))); }
fn setPix(p: vec3f) { gPix = distance(p, F.eye.xyz) * F.look.w * 2.0 / F.size.y * 1.5; }
fn lin(c: vec3f) -> vec3f { return pow(c, vec3f(2.2)); }
fn unpackCol(c: u32) -> vec3f { return lin(vec3f(f32(c & 255u), f32((c >> 8u) & 255u), f32((c >> 16u) & 255u)) / 255.0); }

// Clouds are a stack of slices through one tileable texture: flat bases, bright domed tops.
fn cover() -> f32 { return mix(0.565, 0.30, F.sky.y); }
fn clouds(d: vec3f, c0: vec3f, slices: i32) -> vec3f {
  if (d.y < 0.012) { return c0; }
  var c = c0; let inv = 1.0 / (d.y + 0.11); let t = F.eye.w * 0.0011; let lod = log2(max(1.0, inv * inv * 0.42)) + select(0.0, 1.5, slices < 4); let q0 = d.xz * inv * 0.125 + vec2f(t, t * 0.4) + 0.13; let cov = cover(); let s = max(dot(d, F.sun.xyz), 0.0);
  let wisp = textureSampleLevel(cloudTex, smp, d.xz * inv * vec2f(0.05, 0.021) + t * 0.6 + 0.4, lod).b; c = mix(c, F.sunCol.rgb * 0.16 + F.hor.rgb * 0.80, smoothstep(0.52, 0.95, wisp) * 0.42 * smoothstep(0.03, 0.30, d.y) * (1.0 - F.sky.y));
  let toSun = F.sun.xz / max(F.sun.y, 0.25) * 0.016; let dark = mix(F.top.rgb, F.hor.rgb, 0.62) * mix(0.74, 0.44, F.sky.x) + F.sunCol.rgb * 0.018; let lit = F.sunCol.rgb * 0.36 + F.hor.rgb * 0.46; var left = 1.0; var sum = vec3f(0.0); let n = f32(slices);
  for (var i = 0; i < slices; i++) {
    let h = (f32(i) + 0.5) / n; let q = q0 * (1.0 + h * 0.085); let k = textureSampleLevel(cloudTex, smp, q, lod); let cut = cov + h * h * 0.20; var e0 = k.g; if (slices > 4) { e0 = mix(k.g, textureSampleLevel(cloudTex, smp, q * 3.7 + t * 1.5, lod + 1.9).g, 0.5); } let a = smoothstep(cut, cut + 0.045 + 0.05 * h, k.r - (1.0 - e0) * 0.13 + 0.03) * min(1.0, 4.6 / n);
    if (a > 0.003) { let g = textureSampleLevel(cloudTex, smp, q + toSun, lod + 0.7).r; let l = sat(0.20 + h * 0.72 + (k.r - g) * 3.2) * mix(1.0, 0.45, F.sky.y); let e = mix(dark, lit, l) + F.sunCol.rgb * pow(s, 10.0) * (1.0 - a) * 0.28; sum += e * a * left; left *= 1.0 - a; }
  }
  let near = smoothstep(0.012, 0.13, d.y); return mix(c, c * left + sum, near);
}
// Sunlight that made it through those clouds, as slow patches drifting over the city.
fn cloudShade(p: vec3f) -> f32 { let k = textureSampleLevel(cloudTex, smp, (p.xz - F.sun.xz / max(F.sun.y, 0.2) * p.y) * 0.00062 + F.eye.w * vec2f(0.0022, 0.0009), 2.0).r; let c = mix(0.60, 0.40, F.sky.y); return 1.0 - 0.62 * smoothstep(c - 0.05, c + 0.13, k) * F.sun.w; }
fn dome(d: vec3f) -> vec3f {
  if (F.fx.w > 0.5) { return F.fx.rgb * (0.80 + 0.45 * smoothstep(-0.3, 0.9, d.y)); }
  let up = max(d.y, 0.0); let s = max(dot(d, F.sun.xyz), 0.0);
  var c = mix(F.hor.rgb, F.top.rgb, pow(sat(up * 1.22), 0.50));
  c = mix(c, F.hor.rgb * 0.55 + F.bounce.rgb * 0.25, sat(-d.y * 4.0));
  return c + F.sunCol.rgb * (pow(s, 6.0) * 0.085 + pow(s, 64.0) * 0.20) * (1.0 - F.sky.y * 0.75);
}
fn skyColor(d: vec3f, soft: bool) -> vec3f {
  var c = dome(d); let s = max(dot(d, F.sun.xyz), 0.0);
  if (!soft) {
    c += F.sunCol.rgb * (smoothstep(0.99935, 0.99965, s) * 26.0 + pow(s, 900.0) * 1.2) * (1.0 - F.sky.y);
    let n = F.sunCol.w;
    if (n > 0.05 && d.y > 0.0) { let g = d.xz / (d.y + 0.35) * 90.0; let id = floor(g); let h = hash2(id); let f = length(fract(g) - 0.5 - (vec2f(hash2(id + 7.0), hash2(id + 3.0)) - 0.5) * 0.6); c += mix(vec3f(1.0, 0.86, 0.70), vec3f(0.72, 0.84, 1.0), hash2(id + 11.0)) * step(0.92, h) * smoothstep(0.03 + 0.10 * fract(h * 91.0), 0.0, f) * n * (1.0 - F.sky.y) * (0.6 + 0.4 * sin(F.eye.w * 3.0 + h * 80.0)) * 2.2; }
    c = clouds(d, c, select(5, 9, F.size.z > 0.9)); c += vec3f(0.75, 0.8, 1.0) * F.size.w * 1.6 * sat(d.y + 0.3);
  } else { c = clouds(d, c, 2); }
  return c;
}
// What a mirror sees when the answer is not on screen: sky, clouds and a plausible skyline.
fn around(R: vec3f, p: vec3f, wide: f32) -> vec3f {
  if (F.fx.w > 0.5) { return F.fx.rgb * (0.72 + 0.60 * smoothstep(-0.05, 0.75, R.y) + 0.8 * smoothstep(0.55, 0.85, R.x)); }
  var c = clouds(R, dome(R), select(2, 3, F.size.z > 1.2)); let town = smoothstep(-40.0, 60.0, min(min(p.x, 1192.0 - p.x), min(p.z, 1110.0 - p.z))) * smoothstep(90.0, 15.0, p.y); if (town <= 0.0 || R.y > 0.75) { return c; }
  let az = atan2(R.x, R.z) * 5.4 + p.x * 0.006 + p.z * 0.004; for (var k = 0; k < 2; k++) {
    let a = az * (1.0 + f32(1 - k) * 0.9) + f32(k) * 5.3; let id = floor(a); let h = hash1(id + f32(k) * 37.0); let top = (0.05 + 0.42 * h * h) * select(0.62, 1.0, k == 1) + 0.05; let m = smoothstep(top + wide, top - wide, R.y) * smoothstep(0.0, 0.03 + wide, min(fract(a), 1.0 - fract(a)));
    let fine = smoothstep(0.05, 0.02, wide); let win = mix(0.38, step(0.35, fract(a * 9.0)) * step(0.42, fract(R.y * 46.0)), fine); let lamp = mix(0.40, step(0.55, hash2(vec2f(floor(a * 9.0), floor(R.y * 46.0)))), fine) * F.sunCol.w * F.sky.z; let wall = mix(vec3f(0.62, 0.50, 0.42), vec3f(0.34, 0.42, 0.52), fract(h * 7.7)); let b = wall * (F.hor.rgb * 0.30 + F.sunCol.rgb * 0.10 * fract(h * 3.3) + F.bounce.rgb * 0.2) * (1.0 - 0.45 * win) + vec3f(1.0, 0.70, 0.38) * win * lamp * 0.9; c = mix(c, b, m * town);
  }
  return c;
}
// How open a point is to the sky, read from blurred roof heights. Streets sit in soft shade, roofs do not.
fn above(p: vec3f) -> f32 { return p.y - groundH(p.xz); }
fn openSky(p: vec3f, n: vec3f) -> f32 {
  if (p.x < 0.0 || p.z < 0.0 || p.x > 1152.0 || p.z > 1056.0) { return 1.0; } let y = above(p); let u = (p.xz + n.xz * 5.0) / vec2f(1152.0, 1056.0);
  let a = textureSampleLevel(topTex, edge, u, 2.0).r; let b = textureSampleLevel(topTex, edge, (p.xz + n.xz * 13.0) / vec2f(1152.0, 1056.0), 4.6).r; let up = n.y * 0.5 + 0.5; return (1.0 - 0.34 * sat((a - y) / 4.0) * mix(1.0, 0.6, up)) * (1.0 - 0.50 * sat((b - y) / 26.0));
}
fn ambient(n: vec3f) -> vec3f { let u = n.y * 0.5 + 0.5; let a = mix(F.bounce.rgb * vec3f(1.08, 1.0, 0.90), mix(F.hor.rgb, F.top.rgb, 0.46), smoothstep(0.0, 1.0, u)); return mix(a, vec3f(dot(a, vec3f(0.3, 0.55, 0.15))), 0.30) * 1.82 + F.size.w * 0.5; }
fn cascade(p: vec3f, n: vec3f, m: mat4x4f, layer: i32, texel: f32) -> f32 {
  let q = m * vec4f(p + n * texel * 1.7, 1.0); let uv = q.xy * vec2f(0.5, -0.5) + 0.5;
  if (any(uv < vec2f(0.003)) || any(uv > vec2f(0.997)) || q.z > 1.0) { return -1.0; }
  let dim = f32(textureDimensions(shadowTex).x); let s = 1.0 / dim; let z = q.z - 0.0006;
  if (LITE) { return textureSampleCompareLevel(shadowTex, shadowSmp, uv, layer, z); }
  // First look round for what blocks the sun, then blur by how far away it is: crisp where a foot
  // meets the pavement, wide and soft under a tower. Each pixel turns the pattern to its own angle.
  let a0 = gDith * 6.2832; let turn = mat2x2f(cos(a0), sin(a0), -sin(a0), cos(a0)); let reach = clamp(0.16 / texel, 2.0, 5.5); var hit = 0.0; var gap = 0.0;
  for (var k = 0; k < 8; k++) { let g = f32(k) * 2.399963; let o = turn * vec2f(cos(g), sin(g)) * sqrt((f32(k) + 0.5) / 8.0) * reach; let b = textureLoad(shadowTex, vec2i(clamp((uv + o * s) * dim, vec2f(0.0), vec2f(dim - 1.0))), layer, 0); if (b < z) { gap += z - b; hit += 1.0; } }
  if (hit < 0.5) { return textureSampleCompareLevel(shadowTex, shadowSmp, uv, layer, z); } if (hit > 7.5) { return 0.0; }
  let r = clamp(0.8 + gap / hit * 680.0 * 0.024 / texel, 0.9, reach * 1.35); var sum = 0.0;
  for (var k = 0; k < 12; k++) { let g = f32(k) * 2.399963; let o = turn * vec2f(cos(g), sin(g)) * sqrt((f32(k) + 0.5) / 12.0) * r; sum += textureSampleCompareLevel(shadowTex, shadowSmp, uv + o * s, layer, z); }
  return smoothstep(0.0, 1.0, sum / 12.0);
}
fn shadow(p: vec3f, n: vec3f) -> f32 {
  let d = distance(p, F.eye.xyz);
  if (d < F.casc.x * 1.7) { let a = cascade(p, n, F.sh0, 0, F.casc.z); if (a >= 0.0) { return a; } }
  let b = cascade(p, n, F.sh1, 1, F.casc.w); if (b < 0.0) { return 1.0; }
  return mix(b, 1.0, smoothstep(F.casc.y * 1.3, F.casc.y * 1.9, d));
}
// Ripples bend sunlight into a net of bright threads. Sines folded into each other a few times draw it.
fn caustic(q: vec2f, t: f32) -> f32 {
  let w = noise(q * 0.031 + t * 0.004).rg * 1.6; let p = (q + w) * 3.1416; var i = p; var c = 0.0; let n = select(4, 3, LITE);
  for (var k = 0; k < n; k++) { let u = t * (1.0 - 3.5 / f32(k + 1)); i = p + vec2f(cos(u - i.x) + sin(u + i.y), sin(u - i.y) + cos(u + i.x)); c += 1.0 / length(vec2f((p.x % 6.2832 + 6.2832) / (sin(i.x + u) * 200.0), (p.y % 6.2832 + 6.2832) / (cos(i.y + u) * 200.0)) + 0.004); }
  return pow(sat(c / f32(n) * 0.0085), 1.7) * 2.2;
}
// Sun thrown up off the harbour: a moving net of light on quay walls, hulls and the undersides of piers.
fn dockLight(p: vec3f, n: vec3f) -> vec3f {
  let up = p.y + 1.5; if (p.z < 1046.0 || up > 6.0 || F.sun.w < 0.02) { return vec3f(0.0); }
  let face = sat(0.75 - n.y) * smoothstep(1046.0, 1066.0, p.z); if (face <= 0.0) { return vec3f(0.0); } let c = caustic(vec2f(p.x * 0.9 + p.z * 0.5, p.y * 1.5 + p.z * 0.4) * 0.34, F.eye.w * 0.55); return F.sunCol.rgb * F.sun.w * (c * 0.55 + 0.03) * face * exp(-max(up, 0.0) * 0.42) * cloudShade(p);
}
// The same view flipped at the waterline, bent by the slope of the surface.
fn planar(p: vec3f, n: vec3f, rough: f32) -> vec4f {
  if (F.mir.z < 0.5 || abs(p.y - F.mir.x) > 0.45) { return vec4f(0.0); }
  let c = F.vp * vec4f(p.x, F.mir.x, p.z, 1.0); let fw = normalize(vec3f(F.look.x, 0.0, F.look.z) + 1e-5); let right = vec3f(-fw.z, 0.0, fw.x); let uv = c.xy / c.w * vec2f(0.5, -0.5) + 0.5 + vec2f(dot(n, right) * 0.42, dot(n, fw) * -0.85);
  return vec4f(textureSampleLevel(mirrorTex, edge, clamp(uv, vec2f(0.003), vec2f(0.997)), rough * 9.0).rgb, 1.0);
}
// A face turning away from the sun fades into its own shade before the shadow map's edges can show on it.
fn sunlight(p: vec3f, n: vec3f) -> f32 { let k = smoothstep(-0.10, 0.16, dot(n, F.sun.xyz)); if (k <= 0.0) { return 0.0; } return shadow(p, n) * cloudShade(p) * k; }
// Street lamps stand at known places on every pavement, so their light can be computed instead of listed.
var<private> glint: vec3f;
// Hooded lamps: a pool below, little above. R and gloss add their streaks on wet ground.
fn lamps(p: vec3f, n: vec3f, R: vec3f, gloss: f32) -> vec3f {
  glint = vec3f(0.0); let k = F.sunCol.w * F.sky.z; if (k < 0.02 || p.x < 0.0 || p.z < 0.0 || p.x > 1152.0 || p.z > 1056.0) { return vec3f(0.0); }
  var sum = vec3f(0.0); let cell = floor(p.xz / PITCH); let c = (cell + 0.5) * PITCH; let l = p.xz - c;
  for (var s = 0; s < 4; s++) {
    let a = f32(s) * 1.5707963; let d = vec2f(-sin(a), -cos(a)); let r = vec2f(cos(a), -sin(a));
    var o = vec2f(0.0); var t = dot(l, r); if (dot(l, d) < -20.0) { o = -d * PITCH; }
    let q = l - o; t = dot(q, r); let u = clamp(round((t + 30.0) / 24.0), 0.0, 2.0) * 24.0 - 30.0; let at = c + o + d * 41.0 + r * u; let z = zones[clamp(u32((c.x + o.x) / PITCH), 0u, 11u) + 12u * clamp(u32((c.y + o.y) / PITCH), 0u, 10u)];
    let v = vec3f(at.x, 4.9 + groundH(at), at.y) - p; let dd = dot(v, v); let l1 = normalize(v); let w = 1.0 / (1.0 + dd * 0.12) * smoothstep(420.0, 60.0, dd) * mix(0.10, 1.0, smoothstep(-0.10, 0.62, l1.y));
    let col = select(vec3f(1.0, 0.66, 0.30), select(vec3f(1.0, 0.32, 0.75), vec3f(0.30, 0.75, 1.0), (s & 1) == 1), z == 4u);
    sum += col * w * (0.30 + 0.70 * max(dot(n, l1), 0.0)); if (gloss > 0.0) { let flat_ = normalize(vec3f(l1.x, l1.y * 0.55, l1.z)); let r2 = normalize(vec3f(R.x, R.y * 0.55, R.z)); glint += col * pow(max(dot(r2, flat_), 0.0), mix(60.0, 500.0, gloss)) * gloss / (1.0 + dd * 0.004); }
  }
  glint *= k * 2.6; return sum * k * 5.2;
}
// The Underline has no sky: its light comes from neon tubes along both walls.
fn deep(p: vec3f) -> f32 { return smoothstep(-0.6, -4.0, p.y) * step(p.z, 1066.0); }
fn neon(p: vec3f, n: vec3f) -> vec3f { let along = select(p.z, p.x, abs(p.z - 624.0) < 6.4); let k = along / 12.0; let c = 0.5 + 0.5 * cos(6.2832 * (vec3f(0.0, 0.35, 0.62) + floor(k) * 0.27)); let c2 = 0.5 + 0.5 * cos(6.2832 * (vec3f(0.0, 0.35, 0.62) + (floor(k) + 1.0) * 0.27)); let col = mix(c, c2, smoothstep(0.7, 1.0, fract(k))) * vec3f(1.0, 0.75, 1.0) + vec3f(0.22, 0.13, 0.06); return col * (0.55 + 0.45 * smoothstep(-7.2, -2.5, p.y)) * (0.62 + 0.30 * n.y) * 0.85 * F.sky.z; }
fn groundH(p: vec2f) -> f32 { let d = distance(p, vec2f(125.0, 115.0)); return 75.0 * (1.0 - smoothstep(20.0, 390.0, d)); }
fn fogged(c: vec3f, p: vec3f) -> vec3f {
  let v = p - F.eye.xyz; let d = length(v); let dir = v / max(d, 0.001); if (!LITE && F.eye.y < -1.52 && F.eye.z > 1068.0) { let t = exp(-d * vec3f(0.34, 0.095, 0.070)); let web = caustic(p.xz * 0.30, F.eye.w * 0.8) * exp(-max(-1.5 - p.y, 0.0) * 0.12) * step(p.y, -1.5); return c * t * (1.0 + web * 1.4 * F.sun.w) + (vec3f(0.006, 0.115, 0.135) * (0.25 + F.sun.w) + F.sunCol.rgb * vec3f(0.01, 0.05, 0.05) * pow(sat(dir.y), 2.0)) * (1.0 - t); } let h = exp(-max(min(p.y, F.eye.y), 0.0) * 0.012);
  let f = 1.0 - exp(-pow(d * F.hor.w * mix(0.55, 1.0, h), 1.25)); let s = pow(max(dot(dir, F.sun.xyz), 0.0), 8.0);
  let far = mix(F.hor.rgb, F.top.rgb, sat(dir.y * 0.8 + 0.24)) + F.sunCol.rgb * s * 0.10; let blue = 1.0 - exp(-d * vec3f(0.00006, 0.00014, 0.00034) * F.sun.w); return min(mix(mix(c, far, blue), far, sat(f)), vec3f(90.0));
}
// March the mirror ray through last frame's picture. Returns colour and confidence.
fn onScreen(p: vec3f, R: vec3f, rough: f32) -> vec4f {
  if (LITE || F.peye.w < 0.5) { return vec4f(0.0); }
  let dim = vec2f(textureDimensions(prevTex)); var t = 0.18; var last = 0.0;
  for (var k = 0; k < 20; k++) {
    let q = p + R * t; let c = F.pvp * vec4f(q, 1.0); if (c.w < 0.05) { break; } let uv = c.xy / c.w * vec2f(0.5, -0.5) + 0.5; if (any(uv < vec2f(0.0)) || any(uv > vec2f(1.0))) { break; }
    let d = distance(q, F.peye.xyz); let z = textureLoad(prevTex, vec2i(uv * dim), 0).a;
    if (d > z + 0.03 && d - z < (t - last) * 1.6 + 0.35) {
      var lo = last; var hi = t; for (var i = 0; i < 5; i++) { let m = (lo + hi) * 0.5; let e = p + R * m; let g = F.pvp * vec4f(e, 1.0); let w = g.xy / g.w * vec2f(0.5, -0.5) + 0.5; if (distance(e, F.peye.xyz) > textureLoad(prevTex, vec2i(clamp(w, vec2f(0.0), vec2f(0.999)) * dim), 0).a) { hi = m; } else { lo = m; } }
      let e = F.pvp * vec4f(p + R * hi, 1.0); let w = e.xy / e.w * vec2f(0.5, -0.5) + 0.5; let b = min(w, 1.0 - w); let col = textureSampleLevel(prevTex, edge, w, min(0.5 + rough * 9.0 + rough * hi * 0.4, 5.0)).rgb; return vec4f(col, smoothstep(0.0, 0.10, b.x) * smoothstep(0.0, 0.10, b.y) * smoothstep(75.0, 35.0, hi));
    }
    last = t; t = t * 1.33 + 0.02;
  }
  return vec4f(0.0);
}
// Bend a normal by a height in metres, using screen derivatives. Works for any pattern without tangents.
fn relief(n: vec3f, dx: vec3f, dy: vec3f, hx: f32, hy: f32) -> vec3f { let a = cross(dy, n); let b = cross(n, dx); let det = dot(dx, a); let g = sign(det) * (hx * a + hy * b); let m = max(abs(det), 1e-9); let r = g / m; return normalize(n - r / max(1.0, length(r) / 1.2)); }
fn lawn(p: vec2f, dry: bool) -> vec3f { let b = nz(p, 0.013); let m = nz(p, 0.11); if (dry) { return mix(vec3f(0.205, 0.205, 0.052), vec3f(0.300, 0.205, 0.080), b.g) * (0.78 + 0.44 * m.g); } return mix(vec3f(0.050, 0.140, 0.022), vec3f(0.122, 0.215, 0.038), b.r) * (0.78 + 0.44 * m.g); }
// thin: how much light comes through from behind. fuzz: cloth and fur glow at grazing angles. hair: strands instead of a sheet. rim: edge light.
struct Surf { albedo: vec3f, rough: f32, metal: f32, glow: vec3f, ao: f32, sss: f32, coat: f32, h: f32, thin: f32, fuzz: f32, hair: f32, rim: f32 };
fn surf(a: vec3f, r: f32) -> Surf { return Surf(a, r, 0.0, vec3f(0.0), 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0); }
fn ggx(n: vec3f, h: vec3f, nl: f32, nv: f32, rough: f32) -> f32 { let a = max(rough * rough, 0.003); let nh = max(dot(n, h), 0.0); let D = a * a / (PI * pow(nh * nh * (a * a - 1.0) + 1.0, 2.0)); let k = (rough + 1.0) * (rough + 1.0) * 0.125; return min(D / ((max(nl, 0.0) * (1.0 - k) + k) * (nv * (1.0 - k) + k) * 4.0), 60.0) * max(nl, 0.0); }
fn shade(s: Surf, p: vec3f, n: vec3f, g: vec3f, v: vec3f, sh: f32) -> vec3f {
  let L = F.sun.xyz; let H = normalize(L + v); let nl = dot(n, L); let nv = max(dot(n, v), 0.02); let dk = deep(p); let sky = openSky(p, g);
  // Subsurface: light entering a living surface comes back a little further on, and red travels furthest.
  let w = mix(vec3f(0.10), vec3f(0.46, 0.20, 0.13), s.sss); let gl = dot(g, L); let bent = vec3f(mix(nl, gl, s.sss * 0.55), mix(nl, gl, s.sss * 0.25), nl);
  let dif = clamp((bent + w) / (1.0 + w), vec3f(0.0), vec3f(1.0)) * mix(vec3f(sh), vec3f(1.0), s.sss * vec3f(0.20, 0.10, 0.07)); let f0 = mix(vec3f(0.04), s.albedo, s.metal); let vh = max(dot(v, H), 0.0); let fr = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
  let base = s.albedo * (1.0 - s.metal); let ao = s.ao * sky; var c = base * F.sunCol.rgb * dif;
  if (s.hair > 0.0) { // Strands: one white streak, one coloured, both across the fall of the hair.
    let t0 = normalize(cross(n, normalize(cross(vec3f(0.02, 1.0, 0.05), g)))); let t1 = normalize(t0 + n * 0.10); let t2 = normalize(t0 - n * 0.16); let a = dot(t1, H); let b = dot(t2, H); let k = sat(nl * 1.6 + 0.35) * sh; c += F.sunCol.rgb * k * (pow(max(1.0 - a * a, 0.0), 70.0) * 0.055 + s.albedo * pow(max(1.0 - b * b, 0.0), 16.0) * 0.42);
    let sk = normalize(vec3f(-v.x, 1.2, -v.z) + v); let e = dot(t1, sk); c += dome(vec3f(0.0, 1.0, 0.0)) * pow(max(1.0 - e * e, 0.0), 26.0) * (0.020 + s.albedo * 0.22) * ao;
  } else { c += fr * ggx(n, H, nl, nv, s.rough) * sh * F.sunCol.rgb; }
  let am = ambient(n); c += base * am * ao * mix(1.0, 0.42, dk); c += base * s.albedo * F.sunCol.rgb * 0.075 * sat(0.6 - n.y * 0.5) * sky * (1.0 - dk);
  c += base * F.sunCol.rgb * s.sss * (1.0 - s.thin) * (pow(max(dot(-v, L), 0.0), 3.0) * 0.75 + 0.10) * sh * (1.0 - smoothstep(0.0, 0.3, s.thin));
  if (s.thin > 0.02) { // Ears, petals, wax and gel lit from behind.
    let back = pow(sat(dot(-v, normalize(L + n * 0.45))), 2.4) * 1.5 + 0.22 * sat(-nl + 0.35); let lit = select(sh, shadow(p + L * 0.16, L), nl < 0.12); let through = mix(s.albedo, s.albedo * s.albedo * 1.6 + vec3f(0.10, 0.012, 0.004) * lum(s.albedo), 0.6); c += through * F.sunCol.rgb * back * s.thin * lit * 1.25 + through * am * s.thin * 0.30 * sky;
  }
  if (s.fuzz > 0.0) { let f = pow(1.0 - nv, 2.6) * s.fuzz; c += mix(s.albedo, vec3f(lum(s.albedo)) + 0.05, 0.35) * f * (am * ao * 0.95 + F.sunCol.rgb * dif * 0.42); }
  let wetFloor = g.y > 0.9 && s.rough < 0.36 && s.metal < 0.5; let fe = select(f0, vec3f(0.115), wetFloor) + (max(vec3f(1.0 - s.rough), f0) - f0) * pow(1.0 - nv, 5.0); let cf = s.coat * (0.045 + 0.955 * pow(1.0 - max(dot(g, v), 0.0), 5.0)); let R = reflect(-v, normalize(mix(g, n, select(1.0, 0.30, s.rough < 0.35 && s.metal < 0.5)))); let sharp = (s.rough < 0.36 || s.coat > 0.0) && s.hair <= 0.0;
  if (sharp) {
    var hit = vec4f(0.0); if (wetFloor) { hit = planar(p, normalize(mix(g, n, 0.45)) - g, s.rough); } var e = vec3f(0.0); if (hit.a < 0.5) { e = around(R, p, 0.012 + s.rough * 0.30 + select(0.0, 0.14, wetFloor)); e = mix(e, am * 0.8, s.rough * 0.8) * mix(1.0, 0.25, dk) * mix(0.55, 1.0, sky); if (s.coat <= 0.0) { hit = onScreen(p + g * 0.03, R, s.rough); } } e = mix(e, hit.rgb, hit.a);
    c += e * fe * mix(s.ao, 1.0, s.metal * 0.65) * mix(1.1, mix(0.6, 1.0, s.metal), s.rough) * select(1.0, 2.7, wetFloor); if (s.coat > 0.0) { let rc = reflect(-v, g); c = c * (1.0 - cf) + mix(around(rc, p, 0.05) * mix(0.55, 1.0, sky), hit.rgb, hit.a) * cf + F.sunCol.rgb * ggx(g, H, dot(g, L), nv, 0.10) * 0.05 * sh * s.coat; }
  } else { c += mix(dome(R), am, s.rough) * fe * ao * mix(1.1, mix(0.45, 0.95, s.metal), s.rough) * mix(1.0, 0.4, dk); }
  if (dk > 0.0) { c += base * neon(p, n) * dk * s.ao; } c += base * dockLight(p, g) * s.ao; c += base * lamps(p, n, R, select(0.0, sat(1.3 - s.rough * 3.0), wetFloor && g.y > 0.9)) * s.ao + glint;
  // Fresnel rim: the sky wraps round every silhouette, and the sun burns along edges it stands behind.
  let e4 = pow(1.0 - nv, 4.0); let rim = e4 * sat(n.y * 0.6 + 0.5); c += base * rim * F.top.rgb * 0.30 * ao; if (s.rim > 0.0) { let e3 = pow(1.0 - max(dot(g, v), 0.0), 3.0) * s.rim * (1.0 - s.metal * 0.6); c += (base * 0.75 + 0.035) * e3 * mix(F.hor.rgb, F.top.rgb, 0.5) * 0.85 * ao * sat(g.y * 0.5 + 0.65) + (base + 0.05) * e3 * F.sunCol.rgb * sat(dot(-v, L) * 0.75 + 0.35) * sat(gl + 0.45) * sh * 0.85; }
  return c + s.glow;
}
