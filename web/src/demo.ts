// The homepage tray: the shipping Blood core and the shipping renderer, with everything
// but one courier, one tray and a stack of parcels switched off.
import words from '../../assets/generated/words.json'; import { Core } from './core.ts'; import { loadKit } from './kit.ts'; import { Renderer, QUALITY } from './gpu.ts';
export type Tray = { stop(): void; run(): void; drop(n: number): void; aim(x: number, y: number): void };
const AT = [612, 0.21, 447] as const, DT = 1 / 60;
export async function mount(canvas: HTMLCanvasElement, progress: (t: number) => void, tick: (up: number, secs: number, n: number) => void): Promise<Tray> {
  const [mod, kit] = await Promise.all([Core.load('assets/core.wasm'), loadKit('assets/', progress)]); const r = await Renderer.create(canvas, kit), core = new Core(mod, 7, 1); r.setQuality({ ...QUALITY.medium, scale: 1 });
  r.world(core.staticBytes(), core.ground() as Float32Array<ArrayBuffer>); r.signs([...words.shops.slice(0, 63), 'Deliver or Die'], ['"Dela Gothic One"', '"Yellowtail"', '"Chango"', '"Bricolage Grotesque Variable"']);
  let slow = 0.016, eased = 0, n = 6, seed = 1, acc = 0, last = 0, on = false, id = 0, x = 0, y = 0, sx = 0, sy = 0; core.poke(3, 14.6); const drop = (k: number) => { n = k; core.tray(...AT, Math.PI, n, seed++); }; drop(n);
  const frame = (t: number) => {
    if (!on) return; id = requestAnimationFrame(frame); const dt = Math.min(0.05, (t - last) / 1000 || DT); last = t; const dpr = Math.min(1.75, devicePixelRatio || 1), w = Math.max(2, Math.round(canvas.clientWidth * dpr)), h = Math.max(2, Math.round(canvas.clientHeight * dpr)); if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
    acc += dt; while (acc >= DT) { sx += (x - sx) * 0.2; sy += (y - sy) * 0.2; core.mx = -sx; core.my = sy; core.step(); acc -= DT; } core.drain(() => {}, () => {}); const tall = canvas.clientWidth < canvas.clientHeight * 1.15, side = tall ? 0 : -1.5; core.camera(2, [AT[0] + 0.5 + side, 1.7, AT[2] + (tall ? 5.4 : 5.2)], [AT[0] + side, tall ? 2.0 : 2.05, AT[2]], 0.86); core.draw(acc / DT, dt); r.render(core.liveBytes(), core.hud); tick(core.hud[61], core.hud[60], n); slow = slow * 0.96 + dt * 0.04; if (slow > 0.024 && r.scale > 0.45 && t - eased > 700) { r.scale *= 0.82; eased = t; }
  };
  return { stop() { on = false; cancelAnimationFrame(id); }, run() { if (on) return; on = true; last = performance.now(); id = requestAnimationFrame(frame); }, drop, aim(a, b) { x = Math.max(-1, Math.min(1, a)); y = Math.max(-1, Math.min(1, b)); } };
}
