// The one continuous street, pavement, lawn and hillside. Markings come from position, not textures.
struct G { @builtin(position) pos: vec4f, @location(0) wp: vec3f };
@vertex fn vs(@location(0) p: vec3f) -> G { var o: G; o.wp = p; o.pos = F.vp * vec4f(p, 1.0); return o; }
@group(1) @binding(0) var<uniform> casc: vec4u;
@vertex fn vsShadow(@location(0) p: vec3f) -> @builtin(position) vec4f { if (casc.x == 0u) { return F.sh0 * vec4f(p, 1.0); } return F.sh1 * vec4f(p, 1.0); }
fn line(d: f32, w: f32, aa: f32) -> f32 { return 1.0 - smoothstep(w - aa, w + aa, abs(d)); }
@fragment fn fs(o: G) -> @location(0) vec4f {
  setPix(o.wp); let p = o.wp; let dn = normalize(cross(dpdx(p), dpdy(p))); var n = dn * sign(dn.y + 0.0001); let v = normalize(F.eye.xyz - p); let dist = distance(p, F.eye.xyz); let aa = max(fwidth(p.x) + fwidth(p.z), 0.01) * 0.6; let big = nz(p.xz, 0.013); let med = nz(p.xz, 0.11); let fine = nz(p.xz, 0.9);
  var s = Surf(vec3f(0.3), 0.9, 0.0, vec3f(0.0), 1.0, 0.0); let inside = p.x > -7.6 && p.x < 1159.6 && p.z > -7.6 && p.z < 1068.0;
  if (abs(n.y) < 0.35 && p.y < 0.3) { s.albedo = vec3f(0.34, 0.32, 0.31) * (0.8 + 0.3 * med.r); }
  else if (!inside) {
    let sand = smoothstep(2.0, -2.0, p.y) ; s.albedo = mix(mix(vec3f(0.060, 0.155, 0.030), vec3f(0.135, 0.205, 0.045), big.r), vec3f(0.32, 0.29, 0.24), smoothstep(0.90, 0.75, n.y)) * (0.75 + 0.5 * med.g); s.albedo = mix(s.albedo, vec3f(0.50, 0.42, 0.28), sand * step(1060.0, p.z));
  } else {
    let kx = floor(p.x / PITCH + 0.5); let kz = floor(p.z / PITCH + 0.5); let rx = p.x - kx * PITCH; let rz = p.z - kz * PITCH; let gx = abs(rx); let gz = abs(rz); let onx = gx < 7.0; let onz = gz < 7.0; let cx = clamp(u32(p.x / PITCH), 0u, 11u); let cz = clamp(u32(p.z / PITCH), 0u, 10u); let zone = zones[cx + 12u * cz]; let low = p.y < -2.0;
    if (onx || onz) {
      s.albedo = mix(vec3f(0.060, 0.061, 0.068), vec3f(0.095, 0.093, 0.095), med.r * 0.7 + fine.b * 0.35); if (zone == 9u) { s.albedo = mix(s.albedo, vec3f(0.22, 0.17, 0.11), 0.55); } if (zone == 5u) { s.albedo *= vec3f(0.92, 0.95, 1.10); } let crack = smoothstep(0.030, 0.0, abs(nz(p.xz, 0.045).r - 0.5)) * step(0.55, big.g); s.albedo *= 1.0 - 0.35 * crack; s.rough = 0.88;
      let wear = 0.72 + 0.28 * smoothstep(0.25, 0.6, fine.r + med.g * 0.3); var m = 0.0; var yel = 0.0;
      if (low) { let t = select(p.x, p.z, onx); s.albedo = mix(vec3f(0.20, 0.16, 0.24), vec3f(0.15, 0.20, 0.26), step(0.5, fract(p.x * 0.5) ) * step(0.5, fract(p.z * 0.5)) + 0.3 * step(0.5, fract(p.x * 0.5 + 0.5))); m = line(select(rz, rx, onx), 0.06, aa) * step(0.5, fract(t * 0.25)); }
      else if (!(onx && onz)) {
        let along = select(p.x, p.z, onx); let across = select(rz, rx, onx); let end = select(gx, gz, onx);
        if (end > 14.5) { yel = max(line(across - 0.13, 0.055, aa), line(across + 0.13, 0.055, aa)); m = line(abs(across) - 6.55, 0.06, aa); if (zone == 9u) { yel = line(across, 0.06, aa) * step(0.5, fract(along * 0.125)); m = 0.0; } }
        if (end > 8.2 && end < 11.6) { m = step(0.5, fract(across * 0.72 + 0.25)) * step(abs(across), 6.3); }
        if (abs(end - 12.8) < 0.22 && across * select(1.0, -1.0, onx) * sign(select(rx, rz, onx)) < 0.0) { m = step(abs(across), 6.4); }
      }
      s.albedo = mix(s.albedo, vec3f(0.78, 0.78, 0.74), m * wear); s.albedo = mix(s.albedo, vec3f(0.85, 0.52, 0.06), yel * wear);
      let cover = distance(vec2f(rx - 2.2, fract(p.z / 32.0) * 32.0 - 16.0), vec2f(0.0)); if (onx && !low && cover < 0.42) { s.albedo = vec3f(0.10) * (0.7 + 0.5 * step(0.5, fract(p.x * 9.0)) * step(0.5, fract(p.z * 9.0))); s.metal = 0.6; s.rough = 0.5; }
    } else {
      let e = min(gx, gz); if (e < 7.35) { s.albedo = vec3f(0.36, 0.35, 0.33); }
      else if (e < 11.0) { let q = fract(p.xz / 1.5); let g = smoothstep(0.0, 0.025 + aa, min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y))); let id = floor(p.xz / 1.5); var c = vec3f(0.335, 0.315, 0.29); if (zone == 4u) { c = vec3f(0.20, 0.18, 0.26); } if (zone == 5u) { c = vec3f(0.47, 0.42, 0.36); } if (zone == 2u || zone == 6u) { c = vec3f(0.28, 0.275, 0.265); } if (zone == 7u) { c = vec3f(0.33, 0.30, 0.25); } s.albedo = c * (0.90 + 0.14 * hash2(id)) * mix(0.62, 1.0, max(g, sat(dist * 0.012))) * (0.88 + 0.22 * med.r); let gum = nz(p.xz, 0.37).b; s.albedo *= 1.0 - 0.22 * step(0.93, gum); if (zone == 9u) { s.albedo = mix(vec3f(0.24, 0.30, 0.09), vec3f(0.35, 0.26, 0.15), med.r); } }
      else { let lawn = mix(vec3f(0.062, 0.175, 0.026), vec3f(0.135, 0.245, 0.042), big.r) * (0.72 + 0.50 * fine.g); if (zone == 0u || zone == 4u) { s.albedo = vec3f(0.27, 0.26, 0.25) * (0.85 + 0.25 * med.r); } else if (zone == 2u || zone == 6u) { s.albedo = mix(vec3f(0.26, 0.26, 0.26), vec3f(0.33, 0.30, 0.26), med.r); } else if (zone == 9u) { s.albedo = mix(vec3f(0.20, 0.23, 0.05), vec3f(0.30, 0.20, 0.085), big.g) * (0.72 + 0.5 * fine.g); } else { s.albedo = lawn; n = normalize(n + vec3f(fine.r - 0.5, 0.0, fine.g - 0.5) * 0.4); } }
    }
  }
  if (p.y > 30.0) { s.albedo = mix(s.albedo, vec3f(0.80, 0.84, 0.90), smoothstep(52.0, 80.0, p.y + med.r * 16.0) * smoothstep(0.7, 0.9, n.y) * 0.0); }
  let wet = F.bounce.w; if (wet > 0.01) { let pud = smoothstep(0.62 - wet * 0.26, 0.70 - wet * 0.2, nz(p.xz, 0.031).r) * step(0.92, n.y) * wet; s.albedo *= 1.0 - 0.42 * wet; s.rough = mix(mix(s.rough, 0.42, wet), 0.03, pud); if (pud > 0.05 && F.sky.x > 0.1) { let q = p.xz * 1.6; let id = floor(q); let h = hash2(id + floor(F.eye.w * 2.2 + hash2(id) * 3.0)); let r = length(fract(q) - 0.5); let ph = fract(F.eye.w * 2.2 + hash2(id) * 3.0); n = normalize(n + vec3f((fract(q) - 0.5) / max(r, 0.05), 0.0).xzy * sin(clamp((r - ph * 0.5) * 40.0, -3.14, 3.14)) * 0.10 * pud * (1.0 - ph) * step(0.4, h)); } }
  let c = shade(s, p, n, v, shadow(p, n)); return vec4f(fogged(c, p), 1.0);
}
// Harbour water.
@vertex fn vsWater(@builtin(vertex_index) k: u32) -> G { var q = array<vec2f, 6>(vec2f(-2600.0, 1068.2), vec2f(3800.0, 1068.2), vec2f(3800.0, 5000.0), vec2f(-2600.0, 1068.2), vec2f(3800.0, 5000.0), vec2f(-2600.0, 5000.0)); var o: G; o.wp = vec3f(q[k].x, -1.5, q[k].y); o.pos = F.vp * vec4f(o.wp, 1.0); return o; }
@fragment fn fsWater(o: G) -> @location(0) vec4f {
  let p = o.wp; let v = normalize(F.eye.xyz - p); let t = F.eye.w; let far = sat(distance(p, F.eye.xyz) * 0.004); let a = noise(p.xz * 0.021 + vec2f(t * 0.010, t * 0.006)).rg + noise(p.xz * 0.073 - vec2f(t * 0.017, -t * 0.012)).gr * 0.6 + noise(p.xz * 0.31 + vec2f(t * 0.05, 0.0)).rg * 0.25 - 0.92; let n = normalize(vec3f(a.x * 0.55, 1.0, a.y * 0.55) * vec3f(1.0 - far * 0.7, 1.0, 1.0 - far * 0.7)); let nv = max(dot(n, v), 0.02); let fr = 0.03 + 0.97 * pow(1.0 - nv, 5.0); let R = reflect(-v, n); let deep = mix(vec3f(0.008, 0.085, 0.115), vec3f(0.02, 0.20, 0.22), sat(a.x + 0.5)); let foam = smoothstep(3.2, 0.2, p.z - 1068.0 - noise(p.xz * 0.05 + t * 0.02).r * 3.0) * smoothstep(0.42, 0.62, noise(p.xz * 0.16 + t * 0.03).r) + smoothstep(1.55, 1.95, a.x + a.y + 1.0) * 0.45;
  let sh = shadow(p, n); var c = deep * (ambient(vec3f(0.0, 1.0, 0.0)) + F.sunCol.rgb * 0.35 * sh) ; c = mix(c, skyColor(R, true), fr); c += F.sunCol.rgb * pow(max(dot(R, F.sun.xyz), 0.0), 380.0) * 7.0 * sh * F.sun.w; c = mix(c, vec3f(0.85, 0.92, 0.95) * (ambient(vec3f(0.0, 1.0, 0.0)) + F.sunCol.rgb * 0.5 * sh), foam * 0.8); return vec4f(fogged(c, p), 1.0);
}
struct S { @builtin(position) pos: vec4f, @location(0) uv: vec2f };
@vertex fn vsSky(@builtin(vertex_index) k: u32) -> S { let q = vec2f(f32((k << 1u) & 2u), f32(k & 2u)); var o: S; o.pos = vec4f(q * 2.0 - 1.0, 0.0, 1.0); o.uv = q * 2.0 - 1.0; return o; }
@fragment fn fsSky(o: S) -> @location(0) vec4f { if (F.fx.w > 0.5) { return vec4f(F.fx.rgb, 1.0); } let q = F.ivp * vec4f(o.uv, 0.5, 1.0); let d = normalize(q.xyz / q.w - F.eye.xyz); var c = skyColor(d, false); let f = sat(1.0 - abs(d.y) * mix(14.0, 2.4, sat(F.hor.w * 260.0))); return vec4f(mix(c, F.hor.rgb, f * 0.85), 1.0); }
// Rain streaks fall through a box that follows the camera.
struct R { @builtin(position) pos: vec4f, @location(0) a: f32 };
@vertex fn vsRain(@builtin(vertex_index) k: u32, @builtin(instance_index) i: u32) -> R { let h = vec3f(hash1(f32(i) * 0.71), hash1(f32(i) * 1.37 + 3.1), hash1(f32(i) * 2.11 + 9.7)); let box = vec3f(26.0, 18.0, 26.0); let vel = vec3f(F.wind.x * 0.5, -21.0 - h.x * 6.0, F.wind.z * 0.5); let q = h * box + vel * F.eye.w; let p = (fract((q - F.eye.xyz) / box) - 0.5) * box + F.eye.xyz; let d = normalize(vel); let side = normalize(cross(d, p - F.eye.xyz)) * 0.006; let far = k == 1u || k == 2u || k == 4u; let right = k == 2u || k == 4u || k == 5u; let corner = p + d * select(0.0, 0.62, far) + side * select(-1.0, 1.0, right); var o: R; o.pos = F.vp * vec4f(corner, 1.0); o.a = select(0.0, 1.0, h.y < F.sky.x) * smoothstep(13.0, 6.0, distance(p, F.eye.xyz)) * smoothstep(0.6, 1.8, distance(p, F.eye.xyz)); return o; }
@fragment fn fsRain(o: R) -> @location(0) vec4f { let c = F.hor.rgb * 0.8 + 0.10; return vec4f(c * o.a * 0.34, o.a * 0.22); }
