// What things are made of. The model says "skin", "cast iron" or "icing"; this file turns that
// word into colour variation, relief, roughness and the way light leaks through. Every pattern
// is grown from noise in object space, so nothing needs a texture or an unwrap.
const SKIN = 1u; const CLOTH = 2u; const KNIT = 3u; const HIDE = 4u; const HAIR = 5u; const FUR = 6u; const PAINT = 7u; const CAST = 8u;
const PLAST = 9u; const STONE = 10u; const EYE = 11u; const CARD = 12u; const GLAZE = 13u; const FRUIT = 14u; const STEEL = 15u;
// Three projections blended by the normal: no seams, no stretching.
fn tri(q: vec3f, n: vec3f, f: f32) -> vec4f {
  let w0 = pow(abs(n), vec3f(5.0)); let w = w0 / (w0.x + w0.y + w0.z); var c = vec4f(0.0);
  if (w.x > 0.03) { c += nz(q.zy + 0.31, f) * w.x; } if (w.y > 0.03) { c += nz(q.xz + 0.57, f) * w.y; } if (w.z > 0.03) { c += nz(q.xy + 0.83, f) * w.z; } return c;
}
// Flat coordinates on whichever side the surface faces.
fn flat2(q: vec3f, n: vec3f) -> vec2f { let a = abs(n); return select(select(q.xy, q.zy, a.x > max(a.y, a.z)), q.xz, a.y > max(a.x, a.z)); }
fn seen(size: f32) -> f32 { return sat(1.6 - gPix * 2.4 / size); }
struct Mat { cls: u32, slot: u32, q: vec3f, n: vec3f, tone: f32, thin: f32, edge: f32, seed: f32 };
fn wood(s0: Surf, m: Mat, axis: u32) -> Surf {
  var s = s0; var al = m.q.x; var ac = m.q.zy; if (axis == 1u) { al = m.q.y; ac = m.q.xz; } if (axis == 2u) { al = m.q.z; ac = m.q.xy; }
  let across = ac.x * 0.8 + ac.y * 1.13; let bend = noise(vec2f(al * 0.16 + m.seed, across * 0.55)); let ring = across * 46.0 + (bend.r - 0.5) * 16.0; let band = abs(fract(ring) * 2.0 - 1.0); let pore = nz(vec2f(al * 0.10, across * 1.6) + m.seed, 7.0).b; let k = seen(0.012);
  let g = mix(0.5, smoothstep(0.05, 0.95, band), k * 0.8); s.albedo *= mix(0.62, 1.22, g) * (0.86 + 0.28 * bend.g) * mix(vec3f(1.0), vec3f(1.10, 0.96, 0.82), bend.b * 0.6); s.albedo *= 1.0 - 0.30 * smoothstep(0.62, 0.80, pore) * k; s.albedo = mix(s.albedo, s.albedo * 1.35 + 0.03, m.edge * 0.6);
  s.rough = clamp(0.50 + 0.24 * bend.b + 0.14 * g, 0.3, 1.0); s.h = (g * 0.0007 - smoothstep(0.6, 0.85, pore) * 0.0008) * k; return s;
}
// Bare metal: brushed one way, scratched every way, polished where hands and boxes rub.
fn metal(s0: Surf, m: Mat, brushed: f32) -> Surf {
  var s = s0; let p = flat2(m.q, m.n); let broad = tri(m.q + m.seed, m.n, 0.9); let hair = nz(vec2f(p.x * 0.06, p.y) + m.seed, 11.0).b; let nick = nz(vec2f(p.x + p.y * 0.35, p.y * 0.05 - p.x * 0.02), 3.7).g; let k = seen(0.010);
  s.rough = clamp(s.rough + (broad.r - 0.5) * 0.30 + (hair - 0.5) * 0.34 * brushed * k - m.edge * 0.10 + smoothstep(0.70, 0.85, nick) * 0.15, 0.10, 0.9); s.albedo *= 0.80 + 0.26 * broad.g + 0.10 * (hair - 0.5) * k; s.albedo *= mix(vec3f(1.0), vec3f(0.86, 0.80, 0.74), smoothstep(0.55, 0.85, broad.b) * 0.5); s.h = (hair - 0.5) * 0.00025 * brushed * k + (broad.g - 0.5) * 0.0015; return s;
}
fn grime(s0: Surf, m: Mat, amount: f32) -> Surf { var s = s0; let g = tri(m.q * vec3f(1.0, 0.45, 1.0) + m.seed, m.n, 0.7); let k = sat((1.0 - s.ao) * 1.5) * smoothstep(0.25, 0.75, g.g + 0.18) * amount; s.albedo = mix(s.albedo, s.albedo * vec3f(0.40, 0.34, 0.28), k); s.rough = mix(s.rough, 0.92, k * 0.8); s.coat *= 1.0 - k; return s; }
fn material(s0: Surf, m: Mat) -> Surf {
  var s = s0; let q = m.q; let n = m.n;
  switch (m.cls) {
    case SKIN: {
      // Blood under the surface shows where the tone was rubbed in: cheeks, knuckles, lips.
      let red = smoothstep(0.52, 0.0, m.tone); let mott = tri(q, n, 2.6); let pore = tri(q, n, 7.5); let k = seen(0.004); let lip = smoothstep(0.86, 1.0, red); let l = lum(s.albedo);
      s.albedo *= mix(vec3f(1.0), mix(vec3f(1.06, 0.60, 0.52), vec3f(1.22, 0.66, 0.54), smoothstep(0.35, 0.05, l)), red * 0.72); s.albedo = mix(s.albedo, vec3f(0.52, 0.12, 0.11) * (0.35 + 1.4 * sqrt(l)), lip * 0.62); s.albedo *= (0.93 + 0.14 * mott.r) * mix(vec3f(1.0), vec3f(1.03, 0.97, 0.94), mott.g); s.albedo *= 1.0 - 0.10 * smoothstep(0.60, 0.80, pore.b) * k;
      s.rough = clamp(0.50 + 0.16 * (pore.b - 0.5) - 0.18 * lip + 0.10 * (mott.b - 0.5), 0.26, 0.8); s.h = (pore.b * 0.00030 + mott.g * 0.0004) * k * (1.0 - lip * 0.4); s.sss = 1.0; s.thin = m.thin; s.coat = 0.0; s.rim = 0.9;
    }
    case EYE: {
      // tone is the cosine from the line of sight: pupil, iris, limbal ring, white.
      let ang = acos(clamp(m.tone, 0.0, 1.0)); let hue = fract(m.seed * 7.3); let iris = mix(mix(vec3f(0.23, 0.11, 0.035), vec3f(0.06, 0.15, 0.24), step(0.55, hue)), vec3f(0.09, 0.17, 0.05), step(0.80, hue)); let ray = noise(vec2f(atan2(q.y - 0.187, abs(q.x) - 0.0535) * 0.9, ang * 0.35)).b; let aa = fwidthish() * 1.2;
      let white = vec3f(0.80, 0.77, 0.74) * (1.0 - 0.10 * smoothstep(0.55, 1.25, ang)) * mix(vec3f(1.0), vec3f(1.0, 0.80, 0.76), smoothstep(0.75, 1.3, ang) * 0.7); var c = iris * (0.55 + 1.3 * ray) * mix(1.7, 0.55, smoothstep(0.20, 0.50, ang)); c = mix(c, vec3f(0.006), smoothstep(0.215 + aa, 0.200 - aa, ang)); c = mix(c, vec3f(0.018, 0.014, 0.012), smoothstep(0.43, 0.50, ang) * 0.85); s.albedo = mix(c, white, smoothstep(0.495 - aa, 0.525 + aa, ang)); s.rough = 0.08; s.coat = 0.9; s.sss = 0.4; s.rim = 0.0;
    }
    case CLOTH: {
      let p = flat2(q, n); let k = seen(0.0034); let u = (p.x + p.y) * 1240.0; let w = (p.x - p.y) * 1240.0; let twill = (sin(u) * 0.5 + 0.5) * (0.55 + 0.45 * sin(w)); let fold = tri(q * vec3f(1.0, 0.72, 1.0) + m.seed * 0.07, n, 1.15); let slub = tri(q, n, 5.0);
      s.albedo *= (0.86 + 0.20 * fold.r) * (0.94 + 0.12 * slub.b) * mix(1.0, 0.74 + 0.42 * twill, k); s.albedo = mix(s.albedo, s.albedo * 1.30 + 0.012, m.edge * 0.35); s.rough = clamp(0.86 + 0.12 * (slub.g - 0.5), 0.6, 1.0); s.h = (fold.r - 0.5) * 0.0065 * smoothstep(0.12, 0.42, abs(fold.g - 0.32) + 0.12) + twill * 0.00035 * k + slub.b * 0.0005; s.fuzz = 0.45; s.rim = 0.7;
    }
    case KNIT: {
      let a = atan2(q.x, q.z + 0.0001); let r = length(q.xz); let rib = sin(a * max(round(r * 1250.0), 8.0)); let k = seen(0.0045); let yarn = nz(vec2f(a * r, q.y), 9.0).b; s.albedo *= mix(0.86, 0.66 + 0.36 * smoothstep(-0.8, 0.7, rib), k) * (0.88 + 0.24 * yarn); s.rough = 0.95; s.h = (rib * 0.0008 + yarn * 0.0006) * k; s.fuzz = 0.8; s.rim = 0.7;
    }
    case HIDE: {
      let g = tri(q, n, 4.4); let broad = tri(q + 3.0, n, 0.9); let k = seen(0.006); let pit = smoothstep(0.30, 0.62, g.b); s.albedo *= (0.80 + 0.28 * broad.r) * mix(1.0, 0.72 + 0.34 * pit, k); s.albedo = mix(s.albedo, s.albedo * 1.7 + 0.035, m.edge * smoothstep(0.35, 0.65, broad.g) * 0.75); s.rough = clamp(0.40 + 0.26 * broad.b + 0.16 * pit + 0.2 * m.edge, 0.25, 0.95); s.h = pit * 0.0006 * k + broad.r * 0.0022; s.rim = 0.6;
    }
    case HAIR: {
      let a = atan2(q.x, q.z - 0.02) * 0.16; let st = nz(vec2f(a + q.x * 0.35, q.y * 0.055 + q.z * 0.05), 11.0); let clump = nz(vec2f(a + q.z * 0.2, q.y * 0.10), 3.1).r; let k = seen(0.006); s.albedo *= (0.55 + 0.60 * clump) * mix(1.0, 0.60 + 0.80 * st.b, k); s.albedo *= 0.50 + 0.50 * smoothstep(0.15, 0.85, s.ao); s.rough = 0.42; s.h = ((st.b - 0.5) * 0.0011 + (clump - 0.5) * 0.003) * max(k, 0.25); s.hair = 1.0; s.sss = 0.45; s.rim = 0.9;
    }
    case FUR: { let t = tri(q, n, 6.0); let b = tri(q + 1.7, n, 1.4); let k = seen(0.008); s.albedo *= (0.72 + 0.38 * b.r) * mix(1.0, 0.62 + 0.72 * t.b, k); s.albedo = mix(s.albedo, s.albedo * 1.35 + 0.02, sat(m.tone * 2.0 - 1.0)); s.albedo *= 1.0 - 0.55 * sat(1.0 - m.tone * 2.0); s.rough = 1.0; s.h = t.b * 0.0024 * k + b.g * 0.004; s.fuzz = 1.0; s.sss = 0.35; s.thin = m.thin * 0.5; s.rim = 1.0; }
    case PAINT: {
      let b = tri(q, n, 0.42); let fl = tri(q, n, 23.0).b; let k = seen(0.0016); let low = smoothstep(0.85, 0.12, q.y); s.albedo *= 0.94 + 0.10 * b.r; s.albedo *= 1.0 + (step(0.72, fl) * 0.55 - 0.10) * k; let dust = low * smoothstep(0.30, 0.75, tri(q * vec3f(1.0, 0.6, 1.0), n, 0.8).r); s.albedo = mix(s.albedo, vec3f(0.17, 0.15, 0.125), dust * 0.42); s.coat = 1.0 - 0.75 * dust; s.rough = clamp(0.34 + 0.16 * b.g + dust * 0.45, 0.2, 0.95); s.h = (b.b - 0.5) * 0.0005; s.rim = 0.8;
      let chip = m.edge * smoothstep(0.60, 0.72, tri(q + 4.0, n, 3.1).r); s.albedo = mix(s.albedo, vec3f(0.33, 0.33, 0.34), chip * 0.8); s.coat *= 1.0 - chip; s = grime(s, m, 0.55);
    }
    case CAST: {
      // Street iron: many coats of paint, chipped along the edges, rust weeping from the chips.
      let b = tri(q + m.seed, n, 0.8); let f = tri(q, n, 4.3); let drip = nz(vec2f(flat2(q, n).x, q.y * 0.10) + m.seed, 2.2).r; let chip = smoothstep(0.52, 0.64, f.r * 0.45 + b.g * 0.35 + m.edge * 0.52 - 0.06); let rust = smoothstep(0.55, 0.85, b.r * 0.6 + drip * 0.45 + (1.0 - s.ao) * 0.35) * 0.65; s.albedo *= 0.84 + 0.26 * b.b; let bare = mix(vec3f(0.16, 0.155, 0.15), mix(vec3f(0.20, 0.070, 0.022), vec3f(0.34, 0.15, 0.05), f.g), 0.35 + 0.55 * b.r); s.albedo = mix(s.albedo, s.albedo * vec3f(0.62, 0.42, 0.30), rust * 0.55); s.albedo = mix(s.albedo, bare, chip * 0.92); s.rough = clamp(mix(0.42 + 0.26 * b.r, 0.85, max(chip * 0.8, rust * 0.6)), 0.25, 1.0); s.h = (f.b * 0.0010 + b.g * 0.0016 - chip * 0.0016) * seen(0.02); s.rim = 0.5; s = grime(s, m, 0.8);
    }
    case PLAST: { let b = tri(q + m.seed, n, 0.9); let f = tri(q, n, 9.0); let k = seen(0.006); s.albedo *= 0.94 + 0.10 * b.r; s.albedo = mix(s.albedo, s.albedo * 1.25 + 0.03, m.edge * (0.3 + 0.5 * b.g)); let sc = smoothstep(0.68, 0.76, nz(vec2f(q.x + q.y * 0.7, (q.z - q.y) * 0.07), 4.0).r); s.rough = clamp(0.36 + 0.22 * b.g + 0.16 * f.b * k + 0.18 * sc, 0.2, 0.9); s.h = f.b * 0.00022 * k; s.thin = m.thin * 0.35; s.rim = 0.7; s = grime(s, m, 0.5); }
    case STONE: { let b = tri(q + m.seed, n, 0.33); let f = tri(q, n, 1.7); let g = tri(q, n, 6.0); let k = seen(0.012); s.albedo *= (0.70 + 0.42 * b.r) * (0.86 + 0.28 * f.g) * mix(1.0, 0.78 + 0.44 * g.b, k); s.albedo = mix(s.albedo, vec3f(0.16, 0.17, 0.085), smoothstep(0.62, 0.82, b.g) * sat(n.y * 0.7 + 0.45) * 0.45); s.albedo = mix(s.albedo, s.albedo * 1.35 + 0.03, m.edge * (0.25 + 0.75 * f.r)); let pit = smoothstep(0.30, 0.18, f.b); s.albedo *= 1.0 - 0.45 * pit; s.rough = clamp(0.86 + 0.16 * (g.r - 0.5), 0.5, 1.0); s.h = f.r * 0.009 + g.b * 0.0016 * k - pit * 0.004; s = grime(s, m, 0.9); }
    case CARD: { let b = tri(q + m.seed, n, 0.75); let p = flat2(q, n); let f = tri(q, n, 7.0); let k = seen(0.009); let flute = sin(p.x * 700.0) * 0.5 + 0.5; s.albedo *= (0.88 + 0.20 * b.r) * mix(1.0, 0.90 + 0.20 * f.b, k) * mix(1.0, 0.955 + 0.06 * flute, k); s.albedo = mix(s.albedo, s.albedo * 1.22 + 0.05, m.edge * (0.35 + 0.65 * b.g)); s.albedo *= 1.0 - 0.20 * smoothstep(0.66, 0.85, b.g); s.rough = 0.88 + 0.10 * (b.g - 0.5); let dent = smoothstep(0.44, 0.50, b.b) * smoothstep(0.58, 0.52, b.b); s.h = (b.b - 0.5) * 0.0020 + flute * 0.00018 * k + dent * 0.0004; s.rim = 0.4; }
    case GLAZE: { let b = tri(q + m.seed, n, 1.1); s.albedo *= 0.94 + 0.10 * b.r; s.albedo *= 1.0 - 0.35 * sat(1.0 - m.tone * 2.0); s.rough = clamp(0.13 + 0.10 * b.g, 0.06, 0.4); s.coat = 0.75; s.sss = 0.5; s.thin = m.thin; s.h = (b.b - 0.5) * 0.0016; s.rim = 0.7; }
    case FRUIT: { let b = tri(q + m.seed, n, 2.0); let f = tri(q, n, 8.0).b; let k = seen(0.006); s.albedo *= (0.84 + 0.26 * b.r) * (1.0 - 0.22 * smoothstep(0.66, 0.76, f) * k); s.albedo = mix(s.albedo, s.albedo * vec3f(1.45, 1.20, 0.65) + 0.02, sat(m.tone * 2.0 - 1.0) * 0.8); s.albedo *= mix(vec3f(1.0), vec3f(0.62, 0.42, 0.36), sat(1.0 - m.tone * 2.0)); s.rough = clamp(0.32 + 0.22 * b.g, 0.18, 0.8); s.sss = 1.0; s.thin = max(m.thin, 0.10); s.h = f * 0.00035 * k + b.g * 0.0012; s.rim = 0.7; }
    case STEEL: { s.albedo = mix(s.albedo, vec3f(0.55), 0.18); s.metal = 0.88; s.rough = 0.34; s = metal(s, m, 1.0); s.rim = 0.4; }
    default: {
      switch (m.slot) {
        case 2u: { let b = tri(q + m.seed, n, 0.9); let f = tri(q, n, 6.0); let k = seen(0.008); s.albedo *= 0.75 + 0.6 * b.r; s.albedo = mix(s.albedo, vec3f(0.085, 0.080, 0.074), smoothstep(0.45, 0.85, b.g) * 0.45 + m.edge * 0.22); s.rough = clamp(0.70 + 0.24 * b.g, 0.45, 1.0); s.h = f.b * 0.0006 * k; s.rim = 0.5; }
        case 3u: { s = metal(s, m, 0.6); s = grime(s, m, 0.5); s.rim = 0.4; }
        case 14u: { s = metal(s, m, 0.45); let t = sat(1.0 - s.ao) * 0.8; s.albedo *= mix(vec3f(1.0), vec3f(0.55, 0.42, 0.30), t); s.rim = 0.4; }
        case 10u: { let b = tri(q, n, 1.4); s.albedo *= (0.74 + 0.5 * b.r) * mix(vec3f(1.0), vec3f(1.35, 1.12, 0.6), b.g * 0.5); s.rough = 0.62 + 0.2 * b.g; s.h = b.b * 0.0015; s.thin = 0.6; s.rim = 0.4; }
        case 12u: { var c = m; c.cls = CARD; let b = tri(q + m.seed, n, 0.75); let f = tri(q, n, 7.0); s.albedo *= (0.86 + 0.24 * b.r) * (0.92 + 0.16 * f.b); s.albedo = mix(s.albedo, s.albedo * 1.25 + 0.04, m.edge * 0.8); s.h = (b.b - 0.5) * 0.004 + f.b * 0.0003; s.rough = 0.9; }
        case 13u: { let b = tri(q, n, 1.3); s.rough = clamp(0.20 + 0.25 * b.r, 0.12, 0.6); s.coat = 0.4; s.h = (b.g - 0.5) * 0.0018; }
        default: { let b = tri(q + m.seed, n, 0.6); let f = tri(q, n, 5.0); let k = seen(0.012); s.albedo *= (0.90 + 0.18 * b.r) * mix(1.0, 0.95 + 0.10 * f.b, k); s.albedo = mix(s.albedo, s.albedo * 1.25 + 0.03, m.edge * (0.25 + 0.6 * b.g)); s.rough = clamp(s.rough + (b.g - 0.5) * 0.30, 0.2, 1.0); s.h = (b.b - 0.5) * 0.0022 + f.b * 0.0004 * k; s.rim = max(s.rim, 0.5); s = grime(s, m, 0.7); }
      }
    }
  }
  return s;
}
fn fwidthish() -> f32 { return gPix * 26.0; }
