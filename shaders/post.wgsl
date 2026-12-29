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
  // Horizon search: along two lines through the pixel, how high does the surrounding geometry rise on each side?
  // The open angle left between the horizons is the light a crevice still gets.
  let v = normalize(F.eye.xyz - p); let R = mix(0.75, 3.2, clamp(d / 70.0, 0.0, 1.0)); let sr = clamp(R / d * F.a.x, 0.004, 0.13); let j = fract(52.9829189 * fract(dot(floor(o.pos.xy), vec2f(0.06711056, 0.00583715)))); let j2 = fract(j * 7.31 + 0.37);
  let c0 = F.ivp * vec4f(0.0, 0.0, 0.5, 1.0); let cx = F.ivp * vec4f(1.0, 0.0, 0.5, 1.0); let cy = F.ivp * vec4f(0.0, 1.0, 0.5, 1.0); let right = normalize(cx.xyz / cx.w - c0.xyz / c0.w); let up = normalize(cy.xyz / cy.w - c0.xyz / c0.w); var sum = 0.0;
  for (var k = 0; k < 2; k++) {
    let a = (f32(k) + j) * 1.5707963; let w = right * cos(a) + up * sin(a); let t = w - v * dot(w, v); let axis = normalize(cross(t, v)); let pn = n - axis * dot(n, axis); let ln = max(length(pn), 1e-4); let cn = clamp(dot(pn, v) / ln, -1.0, 1.0); let na = sign(dot(t, pn)) * acos(cn); var hz = vec2f(-1.0);
    for (var s = 0; s < 2; s++) { let e2 = vec2f(cos(a), -sin(a) * F.a.y) * sr * select(-1.0, 1.0, s == 1); for (var i = 0; i < 4; i++) { let f = (f32(i) + 0.25 + 0.75 * j2) / 4.0; let q = posAt(o.uv + e2 * f * f + e2 * 0.02) - p; let l = length(q); let hc = dot(q, v) / max(l, 1e-4); hz[s] = max(hz[s], mix(-1.0, hc, clamp(1.35 - l / R, 0.0, 1.0) * step(0.012 + d * 0.0008, l))); } }
    let h0 = na + max(-acos(hz.x) - na, -1.5707963); let h1 = na + min(acos(hz.y) - na, 1.5707963); let sn = sin(na); sum += ln * 0.25 * ((cn + 2.0 * h0 * sn - cos(2.0 * h0 - na)) + (cn + 2.0 * h1 * sn - cos(2.0 * h1 - na)));
  }
  return vec4f(pow(clamp(sum * 0.5 * 1.06, 0.0, 1.0), 1.25), d / 220.0, 0.0, 1.0);
}
@fragment fn fsBlur(o: S) -> @location(0) vec4f { let e = 1.0 / vec2f(textureDimensions(src)); let c = textureSampleLevel(src, smp, o.uv, 0.0); var s = c.r; var w = 1.0; for (var y = -1; y <= 2; y++) { for (var x = -1; x <= 2; x++) { let q = textureSampleLevel(src, smp, o.uv + (vec2f(f32(x), f32(y)) - 0.5) * e, 0.0); let k = exp(-abs(q.g - c.g) * 220.0 / max(c.g * 60.0, 0.6)); s += q.r * k; w += k; } } return vec4f(s / w, c.g, 0.0, 1.0); }
fn soft(c: vec3f) -> vec3f { let l = max(c.r, max(c.g, c.b)); return c * max(l - 1.0, 0.0) / max(l, 0.001); }
fn tap(uv: vec2f) -> vec3f { var c = textureSampleLevel(src, smp, uv, 0.0).rgb; if (F.c.w > 0.5) { c = min(soft(c * F.a.z * 0.80), vec3f(40.0)); c /= 1.0 + max(c.r, max(c.g, c.b)) * 0.12; } return c; }
// Thirteen taps in five overlapping boxes: small lights grow into round glows without flicker.
@fragment fn fsDown(o: S) -> @location(0) vec4f {
  let e = 1.0 / vec2f(textureDimensions(src)); var s = tap(o.uv) * 0.125; for (var k = 0; k < 4; k++) { let q = vec2f(select(-1.0, 1.0, (k & 1) == 1), select(-1.0, 1.0, k > 1)); let r = select(vec2f(q.x, 0.0), vec2f(0.0, q.x), k > 1); s += tap(o.uv + q * e) * 0.125 + tap(o.uv + q * e * 2.0) * 0.03125 + tap(o.uv + r * e * 2.0) * 0.0625; } return vec4f(s, 1.0);
}
@fragment fn fsUp(o: S) -> @location(0) vec4f { let e = 1.0 / vec2f(textureDimensions(src)); var s = vec3f(0.0); for (var y = -1; y <= 1; y++) { for (var x = -1; x <= 1; x++) { s += textureSampleLevel(src, smp, o.uv + vec2f(f32(x), f32(y)) * e, 0.0).rgb * f32((2 - abs(x)) * (2 - abs(y))); } } return vec4f(s / 16.0, 1.0); }
@group(1) @binding(1) var bloomTex: texture_2d<f32>;
@group(1) @binding(2) var aoTex: texture_2d<f32>;
@group(1) @binding(3) var volTex: texture_2d<f32>;
// The Academy's film response, fitted by Stephen Hill: into the ACES working space, through the
// reference and display curves, and back out. Highlights roll off and lose colour as film does.
fn aces(x: vec3f) -> vec3f {
  let v = mat3x3f(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777) * x; let a = v * (v + 0.0245786) - 0.000090537; let b = v * (0.983729 * v + 0.4329510) + 0.238081;
  return clamp(mat3x3f(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602) * (a / b), vec3f(0.0), vec3f(1.0));
}
// The lit air was worked out at a third of the size; keep only neighbours at this pixel's depth.
fn air(uv: vec2f) -> vec3f { let d = min(distance(posAt(uv), F.eye.xyz), 6000.0); let dim = vec2f(textureDimensions(volTex)); let q = uv * dim - 0.5; let i = floor(q); let f = q - i; var s = vec3f(0.0); var w = 0.0; for (var k = 0; k < 4; k++) { let o = vec2f(f32(k & 1), f32(k >> 1u)); let t = textureLoad(volTex, vec2i(clamp(i + o, vec2f(0.0), dim - 1.0)), 0); let b = mix(1.0 - f, f, o); let u = (b.x * b.y + 0.002) / (0.02 + abs(t.a - d) / max(d, 0.5)); s += t.rgb * u; w += u; } return s / w; }
@fragment fn fsVolBlur(o: S) -> @location(0) vec4f { let e = 1.0 / vec2f(textureDimensions(src)); let c = textureSampleLevel(src, smp, o.uv, 0.0); var s = c.rgb; var w = 1.0; for (var y = -2; y <= 2; y++) { for (var x = -2; x <= 2; x++) { let q = textureSampleLevel(src, smp, o.uv + vec2f(f32(x), f32(y)) * e, 0.0); let k = exp(-abs(q.a - c.a) / max(c.a * 0.06, 0.3)); s += q.rgb * k; w += k; } } return vec4f(s / w, c.a); }
@fragment fn fsFinal(o: S) -> @location(0) vec4f {
  let c2 = o.uv - 0.5; var c = vec3f(0.0); let blur = F.b.x;
  if (F.c.y > 0.001) { let p = posAt(o.uv); let d = distance(p, F.eye.xyz); let coc = clamp(abs(d - F.c.x) / max(d, 0.1) * F.c.y, 0.0, 1.0) * 0.018; var w = 0.0; for (var k = 0; k < 36; k++) { let a = f32(k) * 2.399963; let r = sqrt(f32(k) / 36.0) * coc; let q = textureSampleLevel(src, smp, o.uv + vec2f(cos(a), sin(a) * F.a.y) * r, 0.0).rgb; let l = 1.0 + dot(q, vec3f(0.33)) * 1.5; c += min(q, vec3f(12.0)) * l; w += l; } c /= w; }
  else if (blur > 0.01) { for (var k = 0; k < 7; k++) { c += textureSampleLevel(src, smp, o.uv - c2 * f32(k) * blur * 0.011 * smoothstep(0.12, 0.6, length(c2)), 0.0).rgb; } c /= 7.0; }
  else { c = textureSampleLevel(src, smp, o.uv, 0.0).rgb; }
  let ao = select(1.0, textureSampleLevel(aoTex, smp, o.uv, 0.0).r, F.b.y > 0.5); let lum = dot(c, vec3f(0.3, 0.55, 0.15)) * F.a.z; c *= mix(vec3f(1.0), pow(vec3f(ao), vec3f(1.18, 1.08, 0.94)), mix(1.0, 0.55, smoothstep(0.25, 0.9, lum)));
  if (F.a.w > 0.5) { c += air(o.uv); } c *= F.a.z * 1.56; c = c + textureSampleLevel(bloomTex, smp, o.uv, 0.0).rgb * 0.155;
  var g = aces(c); let l = dot(g, vec3f(0.2126, 0.7152, 0.0722)); g = mix(vec3f(l), g, F.c.z); g = mix(g, g * g * (3.0 - 2.0 * g), 0.30); g = mix(g, g * vec3f(1.03, 1.0, 0.965) + vec3f(-0.004, 0.0, 0.012) * (1.0 - l), 0.8);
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
