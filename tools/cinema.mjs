// The film unit: scripted shots played by the real core and drawn by the real renderer.
//   node tools/cinema.mjs            render the trailer and the gallery into web/public/media
//   node tools/cinema.mjs --peek     three small frames per shot, for checking composition
//   node tools/cinema.mjs --only bike,glide
import { chromium } from 'playwright-core'; import fs from 'node:fs'; import { spawn } from 'node:child_process'; import { build, server } from './build.mjs'; import { chrome } from './chrome.mjs';
const root = new URL('..', import.meta.url).pathname, args = process.argv.slice(2), peek = args.includes('--peek'), only = args.includes('--only') ? args[args.indexOf('--only') + 1].split(',') : null;
const W = 1280, H = 720, FPS = 30, media = root + 'web/public/media/', tmp = root + '.tools/film/';

// Every shot runs in the page. `c` is the core, `k` the helper kit, `t` seconds since the shot began.
const SHOTS = {
  depot: { s: 3.4, hour: 9.4, set(c, k) { k.at(616.2, 0.2, 440.5, 0); k.deed(10, 0); k.run(20); }, go(c, k, t) { c.my = t < 1.45 ? 0.55 : 0; if (k.once('grab', t > 1.6)) c.press |= 8; if (t > 2.2) { c.yaw = -2.4; c.my = 0.5; } k.free([619.6 - t * 0.4, 1.25, 442.5 - t * 0.5], [616, 1.35, 435.5], 0.85); } },
  stack: { s: 3.4, hour: 11, set(c, k) { k.up(4); k.at(1006, 0.2, 215, 0); k.stack([0, 2, 6, 9]); }, go(c, k, t) { c.my = 1; c.held = t > 0.6 ? 2 : 0; k.cam([3.4 - t * 0.3, 0.9, -1.9 + t * 0.9], [0, 1.5, 0], 0.85); } },
  bike: { s: 3.2, hour: 11, set(c, k) { k.at(965, 0.2, 300, 0); k.ride(8); k.load([5, 9, 101]); k.mount(); k.run(30); }, go(c, k, t) { c.my = 1; k.cam([2.7, 0.9 + t * 0.15, -2.5 + t * 0.7], [0, 0.55, 0.2], 0.85); } },
  glide: { s: 3.6, hour: 18.6, set(c, k) { k.at(500, 46, 420, -2.2); c.my = 1; k.run(18); c.press |= 1; k.run(8); }, go(c, k, t) { c.my = 1; c.held = 1; c.pitch = -0.1; k.cam([2.6 - t * 0.5, 0.7, -3.6], [0, 1.2, 0], 0.95); } },
  crash: { s: 4, hour: 13, slow: 0.4, set(c, k) { k.at(577.4, 0.2, 470, 0); k.ride(12); k.load([22, 9]); k.mount(); }, go(c, k, t) { c.my = 1; c.held = 2; c.mx = t > 1.1 ? 1 : 0; if (t < 1.5) k.cam([2.9, 0.8, -2.2], [0, 0.6, 0], 0.9); else k.watch(4.2, 1.6); } },
  neon: { s: 2.4, hour: 21.6, rain: 1, set(c, k) { k.at(865.6, 0.2, 690, 0); k.stack([13]); k.ride(33); k.mount(); c.my = 0.8; k.run(50); }, go(c, k, t) { c.my = 0.8; c.mx = Math.sin(t * 2.2) * 0.12; k.cam([-1.6, 0.8, -3.4], [0.2, 0.9, 0], 0.95); } },
  under: { s: 2.6, hour: 21, set(c, k) { k.at(528, -6.9, 760, 0); k.stack([24]); }, go(c, k, t) { c.my = 1; k.cam([1.4, 0.9, -3], [0, 1.2, 0], 0.95); } },
  balloon: { s: 2.8, hour: 10.4, set(c, k) { k.at(1006, 0.2, 205, 0); k.stack([62]); }, go(c, k, t) { c.my = 1; c.held = 2; k.cam([2.4, 1.0, -4.2], [0, 2.1, 0], 0.95); } },
  bath: { s: 3, hour: 15.5, set(c, k) { k.at(700, 0.2, 1072 - 36, 1.57); k.ride(46); k.stack([92]); k.mount(); k.run(50); }, go(c, k, t) { c.my = 1; if (k.once('hop', t > 0.9)) c.press |= 1; k.cam([3.2, 0.8, -2.6], [0, 0.7, 0], 0.9); } },
  van: { s: 3, hour: 16.2, set(c, k) { k.at(577.4, 0.2, 560, 0); k.ride(16); k.mount(); k.run(60); }, go(c, k, t) { c.my = 1; k.cam([4.4, 1.0, 5.4 - t * 0.8], [0, 0.6, 0], 0.85); } },
  fleet: { s: 3.4, hour: 7.6, set(c, k) { k.poor(); k.at(624, 9, 418, 0); k.run(30); }, go(c, k, t) { k.free([624 - 34 + t * 5, 15 - t * 1.2, 432 + 42], [624, 7, 418], 0.8); } },
  city: { s: 3.6, hour: 18.9, set(c, k) { k.at(560, 60, 700, 0); }, go(c, k, t) { k.free([760 - t * 9, 46 + t * 2, 880 - t * 12], [560, 22, 520], 0.8); } },
};
const stage = () => {
  const { core: c, r } = window.lab; const F = () => { c.draw(1, 0); return c.hud; }; const seen = new Set(); let over = null;
  const k = {
    F, reset() { seen.clear(); over = null; c.camera(0); c.my = c.mx = 0; c.held = c.press = 0; c.free = 0; c.pitch = -0.15; }, once(n, x) { if (!x || seen.has(n)) return false; seen.add(n); return true; },
    at(x, y, z, yaw) { if (F()[29]) { c.press |= 32; k.run(2); } c.poke(0, x, y, z); c.yaw = yaw; c.poke(8, yaw); k.run(12); }, run(n) { for (let i = 0; i < n; i++) { c.step(); c.drain(() => {}, () => {}); if (i % 4 === 3) c.draw(1, 1 / 15); } }, deed: (a, b, d) => c.deed(a, b, d), up(n) { c.poke(10, n); },
    stack(list) { for (const p of list) { c.poke(1, p, -0.55); k.run(3); c.press |= 8; k.run(34); } }, load(list) { for (const p of list) { c.poke(1, p, -0.55); k.run(3); c.press |= 8; k.run(20); c.press |= 8; k.run(26); } }, ride(i) { c.poke(10, 4); for (let q = 0; q < 900 && F()[54] > 0; q += 10) k.run(10); c.deed(3, i); k.run(46); }, mount() { c.press |= 32; k.run(14); },
    wreck() { c.poke(1, 90, 3.4); }, watch(R, y) { over = [R, y]; const h = F(), a = h[49] + 2.2; k.free([h[46] - Math.sin(a) * R, Math.max(h[47], 0) + y, h[48] - Math.cos(a) * R], [h[46], h[47] + 0.6, h[48]], 0.9); },
    cam(e, a, fov) { const h = F(), y = h[49], f = [-Math.sin(y), -Math.cos(y)], s = [Math.cos(y), -Math.sin(y)], P = v => [h[46] + s[0] * v[0] - f[0] * v[2], h[47] + v[1], h[48] + s[1] * v[0] - f[1] * v[2]]; k.free(P([e[0], e[1], -e[2]]), P(a), fov); }, free(e, a, fov) { c.camera(2, e, a, fov); },
    poor() { c.poke(4, 5e7); c.poke(5, 3e6); for (let i = 0; i < 10; i++) for (let n = 0; n < 4; n++) c.deed(7, i); for (let i = 0; i < 14; i++) c.deed(4, i % 10); for (let i = 0; i < 8; i++) for (let n = 0; n < 6; n++) c.deed(8, i); },
  };
  window.film = { k, async shot(src, name, peek, fps, send) {
    const S = new Function('return (' + src + ')')(); k.reset(); c.tune(1, true, 1); c.poke(13); c.poke(3, S.hour); c.poke(2, S.rain ? 2 : 0, 400); if (S.rain) { k.run(240); } S.set(c, k); r.look = { vignette: 0.35 }; const n = Math.round(S.s * fps), out = []; let acc = 0;
    for (let i = 0; i < n; i++) { const t = i / fps; S.go(c, k, t); acc += (60 / fps) * (S.slow && t > 1.5 ? S.slow : 1); while (acc >= 1) { c.step(); acc -= 1; } c.drain(() => {}, () => {}); S.go(c, k, t); if (!peek || i === 2 || i === n >> 1 || i === n - 1) { c.draw(peek ? 1 : acc || 1, 1 / fps); for (let q = 0; q < (peek ? 2 : 1); q++) r.render(c.liveBytes(), c.hud); const b = await new Promise(ok => r.canvas.toBlob(ok, 'image/jpeg', 0.93)); out.push(await new Promise(ok => { const f = new FileReader(); f.onload = () => ok(f.result.split(',')[1]); f.readAsDataURL(b); })); await r.dev.queue.onSubmittedWorkDone(); if (out.length >= 24) { await window.send(name, out.splice(0)); } } }
    await window.send(name, out); return n;
  } };
};
await build(true); const s = server().listen(0, '127.0.0.1'); await new Promise(ok => s.once('listening', ok));
fs.mkdirSync(tmp, { recursive: true }); fs.mkdirSync(media, { recursive: true });
const names = Object.keys(SHOTS).filter(n => !only || only.includes(n)), count = {}; const b = await chromium.launch(chrome());
const src = o => '{' + Object.entries(o).map(([k, v]) => typeof v === 'function' ? v.toString() : `${k}: ${JSON.stringify(v)}`).join(',') + '}';
async function crew(list) { const p = await b.newPage({ viewport: { width: peek ? 640 : W, height: peek ? 360 : H } }); p.on('pageerror', e => console.log('page error', e.message)); await p.exposeFunction('send', (name, frames) => { for (const f of frames) { count[name] = (count[name] ?? 0) + 1; fs.writeFileSync(`${tmp}${name}-${String(count[name]).padStart(4, '0')}.jpg`, Buffer.from(f, 'base64')); } }); await p.goto(`http://127.0.0.1:${s.address().port}/lab.html`); await p.waitForFunction(() => window.ready || window.failed, null, { timeout: 60000 }); await p.evaluate(stage); for (const n of list) { await p.evaluate(([a, n, pk, f]) => window.film.shot(a, n, pk, f), [src(SHOTS[n]), n, peek, FPS]).catch(e => console.log(n, 'failed:', e.message.slice(0, 200))); } await p.close(); }
const lanes = 3; await Promise.all(Array.from({ length: lanes }, (_, i) => crew(names.filter((_, q) => q % lanes === i)))); await b.close(); s.close();
const ff = a => new Promise((ok, no) => { const p = spawn('ffmpeg', ['-y', '-loglevel', 'error', ...a], { stdio: 'inherit' }); p.on('exit', c => (c ? no(new Error('ffmpeg ' + c)) : ok())); });
if (peek) { await Promise.all(names.map(n => ff(['-i', `${tmp}${n}-%04d.jpg`, '-frames:v', '1', '-vf', 'scale=426:-1,tile=3x1', `${tmp}peek-${n}.png`]))); console.log('peeked', names.join(' ')); }
else console.log('frames', JSON.stringify(count));
