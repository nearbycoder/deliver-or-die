import { clamp, mix, mix3, smooth, unit, type V } from './math.ts';
/** Everything the sky contributes, from the clock and the weather. */
export type Light = { dir: V; day: number; sun: V; night: number; top: V; hor: V; bounce: V; exposure: number; fog: number };
export function light(hour: number, rain: number, fog: number, cloud: number): Light {
  const a = ((hour - 6.2) / 13.6) * Math.PI, el = Math.sin(a), day = smooth(-0.10, 0.16, el), night = 1 - smooth(-0.16, 0.10, el), low = smooth(0.62, 0.02, el) * smooth(-0.2, 0.0, el), gray = clamp(cloud * 0.75 + rain * 0.4, 0, 1);
  const sunny = unit([Math.cos(a) * 0.86, Math.max(el, 0.07), 0.42]), moon = unit([-0.42, 0.72, 0.38]), up = hour > 6 && hour < 20 && el > 0.0;
  const warm = mix3([4.75, 3.62, 2.40], [5.2, 2.05, 0.66], low), sun = mix3([0.10, 0.16, 0.34], warm, up ? smooth(0.0, 0.12, el) : 0).map(v => v * (1 - gray * 0.78)) as V;
  let top = mix3([0.012, 0.020, 0.062], mix3([0.07, 0.33, 1.30], [0.16, 0.20, 0.50], low), day), hor = mix3([0.040, 0.045, 0.110], mix3([0.50, 0.86, 1.42], [1.10, 0.52, 0.30], low), day); const lum = (c: V) => c[0] * 0.3 + c[1] * 0.5 + c[2] * 0.2;
  const gt = lum(top) * 1.35, gh = lum(hor) * 0.86; top = mix3(top, [gt * 0.95, gt, gt * 1.10], gray); hor = mix3(hor, [gh * 0.96, gh, gh * 1.05], gray);
  const bounce = mix3([0.020, 0.022, 0.042], mix3([0.55, 0.47, 0.38], [0.36, 0.22, 0.16], low), day).map(v => v * (1 - gray * 0.35)) as V;
  return { dir: up ? sunny : moon, day: (up ? smooth(0, 0.12, el) : 0) * (1 - gray * 0.85), sun, night, top, hor, bounce, exposure: mix(2.25, 0.47, day) * (1 + gray * day * 0.22), fog: 0.00050 + rain * 0.0016 + fog * 0.0115 };
}
