// Instanced scene: everything the Blood core places in the world.
struct V { @builtin(position) pos: vec4f, @location(0) wp: vec3f, @location(1) n: vec3f, @location(2) lp: vec3f, @location(3) @interpolate(flat) ln: vec3f, @location(4) @interpolate(flat) id: u32, @location(5) @interpolate(flat) slot: u32, @location(6) ao: f32 };
struct In { @location(0) p: vec4f, @location(1) n: vec4f, @location(2) s: vec4u, @location(3) id: u32 };
fn sway(p: vec3f, k: f32) -> vec3f { let t = F.eye.w; let w = F.wind.xz * 0.012 + 0.012; return vec3f(sin(t * 1.7 + p.x * 0.35 + p.y) * w.x + sin(t * 4.1 + p.z * 1.9) * 0.006, 0.0, cos(t * 1.4 + p.z * 0.31 + p.y) * w.y) * k * (1.0 + length(F.wind.xz) * 0.15); }
fn place(v: In) -> V {
  let i = insts[v.id]; let m = meshes[i.kind & 0xffffu]; let mat = i.kind >> 16u; var l = v.p.xyz * m.h.xyz + m.c.xyz; var o: V;
  let sc = vec3f(length(vec3f(i.r0.x, i.r1.x, i.r2.x)), length(vec3f(i.r0.y, i.r1.y, i.r2.y)), length(vec3f(i.r0.z, i.r1.z, i.r2.z)));
  let rn = normalize(v.n.xyz);
  if (mat == 8u && i.p0 > 0.02) { let q = l * 7.0 + i.p2 * 40.0; let d = sin(q.x * 1.3 + q.y) * sin(q.y * 1.7 + q.z * 1.1) * sin(q.z * 1.9 + q.x); l += rn * min(d, 0.12) * i.p0 * 0.42 * min(max(m.h.x, m.h.z), 0.5); }
  if (mat == 4u && l.y > 0.0) { let h = -0.5 + i.p0 + (l.x * i.p1 + l.z * i.p2) * 1.2 + sin(F.eye.w * 5.0 + l.x * 9.0) * 0.012; l.y = clamp(h, -0.49, 0.5); }
  var w = vec3f(dot(i.r0.xyz, l), dot(i.r1.xyz, l), dot(i.r2.xyz, l)) + vec3f(i.r0.w, i.r1.w, i.r2.w);
  if (mat == 3u && i.p0 < 0.5) { w += sway(w, sat(l.y * 0.35)); }
  let inv = rn / max(sc * sc, vec3f(1e-6)); o.n = normalize(vec3f(dot(i.r0.xyz, inv), dot(i.r1.xyz, inv), dot(i.r2.xyz, inv)));
  o.wp = w; o.lp = l * sc; o.ln = rn; o.id = v.id; o.slot = v.s.x; o.ao = f32(v.s.y) / 255.0; o.pos = F.vp * vec4f(w, 1.0); return o;
}
@vertex fn vs(v: In) -> V { return place(v); }
@group(1) @binding(0) var<uniform> casc: vec4u;
@vertex fn vsShadow(v: In) -> @builtin(position) vec4f { let o = place(v); if (casc.x == 0u) { return F.sh0 * vec4f(o.wp, 1.0); } return F.sh1 * vec4f(o.wp, 1.0); }

fn paint(slot: u32, a: vec3f, b: vec3f) -> Surf {
  var s = Surf(a, 0.55, 0.0, vec3f(0.0), 1.0, 0.0);
  switch (slot) {
    case 1u: { s.albedo = b; } case 2u: { s.albedo = vec3f(0.022, 0.023, 0.028); s.rough = 0.82; } case 3u: { s.albedo = vec3f(0.50, 0.52, 0.55); s.rough = 0.36; s.metal = 0.85; }
    case 4u: { s.albedo = vec3f(0.035, 0.055, 0.075); s.rough = 0.06; } case 5u: { s.albedo = vec3f(1.0, 0.80, 0.45); s.glow = vec3f(1.0, 0.62, 0.24) * (0.35 + 5.0 * F.sunCol.w * F.sky.z); } case 6u: { s.albedo = vec3f(0.8, 0.04, 0.03); s.glow = vec3f(1.0, 0.04, 0.02) * (0.25 + 2.2 * F.sunCol.w); s.rough = 0.25; }
    case 7u: { s.albedo = vec3f(0.92, 0.78, 0.55); } case 8u: { s.albedo = vec3f(0.36, 0.18, 0.075); s.rough = 0.62; } case 9u: { s.albedo = vec3f(0.80, 0.81, 0.80); s.rough = 0.5; } case 10u: { s.albedo = vec3f(0.12, 0.34, 0.07); s.sss = 0.6; s.rough = 0.8; }
    case 11u: { s.albedo = vec3f(0.012, 0.012, 0.014); s.rough = 0.4; } case 12u: { s.albedo = vec3f(0.52, 0.31, 0.15); s.rough = 0.86; } case 13u: { s.albedo = vec3f(0.62, 0.47, 0.26); s.rough = 0.24; } case 14u: { s.albedo = vec3f(0.95, 0.62, 0.18); s.rough = 0.28; s.metal = 0.9; } case 15u: { s.albedo = vec3f(0.95, 0.30, 0.42); s.rough = 0.5; }
    default: {}
  }
  return s;
}
// Window grids, rooms behind the glass and lights that come on in the evening.
fn facade(o: V, i: Inst, a: vec3f, b: vec3f, v: vec3f) -> Surf {
  var s = Surf(a, 0.85, 0.0, vec3f(0.0), 1.0, 0.0); let side = abs(o.ln.x) > 0.5; let u = select(o.lp.x, o.lp.z, side) * select(1.0, -1.0, (o.ln.z > 0.5) || (o.ln.x < -0.5)); let base = o.wp.y - (o.lp.y + i.p3 * 0.5); let y = o.lp.y + i.p3 * 0.5;
  let grain = noise(vec2f(u, y) * 0.11 + i.p1 * 0.01); s.albedo *= 0.88 + 0.24 * grain.r;
  if (abs(o.ln.y) > 0.5) { s.albedo = mix(vec3f(0.20, 0.19, 0.19), a * 0.5, 0.25) * (0.8 + 0.4 * grain.g); return s; }
  let st = u32(i.p0 + 0.5); let half = select(length(vec3f(i.r0.x, i.r1.x, i.r2.x)), length(vec3f(i.r0.z, i.r1.z, i.r2.z)), side) * 0.5;
  var cw = 3.2; var ch = 3.4; var w = vec2f(0.52, 0.56); if (st == 1u) { cw = 2.4; w = vec2f(0.46, 0.66); } if (st == 2u) { cw = 4.2; w = vec2f(0.80, 0.50); } if (st == 3u) { cw = 2.9; w = vec2f(0.60, 0.44); } if (st == 4u) { cw = 1.6; ch = 3.6; w = vec2f(0.95, 0.94); }
  let n = max(round((half * 2.0 - 0.8) / cw), 1.0); let cx = (half * 2.0 - 0.8) / n; let gu = (u + half - 0.4) / cx; let gy = (y - i.p2) / ch; let id = vec2f(floor(gu), floor(gy)); let q = vec2f(fract(gu), fract(gy)) - vec2f(0.5, 0.48);
  if (st != 4u) {
    if (st == 0u || st == 3u) { let br = vec2f(o.lp.x + o.lp.z, y) * vec2f(3.6, 11.0); let row = floor(br.y); let bx = fract(vec2f(br.x + 0.5 * (row % 2.0), br.y)); let m = smoothstep(0.0, 0.08, bx.x) * smoothstep(0.0, 0.16, bx.y); let fade = sat(1.4 - distance(o.wp, F.eye.xyz) * 0.022); s.albedo *= mix(1.0, mix(0.72, 0.92 + 0.22 * hash2(vec2f(floor(br.x + 0.5 * (row % 2.0)), row)), m), fade); }
    if (abs(fract(gy) - 0.02) < 0.035 && y > i.p2) { s.albedo = b; }
    s.albedo *= 0.80 + 0.20 * smoothstep(0.0, 1.6, y);
  } else { s.albedo = b * 0.5; s.rough = 0.35; s.metal = 0.5; }
  if (gu < 0.0 || gu > n || gy < 0.0 || y > i.p3 - 0.55) { return s; }
  let e = abs(q) / (w * 0.5); let frame = vec2f(0.10 / (cx * w.x * 0.5), 0.10 / (ch * w.y * 0.5));
  if (max(e.x, e.y) > 1.0) { if (max(e.x - frame.x * 1.4, e.y - frame.y * 1.4) < 1.0) { s.albedo = b * (0.85 + 0.15 * step(q.y, 0.0)); s.rough = 0.6; } return s; }
  if (max(e.x + frame.x * 0.55, e.y + frame.y * 0.55) > 1.0 || (st != 4u && abs(q.x) * cx < 0.035)) { s.albedo = b * 0.92; return s; }
  // Interior mapping: intersect the view ray with a small room.
  let h = hash2(id + i.p1 * 0.37 + vec2f(select(0.0, 31.0, side), o.ln.x + o.ln.z * 3.0)); let h2 = fract(h * 57.31); let t = select(vec3f(1.0, 0.0, 0.0), vec3f(0.0, 0.0, 1.0), side) * select(1.0, -1.0, (o.ln.z > 0.5) || (o.ln.x < -0.5)); let d = -v; let rd = vec3f(dot(d, t), d.y, max(-dot(d, o.n), 0.02)); let ro = vec3f(q.x * cx, q.y * ch, 0.0); let room = vec3f(cx * 0.5, ch * 0.5, 2.6 + h2 * 2.0);
  let tx = (sign(rd.x) * room.x - ro.x) / rd.x; let ty = (sign(rd.y) * room.y - ro.y) / rd.y; let tz = room.z / rd.z; let tm = min(tx, min(ty, tz)); let hp = ro + rd * tm;
  var rc = mix(vec3f(0.60, 0.50, 0.40), vec3f(0.42, 0.52, 0.60), h) * (0.55 + 0.45 * h2); if (tm == ty) { rc *= select(0.85, 0.42, rd.y < 0.0); } if (tm == tz) { let f = vec2f(hp.x / room.x, hp.y / room.y); if (abs(f.x - (h - 0.5)) < 0.28 && f.y < -0.15 && f.y > -0.95) { rc *= vec3f(0.42, 0.30, 0.26); } if (abs(f.x + (h2 - 0.5)) < 0.2 && f.y > 0.05 && f.y < 0.62) { rc = mix(rc, vec3f(h, h2, 1.0 - h) * 0.6, 0.7); } }
  let shade_ = exp(-hp.z * 0.22); let lit = step(h2, mix(0.05, select(0.62, 0.40, F.sky.w < 5.0 || F.sky.w > 23.3), F.sunCol.w)) * F.sky.z; let warm = mix(vec3f(1.0, 0.70, 0.36), vec3f(0.70, 0.86, 1.0), step(0.78, h)); var inside = rc * (F.hor.rgb * 0.16 + F.sunCol.rgb * 0.02) * shade_ + rc * warm * lit * shade_ * (0.35 + 1.55 * F.sunCol.w);
  if (h > 0.55 && st != 4u) { let cl = smoothstep(0.0, 0.03, abs(q.x) * 2.0 / w.x - mix(0.35, 0.8, h2)); let fold = 0.8 + 0.2 * sin(q.x * cx * 38.0); inside = mix(inside, mix(vec3f(0.75, 0.70, 0.62), i.p1 * 0.0 + a, 0.4) * fold * (ambient(o.n) * 0.4 + warm * lit * F.sunCol.w * 0.5), cl); }
  let nv = max(dot(o.n, v), 0.0); let wob = (noise(vec2f(u, y) * 0.05 + h).rg - 0.5) * 0.035; let R = reflect(-v, normalize(o.n + t * wob.x + vec3f(0.0, wob.y, 0.0))); let fr = select(0.07, 0.20, st == 4u) + 0.85 * pow(1.0 - nv, 4.0);
  s.albedo = vec3f(0.0); s.rough = 1.0; s.glow = inside * (1.0 - fr) * select(vec3f(1.0), a * 1.6, st == 4u) + skyColor(R, true) * fr * select(vec3f(1.0), a * 1.1 + 0.25, st == 4u) + F.sunCol.rgb * pow(max(dot(R, F.sun.xyz), 0.0), 600.0) * 6.0 * F.sun.w; s.ao = 0.0; return s;
}
fn planks(p: vec2f, a: vec3f) -> vec3f { let q = p * vec2f(1.0, 5.2); let id = floor(q.y); let g = noise(vec2f(p.x * 0.22 + id * 0.37, q.y * 0.4)).r; return a * (0.70 + 0.45 * g) * (0.86 + 0.22 * hash1(id)) * (0.55 + 0.45 * smoothstep(0.0, 0.10, fract(q.y))); }
@fragment fn fs(o: V) -> @location(0) vec4f {
  let nd = distance(o.wp, F.eye.xyz); if (nd < 1.9 && F.fx.w < 0.5) { let b = vec2u(o.pos.xy) % 4u; if (sat((nd - 0.9) / 1.0) < (f32((b.x * 2u + b.y * 3u + b.x * b.y) % 8u) + 0.5) / 8.0) { discard; } }
  setPix(o.wp); let i = insts[o.id]; let mat = i.kind >> 16u; let v = normalize(F.eye.xyz - o.wp); var n = normalize(o.n); let a = unpackCol(i.a); let b = unpackCol(i.b); var s = paint(o.slot, a, b); let tile = select(select(o.lp.xy, o.lp.zy, abs(o.ln.x) > 0.7), o.lp.xz, abs(o.ln.y) > 0.7);
  s.ao = mix(1.0, o.ao, 0.85);
  switch (mat) {
    case 1u: { s = facade(o, i, a, b, v); }
    case 2u: { let sc = vec3f(length(vec3f(i.r0.x, i.r1.x, i.r2.x)), length(vec3f(i.r0.y, i.r1.y, i.r2.y)), 1.0); if (abs(o.ln.z) > 0.5) { let uv = vec2f(o.lp.x / sc.x * sign(o.ln.z) + 0.5, 0.5 - o.lp.y / sc.y); let asp = sc.x / sc.y / 4.0; let u2 = vec2f((uv.x - 0.5) * max(asp, 1.0) + 0.5, (uv.y - 0.5) * max(1.0 / asp, 1.0) + 0.5); let t = textureSampleLevel(signTex, smp, clamp(u2, vec2f(0.004), vec2f(0.996)), i32(i.p0 + 0.5), 0.0).r; let edge = step(0.5 - 0.03 / asp, max(abs(uv.x - 0.5), 0.0)) + step(0.46, abs(uv.y - 0.5)); s.albedo = mix(a, select(vec3f(0.95), b, dot(a, vec3f(0.33)) > 0.55), max(t, sat(edge))); s.glow = s.albedo * max(t, 0.18) * F.sunCol.w * F.sky.z * 2.6 * i.p1; } s.rough = 0.4; }
    case 3u: { let nn = noise(o.wp.xz * 0.09 + o.wp.y * 0.05); if (i.p0 > 0.5) { let g = nz(o.wp.xz, 0.6).g; s.albedo = mix(a, b, nn.r * 0.8) * (0.62 + 0.6 * g); n = normalize(n + vec3f(g - 0.5, 0.0, nn.g - 0.5) * 0.45); s.rough = 0.95; } else if (o.slot == 0u || o.slot == 1u) { let k = noise(o.lp.xy * 0.45 + o.lp.z * 0.31); s.albedo = mix(s.albedo, s.albedo * vec3f(1.35, 1.25, 0.65), k.r * 0.7) * (0.68 + 0.6 * k.b * 0.6 + 0.2); n = normalize(n + (vec3f(k.g, k.r, k.b) - 0.5) * 0.7); s.sss = 0.85; s.rough = 0.85; } }
    case 4u: { s.albedo = a; s.rough = 0.05; s.glow = a * 0.16; n = normalize(n + (vec3f(noise(o.wp.xz * 0.8 + F.eye.w * 0.1).r, 0.5, noise(o.wp.xz * 0.7 - F.eye.w * 0.1).g) - 0.5) * 0.35); }
    case 5u: { s.albedo = a; s.glow = a * i.p0; }
    case 7u: { let f = sin(tile.x * 260.0) * sin(tile.y * 260.0); s.albedo = a * (0.92 + 0.08 * f); s.rough = 0.95; }
    case 8u: { let q = tile * 1.7 + i.p2 * 9.0; let k = noise(q * 0.35); let fine = noise(q * 2.3).b; if (o.slot == 0u || o.slot == 1u || o.slot == 12u) { s.albedo *= 0.88 + 0.16 * k.r + 0.06 * fine; if (o.slot == 12u || max(a.r, a.g) < 0.5) { s.rough = max(s.rough, 0.7); } } let sc = smoothstep(1.02 - i.p0 * 0.75, 1.10 - i.p0 * 0.70, k.r * 0.75 + fine * 0.35 + i.p0 * 0.12); s.albedo = mix(s.albedo, s.albedo * vec3f(0.42, 0.36, 0.32), sc * step(0.02, i.p0)); s.albedo = mix(s.albedo, s.albedo * 0.48, i.p1 * smoothstep(0.25, 0.7, k.g + i.p1 * 0.5)); s.rough = mix(s.rough, 0.18, i.p1 * 0.6);
      if (o.slot == 4u) { let c = (u32(o.pos.x) + 2u * u32(o.pos.y)) % 4u; let nv = max(dot(n, v), 0.0); if (hash2(floor(o.pos.xy)) > 0.20 + 0.75 * pow(1.0 - nv, 3.0) || c > 9u) { discard; } s.albedo = vec3f(0.5, 0.7, 0.78); } }
    case 10u: { let k = nz(o.wp.xz, 0.35); let g = nz(o.wp.xz, 1.9).b; s.albedo = mix(vec3f(0.33, 0.31, 0.29), a, 0.35) * (0.72 + 0.3 * k.r + 0.3 * g); s.rough = 0.95; }
    case 11u: { let q = select(tile * vec2f(2.2, 4.4), o.wp.xz * 1.25, abs(o.ln.y) > 0.7); let row = floor(q.y); let c = fract(vec2f(q.x + 0.5 * (row % 2.0), q.y)); let id = vec2f(floor(q.x + 0.5 * (row % 2.0)), row); let gap = smoothstep(0.0, 0.06, min(c.x, c.y)); let far = sat(distance(o.wp, F.eye.xyz) * 0.012); s.albedo = mix(a, b, hash2(id) * 0.55) * mix(mix(0.60, 1.0, gap), 0.95, far) * (0.88 + 0.2 * nz(o.wp.xz, 0.03).r); s.rough = 0.8; }
    case 12u: { s.albedo = planks(select(tile, o.wp.zx, abs(o.ln.y) > 0.7), s.albedo); s.rough = 0.75; }
    case 13u: { s.albedo = mix(a, vec3f(0.75, 0.92, 1.0), 0.5); s.rough = 0.08; s.sss = 0.9; s.glow = vec3f(0.10, 0.22, 0.28) * (0.3 + F.sun.w); }
    default: {}
  }
  let up = sat(n.y); if (F.bounce.w > 0.02 && mat != 1u) { let w = F.bounce.w * up; s.albedo *= 1.0 - 0.35 * w * s.rough; s.rough = mix(s.rough, 0.22, w * 0.7); }
  let c = shade(s, o.wp, n, v, shadow(o.wp, n)); return vec4f(fogged(c, o.wp), 1.0);
}
// Beams, rings, steam and dust.
@fragment fn fsBlend(o: V) -> @location(0) vec4f {
  let i = insts[o.id]; let mat = i.kind >> 16u; let v = normalize(F.eye.xyz - o.wp); let n = normalize(o.n); let a = unpackCol(i.a); let nv = abs(dot(n, v));
  if (mat == 9u) { var k = i.p0; if (k == 0.0) { k = 1.0; } if (i.p1 > 1.5) { let r = length(vec2f(o.lp.x / 1.5, o.lp.z / 4.0)); return vec4f(a * 0.5 * smoothstep(1.0, 0.0, r) * F.sunCol.w, 0.0); } var f = 0.55 + 0.9 * pow(1.0 - nv, 2.0); if (i.p1 > 0.5) { let h = o.lp.y / max(length(vec3f(i.r0.y, i.r1.y, i.r2.y)), 0.1) + 0.5; f = pow(nv, 1.6) * pow(1.0 - sat(h), 1.8) * (0.8 + 0.2 * sin(o.wp.y * 5.0 - F.eye.w * 5.0)); } let ring = 1.0 - step(0.5, i.p1); return vec4f(a * f * k * (0.8 + (0.9 + 0.6 * ring) * F.sun.w), (0.78 * ring + 0.55 * f) * min(k, 1.0) * mix(0.25, 1.0, F.sun.w)); }
  let q = noise(o.lp.xy * 1.2 + i.r0.w * 0.13 + F.eye.w * 0.05).r; let al = sat(pow(nv, 1.5) * i.p0 * (0.35 + 0.9 * q)); let c = a * (ambient(n) * 1.0 + F.sunCol.rgb * sat(dot(n, F.sun.xyz) * 0.5 + 0.5) * 0.42); return vec4f(fogged(c, o.wp) * al, al);
}
