// Light in the air. Rays walk from the eye to whatever they hit, ask the shadow map at every step
// whether the sun gets there, and add up what the haze sends back: shafts between towers by day,
// halos under street lamps and coloured haze in the Underline by night.
struct S { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@group(1) @binding(0) var zTex: texture_depth_multisampled_2d;
@vertex fn vs(@builtin(vertex_index) k: u32) -> S { let q = vec2f(f32((k << 1u) & 2u), f32(k & 2u)); var o: S; o.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); o.uv = vec2f(q.x, 1.0 - q.y); return o; }
fn seesSun(p: vec3f, near: bool) -> f32 {
  var q = F.sh1 * vec4f(p, 1.0); if (near) { q = F.sh0 * vec4f(p, 1.0); } let uv = q.xy * vec2f(0.5, -0.5) + 0.5; if (any(uv < vec2f(0.0)) || any(uv > vec2f(1.0)) || q.z > 1.0) { return 1.0; }
  return textureSampleCompareLevel(shadowTex, shadowSmp, uv, select(1, 0, near), q.z - 0.0008);
}
// The nearest street lamp only: its cone of lit air.
fn halo(p: vec3f) -> vec3f {
  if (p.x < 0.0 || p.z < 0.0 || p.x > 1152.0 || p.z > 1056.0) { return vec3f(0.0); } let cell = floor(p.xz / PITCH); let c = (cell + 0.5) * PITCH; let l = p.xz - c; let z = zones[clamp(u32(cell.x), 0u, 11u) + 12u * clamp(u32(cell.y), 0u, 10u)]; var sum = vec3f(0.0);
  for (var s = 0; s < 4; s++) { let a = f32(s) * 1.5707963; let d = vec2f(-sin(a), -cos(a)); let r = vec2f(cos(a), -sin(a)); let u = clamp(round((dot(l, r) + 30.0) / 24.0), 0.0, 2.0) * 24.0 - 30.0; let at = c + d * 41.0 + r * u; let v = vec3f(at.x, 4.9 + groundH(at), at.y) - p; let dd = dot(v, v); if (dd > 170.0) { continue; } let col = select(vec3f(1.0, 0.66, 0.30), select(vec3f(1.0, 0.32, 0.75), vec3f(0.30, 0.75, 1.0), (s & 1) == 1), z == 4u); sum += col * smoothstep(170.0, 20.0, dd) / (0.6 + dd) * mix(0.20, 1.0, smoothstep(-0.05, 0.75, v.y / sqrt(dd))); }
  return sum;
}
@fragment fn fs(o: S) -> @location(0) vec4f {
  let dim = vec2f(textureDimensions(zTex)); let z = textureLoad(zTex, vec2i(o.uv * dim), 0); let q = F.ivp * vec4f(o.uv.x * 2.0 - 1.0, 1.0 - o.uv.y * 2.0, max(z, 1e-6), 1.0); let ray = q.xyz / q.w - F.eye.xyz; let far = length(ray); let d = ray / max(far, 0.001);
  let night = F.sunCol.w * F.sky.z; let under = F.eye.y < -1.0 && F.eye.z < 1066.0; let reach = min(far, select(select(190.0, 75.0, night > 0.4), 60.0, under)); let g = 0.70; let mu = dot(d, F.sun.xyz); let phase = 0.055 + 0.080 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5); let n = 18; let j = ign(o.pos.xy); var sum = vec3f(0.0); var through = 1.0; var last = 0.0;
  let thick = 0.0030 + F.hor.w * 2.2;
  for (var k = 0; k < n; k++) {
    let f = (f32(k) + j) / f32(n); let t = reach * f * sqrt(f); let dt = t - last; last = t; let p = F.eye.xyz + d * t; let h = max(p.y - groundH(p.xz), 0.0); let drift = noise(p.xz * 0.0095 + vec2f(F.eye.w * 0.0035, p.y * 0.013)).r; let rho = thick * exp(-h * 0.022) * (0.35 + 1.3 * drift); let a = exp(-rho * dt);
    var lit = F.sunCol.rgb * phase * seesSun(p, t < F.casc.x * 1.25);
    if (under) { lit = neon(p, vec3f(0.0)) * 0.30 * deep(p); } else if (night > 0.02) { lit += halo(p) * night * 1.5; }
    sum += lit * through * (1.0 - a); through *= a;
  }
  if (!under) { sum *= mix(1.0, cloudShade(F.eye.xyz + d * reach * 0.5), 0.6); }
  return vec4f(sum, min(far, 6000.0));
}
