// Blades of grass around the camera. No buffers: every tuft works out its own place from its number,
// skips roads, buildings and paving by looking at the roof map, and leans away from the courier.
struct B { @builtin(position) pos: vec4f, @location(0) wp: vec3f, @location(1) c: vec3f, @location(2) t: f32, @location(3) sh: f32, @location(4) open: f32 };
const GAP = 0.185;
fn none() -> B { var o: B; o.pos = vec4f(0.0, 0.0, -9.0, 1.0); return o; }
@vertex fn vs(@builtin(vertex_index) k: u32, @builtin(instance_index) id: u32) -> B {
  let R = F.hero.w; let n = u32(ceil(R * 2.0 / GAP)); let cell = floor(F.eye.xz / GAP) + vec2f(f32(id % n), f32(id / n)) - f32(n) * 0.5; let h = hash2(cell * 0.137 + 3.1); let h2 = fract(h * 91.7); let h3 = fract(h * 733.1);
  let at = (cell + vec2f(h, h2)) * GAP; let to = at - F.eye.xz; let d = length(to); if (d > R || (d > 3.0 && dot(to, F.look.xz) < d * -0.15 * length(F.look.xz))) { return none(); } let far = d / R; if (h3 < far * far * 0.72) { return none(); }
  var dry = false; var y = 0.0; var tall = 0.15;
  if (at.x > 0.0 && at.x < 1152.0 && at.y > 0.0 && at.y < 1056.0) {
    let e = min(abs(at.x - floor(at.x / PITCH + 0.5) * PITCH), abs(at.y - floor(at.y / PITCH + 0.5) * PITCH)); if (e < 11.06) { return none(); } let z = zones[u32(at.x / PITCH) + 12u * u32(at.y / PITCH)]; if (z == 0u || z == 4u || z == 2u || z == 6u) { return none(); }
    if (textureLoad(topTex, vec2i(at / vec2f(1152.0, 1056.0) * 2048.0), 0).r > 0.153) { return none(); } dry = z == 9u; tall = select(select(0.13, 0.20, z == 7u), 0.30, dry); y = groundH(at) + 0.15;
  } else { return none(); }
  let blade = k / 3u; let c = k % 3u; let a = (h + f32(blade) * 0.29) * 6.2832; let hb = fract(h2 * (3.1 + f32(blade) * 7.7)); let off = vec2f(cos(a), sin(a)) * (0.03 + 0.07 * hb); let hi = tall * (0.65 + 0.75 * hb) * (1.0 - 0.5 * far * far); let w = (0.009 + 0.006 * hb) * (1.0 + far * 3.2);
  let root = vec3f(at.x + off.x, y - 0.01, at.y + off.y); let side = vec3f(-sin(a * 1.7), 0.0, cos(a * 1.7)); let gust = noise(root.xz * 0.018 + F.eye.w * 0.035 + F.wind.xz * 0.002).r - 0.45; var lean = vec3f(cos(a), 0.0, sin(a)) * (0.22 + 0.45 * hb) * hi + (vec3f(0.7, 0.0, 0.5) + F.wind.xyz * 0.12) * gust * hi * 1.5;
  let push = root - F.hero.xyz; let pd = length(push.xz); if (abs(push.y) < 0.8 && pd < 0.62) { lean += vec3f(push.x, -0.35, push.z) / max(pd, 0.05) * (0.62 - pd) * 0.55; }
  var p = root + side * select(select(w, -w, c == 1u), 0.0, c == 2u); let tip = c == 2u; if (tip) { p += vec3f(0.0, hi, 0.0) + lean; }
  var o: B; o.wp = p; o.t = select(0.0, 1.0, tip); let base = lawn(root.xz, dry); let flower = tip && h3 > 0.985 && !dry; o.c = base * select(0.62, 1.55, tip) * mix(vec3f(1.0), vec3f(1.22, 1.06, 0.62), o.t * hb * 0.8); if (flower) { o.c = select(select(vec3f(0.95, 0.85, 0.20), vec3f(0.92), hb > 0.35), vec3f(0.85, 0.32, 0.62), hb > 0.75); }
  o.sh = shadow(root + vec3f(0.0, 0.05, 0.0), vec3f(0.0, 1.0, 0.0)); o.open = openSky(root, vec3f(0.0, 1.0, 0.0)); o.pos = F.vp * vec4f(p, 1.0); return o;
}
@fragment fn fs(o: B) -> @location(0) vec4f {
  let up = vec3f(0.0, 1.0, 0.0); let v = normalize(F.eye.xyz - o.wp); let L = F.sun.xyz; let sh = o.sh * cloudShade(o.wp); let t = smoothstep(0.0, 1.0, o.t);
  var c = o.c * (F.sunCol.rgb * sh * (max(L.y, 0.0) * 0.85 + 0.12 + t * pow(max(dot(-v, L), 0.0), 3.0) * 0.9) + ambient(up) * mix(o.open, 1.0, 0.25) * (0.72 + 0.70 * t)); c += o.c * lamps(o.wp, up, up, 0.0) * (0.4 + 0.6 * t); c += F.sunCol.rgb * sh * t * pow(max(dot(reflect(-L, normalize(up + v * 0.3)), v), 0.0), 18.0) * 0.035 * (1.0 + F.bounce.w * 2.0);
  return vec4f(fogged(c, o.wp), 1.0);
}
