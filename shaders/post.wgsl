// Ambient occlusion, bloom and the final grade.
@group(0) @binding(0) var<uniform> F: Post;
@group(0) @binding(1) var smp: sampler;
@group(0) @binding(2) var src: texture_2d<f32>;
struct Post { ivp: mat4x4f, vp: mat4x4f, a: vec4f, b: vec4f, c: vec4f, eye: vec4f };
struct S { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vs(@builtin(vertex_index) k: u32) -> S { let q = vec2f(f32((k << 1u) & 2u), f32(k & 2u)); var o: S; o.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); o.uv = vec2f(q.x, 1.0 - q.y); return o; }
@group(1) @binding(0) var depthTex: texture_depth_multisampled_2d;
fn posAt(uv: vec2f) -> vec3f { let s = vec2f(textureDimensions(depthTex)); let z = textureLoad(depthTex, vec2i(clamp(uv, vec2f(0.0), vec2f(0.9999)) * s), 0); let q = F.ivp * vec4f(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, max(z, 1e-6), 1.0); return q.xyz / q.w; }
@fragment fn fsAo(o: S) -> @location(0) vec4f {
  let s = vec2f(textureDimensions(depthTex)); let e = 1.0 / s; let p = posAt(o.uv); let d = distance(p, F.eye.xyz); if (d > 220.0) { return vec4f(1.0, 1.0, 0.0, 1.0); }
  let px = posAt(o.uv + vec2f(e.x * 2.0, 0.0)) - p; let mx = p - posAt(o.uv - vec2f(e.x * 2.0, 0.0)); let py = posAt(o.uv + vec2f(0.0, e.y * 2.0)) - p; let my = p - posAt(o.uv - vec2f(0.0, e.y * 2.0)); let dx = select(mx, px, dot(px, px) < dot(mx, mx)); let dy = select(my, py, dot(py, py) < dot(my, my)); let n = normalize(cross(dy, dx));
  let rot = fract(52.9829189 * fract(dot(floor(o.pos.xy), vec2f(0.06711056, 0.00583715)))) * 6.2831; var sum = 0.0; let R = mix(0.55, 2.2, clamp(d / 60.0, 0.0, 1.0)); let sr = clamp(R / d * F.a.x, 0.004, 0.11);
  for (var k = 0; k < 10; k++) { let a = rot + f32(k) * 2.399963; let r = sqrt((f32(k) + 0.5) / 10.0) * sr; let uv = o.uv + vec2f(cos(a), sin(a) * F.a.y) * r; let q = posAt(uv) - p; let l = length(q); sum += max(dot(q, n) - 0.02 * R - d * 0.0012, 0.0) / (l * l + 0.03 * R) * smoothstep(R * 2.2, R * 0.4, l) * R; }
  return vec4f(clamp(1.0 - sum * 0.23, 0.0, 1.0), d / 220.0, 0.0, 1.0);
}
@fragment fn fsBlur(o: S) -> @location(0) vec4f { let e = 1.0 / vec2f(textureDimensions(src)); let c = textureSampleLevel(src, smp, o.uv, 0.0); var s = c.r; var w = 1.0; for (var y = -1; y <= 2; y++) { for (var x = -1; x <= 2; x++) { let q = textureSampleLevel(src, smp, o.uv + (vec2f(f32(x), f32(y)) - 0.5) * e, 0.0); let k = exp(-abs(q.g - c.g) * 220.0 / max(c.g * 60.0, 0.6)); s += q.r * k; w += k; } } return vec4f(s / w, c.g, 0.0, 1.0); }
fn soft(c: vec3f) -> vec3f { let l = max(c.r, max(c.g, c.b)); return c * max(l - 1.0, 0.0) / max(l, 0.001); }
@fragment fn fsDown(o: S) -> @location(0) vec4f { let e = 1.0 / vec2f(textureDimensions(src)); var s = vec3f(0.0); for (var k = 0; k < 4; k++) { let d = vec2f(select(-1.0, 1.0, (k & 1) == 1), select(-1.0, 1.0, k > 1)) * e; var c = textureSampleLevel(src, smp, o.uv + d, 0.0).rgb; if (F.c.w > 0.5) { c = min(soft(c), vec3f(24.0)); c /= 1.0 + max(c.r, max(c.g, c.b)) * 0.25; } s += c; } return vec4f(s * 0.25, 1.0); }
@fragment fn fsUp(o: S) -> @location(0) vec4f { let e = 1.0 / vec2f(textureDimensions(src)); var s = vec3f(0.0); for (var y = -1; y <= 1; y++) { for (var x = -1; x <= 1; x++) { s += textureSampleLevel(src, smp, o.uv + vec2f(f32(x), f32(y)) * e, 0.0).rgb * f32((2 - abs(x)) * (2 - abs(y))); } } return vec4f(s / 16.0, 1.0); }
@group(1) @binding(1) var bloomTex: texture_2d<f32>;
@group(1) @binding(2) var aoTex: texture_2d<f32>;
// A film curve with a straight middle: contrast in the shadows, a long soft shoulder instead of white-out.
fn curve(x: vec3f) -> vec3f { let m = 0.20; let a = 1.10; let l0 = (1.0 - m) * 0.38 / a; let s0 = m + l0; let s1 = m + a * l0; let c2 = a / (1.0 - s1); let toe = m * pow(x / m, vec3f(1.30)); let lin = m + a * (x - m); let sh = 1.0 - (1.0 - s1) * exp(-c2 * (x - s0)); let w0 = 1.0 - smoothstep(vec3f(0.0), vec3f(m), x); let w2 = step(vec3f(s0), x); return toe * w0 + lin * (1.0 - w0 - w2) + sh * w2; }
fn tone(x: vec3f) -> vec3f { let c = curve(x); let l = max(x.r, max(x.g, x.b)); let k = curve(vec3f(l)).r; let hue = x / max(l, 1e-4) * k; return clamp(mix(c, mix(hue, vec3f(k), smoothstep(1.6, 7.0, l)), 0.45), vec3f(0.0), vec3f(1.0)); }
@fragment fn fsFinal(o: S) -> @location(0) vec4f {
  let c2 = o.uv - 0.5; var c = vec3f(0.0); let blur = F.b.x;
  if (F.c.y > 0.001) { let p = posAt(o.uv); let d = distance(p, F.eye.xyz); let coc = clamp(abs(d - F.c.x) / max(d, 0.1) * F.c.y, 0.0, 1.0) * 0.018; var w = 0.0; for (var k = 0; k < 36; k++) { let a = f32(k) * 2.399963; let r = sqrt(f32(k) / 36.0) * coc; let q = textureSampleLevel(src, smp, o.uv + vec2f(cos(a), sin(a) * F.a.y) * r, 0.0).rgb; let l = 1.0 + dot(q, vec3f(0.33)) * 1.5; c += min(q, vec3f(12.0)) * l; w += l; } c /= w; }
  else if (blur > 0.01) { for (var k = 0; k < 7; k++) { c += textureSampleLevel(src, smp, o.uv - c2 * f32(k) * blur * 0.011 * smoothstep(0.12, 0.6, length(c2)), 0.0).rgb; } c /= 7.0; }
  else { c = textureSampleLevel(src, smp, o.uv, 0.0).rgb; }
  let ao = select(1.0, textureSampleLevel(aoTex, smp, o.uv, 0.0).r, F.b.y > 0.5); let lum = dot(c, vec3f(0.3, 0.55, 0.15)) * F.a.z; c *= mix(vec3f(1.0), pow(vec3f(ao), vec3f(1.18, 1.08, 0.94)), mix(1.0, 0.55, smoothstep(0.25, 0.9, lum)));
  c = c + textureSampleLevel(bloomTex, smp, o.uv, 0.0).rgb * 0.10; c *= F.a.z;
  var g = tone(c); let l = dot(g, vec3f(0.2126, 0.7152, 0.0722)); g = mix(vec3f(l), g, F.c.z); g = mix(g, g * g * (3.0 - 2.0 * g), 0.16); g = mix(g, g * vec3f(1.03, 1.0, 0.965) + vec3f(-0.004, 0.0, 0.012) * (1.0 - l), 0.8);
  g *= 1.0 - dot(c2, c2) * F.b.z; let gr = fract(sin(dot(o.pos.xy + F.b.w, vec2f(12.9898, 78.233))) * 43758.5453) - 0.5; g = pow(max(g, vec3f(0.0)), vec3f(1.0 / 2.2)); return vec4f(g + gr / 255.0, 1.0);
}

@fragment fn fsKeep(o: S) -> @location(0) vec4f { let d = distance(posAt(o.uv), F.eye.xyz); let c = textureSampleLevel(src, smp, o.uv, 0.0).rgb; return vec4f(min(c, vec3f(14.0)), min(d, 6000.0)); }
@fragment fn fsHalf(o: S) -> @location(0) vec4f { let e = 0.5 / vec2f(textureDimensions(src)); return 0.25 * (textureSampleLevel(src, smp, o.uv + e * vec2f(1.0, 1.0), 0.0) + textureSampleLevel(src, smp, o.uv + e * vec2f(-1.0, 1.0), 0.0) + textureSampleLevel(src, smp, o.uv + e * vec2f(1.0, -1.0), 0.0) + textureSampleLevel(src, smp, o.uv + e * vec2f(-1.0, -1.0), 0.0)); }
fn h2(p: vec2f) -> vec2f { let q = vec3f(dot(p, vec2f(127.1, 311.7)), dot(p, vec2f(269.5, 183.3)), dot(p, vec2f(419.2, 371.9))); return fract(sin(q.xy) * 43758.5453); }
fn wrap(p: vec2f, n: f32) -> vec2f { return p - floor(p / n) * n; }
fn cells(u: vec2f, n: f32) -> f32 { let p = u * n; let i = floor(p); let f = fract(p); var m = 1.0; for (var y = -1; y <= 1; y++) { for (var x = -1; x <= 1; x++) { let g = vec2f(f32(x), f32(y)); let o = h2(wrap(i + g, n) + n); m = min(m, length(g + o - f)); } } return 1.0 - m; }
fn value(u: vec2f, n: f32) -> f32 { let p = u * n; let i = floor(p); let f = fract(p); let w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); let a = h2(wrap(i, n) + n * 3.0).x; let b = h2(wrap(i + vec2f(1.0, 0.0), n) + n * 3.0).x; let c = h2(wrap(i + vec2f(0.0, 1.0), n) + n * 3.0).x; let d = h2(wrap(i + vec2f(1.0), n) + n * 3.0).x; return mix(mix(a, b, w.x), mix(c, d, w.x), w.y); }
@fragment fn fsClouds(o: S) -> @location(0) vec4f {
  let u = o.uv; var v = 0.0; var a = 0.5; var n = 5.0; for (var k = 0; k < 6; k++) { v += value(u, n) * a; a *= 0.5; n *= 2.0; }
  let w = cells(u, 9.0) * 0.625 + cells(u, 19.0) * 0.25 + cells(u, 41.0) * 0.125; let e = cells(u, 38.0) * 0.55 + cells(u, 83.0) * 0.28 + cells(u, 171.0) * 0.17;
  var b = 0.0; a = 0.5; n = 4.0; for (var k = 0; k < 6; k++) { b += abs(value(u + v * 0.06, n) * 2.0 - 1.0) * a; a *= 0.55; n *= 2.0; }
  return vec4f(clamp(v * 0.66 + w * 0.42 - 0.03, 0.0, 1.0), clamp(e * 1.15, 0.0, 1.0), clamp(1.0 - b, 0.0, 1.0), 1.0);
}
