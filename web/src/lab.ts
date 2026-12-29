// Developer bench: one canvas, the real core and the real renderer, driven from the console or a script.
import { Core } from './core.ts'; import { loadKit } from './kit.ts'; import { Renderer, QUALITY } from './gpu.ts'; import words from '../../assets/generated/words.json';
declare global { interface Window { lab: unknown; ready?: boolean; failed?: string } }
async function main() {
  const base = 'assets/', canvas = document.querySelector('canvas')!; canvas.width = innerWidth; canvas.height = innerHeight; const [mod, kit] = await Promise.all([Core.load(base + 'core.wasm'), loadKit(base, () => {})]); await document.fonts.ready; await Promise.all(['Dela Gothic One', 'Yellowtail', 'Chango', 'DM Mono', 'Bricolage Grotesque Variable'].map(f => document.fonts.load(`40px "${f}"`).catch(() => [])));
  const core = new Core(mod, 7), r = await Renderer.create(canvas, kit); r.setQuality(QUALITY.high); r.world(core.staticBytes(), core.ground() as Float32Array<ArrayBuffer>); r.signs([...words.shops.slice(0, 63), 'Deliver or Die'], ['"Dela Gothic One"', '"Yellowtail"', '"Chango"', '700 80px "Bricolage Grotesque Variable"'].map(f => f.replace(/^700 80px /, '')));
  const frame = async () => { core.draw(1, 1 / 60); r.render(core.liveBytes(), core.hud); await r.dev.queue.onSubmittedWorkDone(); };
  window.lab = { core, r, frame, words, QUALITY, step: (n: number, press = 0) => { for (let i = 0; i < n; i++) { core.press = i ? 0 : press; core.step(); if (i % 2) core.draw(1, 1 / 30); core.drain(() => {}, () => {}); } } }; await frame(); await frame(); window.ready = true;
}
main().catch(e => { window.failed = String((e as Error).stack ?? e); console.error(e); });
